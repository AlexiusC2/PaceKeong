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

const RUNNING_TYPES = new Set(['Run', 'TrailRun', 'VirtualRun', 'Treadmill', 'Walk']);
const MAX_STREAM_FETCH_PER_SYNC = 15;

function toIsoDate(date: Date): string {
  return date.toISOString().slice(0, 10);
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

    const [{ data: conn, error: connErr }, { data: secretRow, error: secErr }] = await Promise.all([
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
    ]);

    if (connErr || secErr || !conn?.is_connected || !secretRow?.api_key_encrypted) {
      return errorResponse('Intervals.icu is not connected for this account.', 400);
    }

    const apiKey = await decryptSecret(secretRow.api_key_encrypted);
    const newestDate = new Date();
    const oldestDate = new Date(newestDate.getTime() - days * 24 * 60 * 60 * 1000);
    const oldest = toIsoDate(oldestDate);
    const newest = toIsoDate(newestDate);

    const [rawActivities, rawWellness] = await Promise.all([
      fetchActivities(conn.athlete_id, apiKey, oldest, newest),
      fetchWellnessLogs(conn.athlete_id, apiKey, oldest, newest),
    ]);

    // 1. Process running/walking activities (fetch detailed streams for up to 15 most recent).
    const runs = rawActivities
      .filter((a) => RUNNING_TYPES.has(a.type) && (a.distance ?? 0) > 100 && (a.moving_time ?? a.elapsed_time ?? 0) > 30)
      .slice(0, MAX_STREAM_FETCH_PER_SYNC);

    let syncedActivities = 0;
    let latestRunSummary: Record<string, unknown> | null = null;

    for (const act of runs) {
      const distanceKm = Math.round(((act.distance ?? 0) / 1000) * 100) / 100;
      const durationSec = Math.max(1, Math.round(act.moving_time ?? act.elapsed_time ?? 1));
      const avgPaceSecKm = distanceKm > 0 ? Math.round(durationSec / distanceKm) : null;

      let streams: Record<string, unknown[]> = {};
      try {
        streams = await fetchActivityStreams(act.id, apiKey);
      } catch {
        // Keep summary activity even if stream download is unavailable for a treadmill/indoor run.
      }

      const analysis = analyzeRunStreams(streams, act.decoupling);
      const startedAt = act.start_date ?? act.start_date_local;
      const runDate = act.start_date_local.slice(0, 10);

      // Auto-match an upcoming training session scheduled on the same date (+/- 1 day).
      const { data: matchedSession } = await adminClient
        .from('training_sessions')
        .select('id')
        .eq('user_id', user.id)
        .eq('status', 'upcoming')
        .gte('scheduled_date', toIsoDate(new Date(new Date(runDate).getTime() - 86400000)))
        .lte('scheduled_date', toIsoDate(new Date(new Date(runDate).getTime() + 86400000)))
        .order('scheduled_date', { ascending: true })
        .limit(1)
        .maybeSingle();

      const activityRow = {
        user_id: user.id,
        session_id: matchedSession?.id ?? null,
        external_source: 'intervals_icu',
        external_activity_id: String(act.id),
        title: act.name?.trim() || `${act.type} ${distanceKm} km`,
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
        avg_cadence: normalizeCadence(act.average_cadence),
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
        syncedActivities++;
        if (matchedSession?.id) {
          await adminClient
            .from('training_sessions')
            .update({ status: 'completed' })
            .eq('id', matchedSession.id)
            .eq('user_id', user.id);
        }
        if (!latestRunSummary) {
          latestRunSummary = {
            title: activityRow.title,
            started_at: activityRow.started_at,
            distance_km: activityRow.distance_km,
            avg_pace_sec_km: activityRow.avg_pace_sec_km,
            avg_hr: activityRow.avg_hr,
            cardiac_drift_pct: activityRow.cardiac_drift_pct,
          };
        }
      }
    }

    // 2. Upsert daily wellness logs (Sleep, Resting HR, HRV, VO2Max, CTL/ATL/TSB).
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

      // Update profile with latest non-null VO2Max and Resting HR.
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
      synced_activities: syncedActivities,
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
