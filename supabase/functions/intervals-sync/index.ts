import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

import { analyzeRunStreams } from '../_shared/analytics.ts';
import { AuthError, requireAuthenticatedUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { decryptSecret } from '../_shared/crypto.ts';
import {
  fetchActivities,
  fetchActivityStreams,
  fetchWellnessLogs,
  IntervalsApiError,
} from '../_shared/intervals_client.ts';

interface SyncPayload {
  days?: number;
}

interface UserShoeRow {
  id: string;
  is_default: boolean;
  default_for_types: string[] | null;
}

type ActivityKind = 'run' | 'trail_run' | 'treadmill' | 'walk' | 'strength' | 'other';

const RUNNING_KINDS = new Set<ActivityKind>(['run', 'trail_run', 'treadmill']);
const GENERIC_HUAWEI_TITLES = new Set([
  'run',
  'outdoor run',
  'indoor run',
  'running',
  'treadmill',
  'walk',
  'outdoor walk',
  'strength',
  'workout',
]);
const MAX_STREAM_FETCH_PER_SYNC = 15;

function toIsoDate(date: Date): string {
  return date.toISOString().slice(0, 10);
}

function classifyActivityType(rawType: string): ActivityKind {
  switch (rawType) {
    case 'Run':
      return 'run';
    case 'TrailRun':
      return 'trail_run';
    case 'Treadmill':
    case 'VirtualRun':
      return 'treadmill';
    case 'Walk':
    case 'Hike':
      return 'walk';
    case 'WeightTraining':
    case 'Workout':
    case 'Strength':
    case 'Crossfit':
      return 'strength';
    default:
      return 'other';
  }
}

function buildSmartTitle(
  rawName: string | undefined,
  startDateLocal: string,
  kind: ActivityKind,
  matchedSessionTitle: string | null,
): string {
  const cleaned = rawName?.trim() ?? '';
  if (cleaned.length > 0 && !GENERIC_HUAWEI_TITLES.has(cleaned.toLowerCase())) {
    return cleaned;
  }
  if (matchedSessionTitle) {
    return matchedSessionTitle;
  }

  const hourMatch = /T(\d{2}):/.exec(startDateLocal);
  const hour = hourMatch ? parseInt(hourMatch[1], 10) : 6;
  const period = hour < 11 ? 'Morning' : hour < 15 ? 'Midday' : hour < 19 ? 'Afternoon' : 'Evening';

  switch (kind) {
    case 'trail_run':
      return `${period} Trail Run`;
    case 'treadmill':
      return `${period} Treadmill Run`;
    case 'walk':
      return `${period} Walk`;
    case 'strength':
      return `${period} Strength Session`;
    default:
      return `${period} Run`;
  }
}

function resolveDefaultShoeId(
  shoes: UserShoeRow[],
  matchedSessionShoeId: string | null,
  matchedSessionType: string | null,
): string | null {
  if (matchedSessionShoeId) return matchedSessionShoeId;
  if (matchedSessionType) {
    const byType = shoes.find((s) => Array.isArray(s.default_for_types) && s.default_for_types.includes(matchedSessionType));
    if (byType) return byType.id;
  }
  return shoes.find((s) => s.is_default)?.id ?? null;
}

function normalizeCadence(raw?: number): number | null {
  if (typeof raw !== 'number' || raw <= 30) return null;
  const spm = raw < 120 ? raw * 2 : raw;
  return spm >= 60 && spm <= 260 ? Math.round(spm) : null;
}

function mapHrZones(zoneSecs?: number[]): Record<string, number> {
  if (!Array.isArray(zoneSecs) || zoneSecs.length === 0) return {};
  const out: Record<string, number> = {};
  zoneSecs.forEach((sec, idx) => {
    if (typeof sec === 'number' && sec >= 0) {
      out[`z${idx + 1}_sec`] = Math.round(sec);
    }
  });
  return out;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return errorResponse('Method not allowed. Use POST.', 405);
  }

  try {
    const { user, adminClient } = await requireAuthenticatedUser(req);

    let days = 30;
    try {
      const body = (await req.json()) as SyncPayload;
      if (typeof body.days === 'number' && Number.isFinite(body.days)) {
        days = Math.min(365, Math.max(1, Math.round(body.days)));
      }
    } catch {
      // Empty request body falls back to default 30-day sync window.
    }

    const [{ data: conn, error: connErr }, { data: secretRow, error: secErr }, { data: activeShoes }] =
      await Promise.all([
        adminClient
          .from('intervals_connections')
          .select('athlete_id, is_connected')
          .eq('user_id', user.id)
          .maybeSingle(),
        adminClient
          .from('intervals_secrets')
          .select('api_key_encrypted')
          .eq('user_id', user.id)
          .maybeSingle(),
        adminClient
          .from('shoes')
          .select('id, is_default, default_for_types')
          .eq('user_id', user.id)
          .eq('is_active', true),
      ]);

    if (connErr || secErr || !conn?.is_connected || !secretRow?.api_key_encrypted) {
      return errorResponse('Intervals.icu is not connected for this account.', 400);
    }

    const userShoes = (activeShoes ?? []) as UserShoeRow[];
    const apiKey = await decryptSecret(secretRow.api_key_encrypted);
    const newestDate = new Date();
    const oldestDate = new Date(newestDate.getTime() - days * 24 * 60 * 60 * 1000);
    const oldest = toIsoDate(oldestDate);
    const newest = toIsoDate(newestDate);

    const [rawActivities, rawWellness] = await Promise.all([
      fetchActivities(conn.athlete_id, apiKey, oldest, newest),
      fetchWellnessLogs(conn.athlete_id, apiKey, oldest, newest),
    ]);

    const supportedActivities = rawActivities
      .filter((a) => {
        const kind = classifyActivityType(a.type);
        const dur = a.moving_time ?? a.elapsed_time ?? 0;
        if (kind === 'strength') return dur >= 180;
        return kind !== 'other' && (a.distance ?? 0) > 100 && dur > 30;
      })
      .slice(0, MAX_STREAM_FETCH_PER_SYNC);

    // Fetch existing activity records so re-syncing never overwrites user-edited titles or manually assigned shoes.
    const externalIds = supportedActivities.map((a) => String(a.id));
    const existingMap = new Map<string, { title: string; shoe_id: string | null }>();
    if (externalIds.length > 0) {
      const { data: existingRows } = await adminClient
        .from('activities')
        .select('external_activity_id, title, shoe_id')
        .eq('user_id', user.id)
        .eq('external_source', 'intervals_icu')
        .in('external_activity_id', externalIds);
      for (const r of existingRows ?? []) {
        if (r.external_activity_id) {
          existingMap.set(r.external_activity_id as string, {
            title: r.title as string,
            shoe_id: (r.shoe_id as string | null) ?? null,
          });
        }
      }
    }

    let syncedRuns = 0;
    let syncedOtherActivities = 0;
    let latestRunSummary: Record<string, unknown> | null = null;

    for (const act of supportedActivities) {
      const kind = classifyActivityType(act.type);
      const isRun = RUNNING_KINDS.has(kind);
      const distanceKm = Math.round(((act.distance ?? 0) / 1000) * 100) / 100;
      const durationSec = Math.max(1, Math.round(act.moving_time ?? act.elapsed_time ?? 1));
      const avgPaceSecKm = isRun && distanceKm > 0 ? Math.round(durationSec / distanceKm) : null;

      let streams: Record<string, unknown[]> = {};
      if (isRun) {
        try {
          streams = await fetchActivityStreams(act.id, apiKey);
        } catch {
          // Indoor/treadmill runs may not expose GPS streams; preserve summary metrics.
        }
      }

      const analysis = isRun
        ? analyzeRunStreams(streams, act.decoupling)
        : { splits: [], anomalies: [], cardiacDriftPct: null, routePolyline: null };
      const isIndoor = kind === 'treadmill' || (isRun && analysis.routePolyline === null);

      const startedAt = act.start_date ?? act.start_date_local;
      const runDate = act.start_date_local.slice(0, 10);
      const minDate = toIsoDate(new Date(new Date(runDate).getTime() - 86400000));
      const maxDate = toIsoDate(new Date(new Date(runDate).getTime() + 86400000));

      let matchedSession: {
        id: string;
        title: string;
        session_type: string;
        recommended_shoe_id: string | null;
      } | null = null;

      if (isRun || kind === 'strength') {
        const query = adminClient
          .from('training_sessions')
          .select('id, title, session_type, recommended_shoe_id')
          .eq('user_id', user.id)
          .eq('status', 'upcoming')
          .gte('scheduled_date', minDate)
          .lte('scheduled_date', maxDate)
          .order('scheduled_date', { ascending: true })
          .limit(1);

        const { data: sessionRow } = kind === 'strength'
          ? await query.eq('session_type', 'strength').maybeSingle()
          : await query.neq('session_type', 'strength').maybeSingle();

        matchedSession = sessionRow;
      }

      const existing = existingMap.get(String(act.id));
      const resolvedShoeId = !isRun
        ? null
        : existing !== undefined
          ? existing.shoe_id
          : resolveDefaultShoeId(
              userShoes,
              matchedSession?.recommended_shoe_id ?? null,
              matchedSession?.session_type ?? null,
            );

      const resolvedTitle =
        existing?.title ??
        buildSmartTitle(act.name, act.start_date_local, kind, matchedSession?.title ?? null);

      const activityRow = {
        user_id: user.id,
        shoe_id: resolvedShoeId,
        session_id: matchedSession?.id ?? null,
        external_source: 'intervals_icu',
        external_activity_id: String(act.id),
        activity_type: kind,
        is_indoor: isIndoor,
        title: resolvedTitle,
        started_at: startedAt,
        distance_km: distanceKm,
        duration_sec: durationSec,
        avg_pace_sec_km: avgPaceSecKm,
        avg_hr:
          typeof act.average_heartrate === 'number' && act.average_heartrate >= 40 && act.average_heartrate <= 230
            ? Math.round(act.average_heartrate)
            : null,
        max_hr:
          typeof act.max_heartrate === 'number' && act.max_heartrate >= 40 && act.max_heartrate <= 230
            ? Math.round(act.max_heartrate)
            : null,
        avg_cadence: isRun ? normalizeCadence(act.average_cadence) : null,
        elevation_gain_m:
          typeof act.total_elevation_gain === 'number' && act.total_elevation_gain >= 0
            ? Math.round(act.total_elevation_gain * 10) / 10
            : null,
        cardiac_drift_pct: analysis.cardiacDriftPct,
        training_load:
          typeof act.icu_training_load === 'number' ? Math.round(act.icu_training_load * 10) / 10 : null,
        route_polyline: analysis.routePolyline,
        hr_zones_json: mapHrZones(act.icu_hr_zone_times),
        splits_json: analysis.splits,
        anomalies_json: analysis.anomalies,
        rpe:
          typeof act.icu_rpe === 'number' && act.icu_rpe >= 1 && act.icu_rpe <= 10
            ? Math.round(act.icu_rpe)
            : null,
      };

      const { error: upErr } = await adminClient
        .from('activities')
        .upsert(activityRow, { onConflict: 'user_id,external_source,external_activity_id' });

      if (!upErr) {
        if (isRun) {
          syncedRuns++;
          if (!latestRunSummary) {
            latestRunSummary = {
              title: activityRow.title,
              activity_type: kind,
              is_indoor: isIndoor,
              shoe_id: resolvedShoeId,
              started_at: activityRow.started_at,
              distance_km: activityRow.distance_km,
              avg_pace_sec_km: activityRow.avg_pace_sec_km,
              avg_hr: activityRow.avg_hr,
              cardiac_drift_pct: activityRow.cardiac_drift_pct,
            };
          }
        } else {
          syncedOtherActivities++;
        }

        if (matchedSession?.id) {
          await adminClient
            .from('training_sessions')
            .update({ status: 'completed' })
            .eq('id', matchedSession.id)
            .eq('user_id', user.id);
        }
      }
    }

    const wellnessRows = rawWellness
      .filter((w) => typeof w.id === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(w.id))
      .map((w) => {
        const ctl = typeof w.ctl === 'number' ? Math.round(w.ctl * 100) / 100 : null;
        const atl = typeof w.atl === 'number' ? Math.round(w.atl * 100) / 100 : null;
        return {
          user_id: user.id,
          log_date: w.id,
          resting_hr:
            typeof w.restingHR === 'number' && w.restingHR >= 30 && w.restingHR <= 120
              ? Math.round(w.restingHR)
              : null,
          hrv_ms: typeof w.hrv === 'number' && w.hrv > 0 ? Math.round(w.hrv * 10) / 10 : null,
          sleep_hours:
            typeof w.sleepSecs === 'number' && w.sleepSecs >= 0 && w.sleepSecs <= 86400
              ? Math.round((w.sleepSecs / 3600) * 100) / 100
              : null,
          sleep_score:
            typeof w.sleepScore === 'number' && w.sleepScore >= 0 && w.sleepScore <= 100
              ? Math.round(w.sleepScore)
              : null,
          vo2max:
            typeof w.vo2max === 'number' && w.vo2max >= 15 && w.vo2max <= 95
              ? Math.round(w.vo2max * 10) / 10
              : null,
          steps: typeof w.steps === 'number' && w.steps >= 0 ? Math.round(w.steps) : null,
          ctl_fitness: ctl,
          atl_fatigue: atl,
          tsb_form: ctl !== null && atl !== null ? Math.round((ctl - atl) * 100) / 100 : null,
        };
      });

    let syncedWellnessDays = 0;
    if (wellnessRows.length > 0) {
      const { error: wErr } = await adminClient
        .from('wellness_logs')
        .upsert(wellnessRows, { onConflict: 'user_id,log_date' });
      if (!wErr) syncedWellnessDays = wellnessRows.length;

      const latestVo2 = [...wellnessRows].reverse().find((w) => w.vo2max !== null)?.vo2max;
      const latestRhr = [...wellnessRows].reverse().find((w) => w.resting_hr !== null)?.resting_hr;
      const profileUpdate: Record<string, unknown> = {};
      if (latestVo2 !== undefined) profileUpdate.vo2max_latest = latestVo2;
      if (latestRhr !== undefined) profileUpdate.resting_hr = latestRhr;
      if (Object.keys(profileUpdate).length > 0) {
        await adminClient.from('profiles').update(profileUpdate).eq('id', user.id);
      }
    }

    const syncedAt = new Date().toISOString();
    await adminClient
      .from('intervals_connections')
      .update({ last_synced_at: syncedAt })
      .eq('user_id', user.id);

    return jsonResponse({
      synced_at: syncedAt,
      window_days: days,
      synced_activities: syncedRuns + syncedOtherActivities,
      synced_runs: syncedRuns,
      synced_other_activities: syncedOtherActivities,
      synced_wellness_days: syncedWellnessDays,
      latest_run: latestRunSummary,
    });
  } catch (err) {
    if (err instanceof AuthError || err instanceof IntervalsApiError) {
      return errorResponse(err.message, err.status);
    }
    const message = err instanceof Error ? err.message : 'Unexpected sync error.';
    return errorResponse(message, 500);
  }
});
