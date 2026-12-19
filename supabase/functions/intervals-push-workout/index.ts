import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

import { AuthError, requireAuthenticatedUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { decryptSecret } from '../_shared/crypto.ts';
import { createWorkoutEvent, IntervalsApiError } from '../_shared/intervals_client.ts';

interface PushWorkoutPayload {
  session_id?: string;
}

interface StructuredStep {
  phase?: string;
  title?: string;
  distance_km?: number;
  duration_min?: number;
  hr_zone?: string;
  target_hr_min?: number;
  target_hr_max?: number;
  notes?: string;
}

interface TrainingSessionRow {
  id: string;
  scheduled_date: string;
  session_type: string;
  title: string;
  target_distance_km: number | null;
  target_hr_min: number | null;
  target_hr_max: number | null;
  structured_steps_json: unknown;
}

function formatIntervalsWorkoutDsl(session: TrainingSessionRow): string {
  const steps = Array.isArray(session.structured_steps_json)
    ? (session.structured_steps_json as StructuredStep[])
    : [];

  if (steps.length === 0) {
    const dist = session.target_distance_km
      ? `${Number(session.target_distance_km).toFixed(1)}km`
      : '30m';
    const hrTarget =
      session.target_hr_min && session.target_hr_max
        ? `${session.target_hr_min}-${session.target_hr_max}bpm HR`
        : 'Z2 HR';
    return `Main Set\n- ${dist} ${hrTarget}\n`;
  }

  const lines: string[] = [];
  for (const step of steps) {
    const heading = (step.phase || step.title || 'Main Set').trim();
    const amount =
      typeof step.distance_km === 'number' && step.distance_km > 0
        ? `${step.distance_km.toFixed(1)}km`
        : typeof step.duration_min === 'number' && step.duration_min > 0
        ? `${Math.round(step.duration_min)}m`
        : '10m';
    const intensity =
      step.hr_zone && step.hr_zone.trim().length > 0
        ? `${step.hr_zone.trim()} HR`
        : step.target_hr_min && step.target_hr_max
        ? `${step.target_hr_min}-${step.target_hr_max}bpm HR`
        : 'Z2 HR';

    lines.push(heading);
    lines.push(`- ${amount} ${intensity}`);
    lines.push('');
  }
  return lines.join('\n').trim();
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
    const body = (await req.json()) as PushWorkoutPayload;
    const sessionId = body.session_id?.trim();

    if (!sessionId) {
      return errorResponse('session_id is required.', 400);
    }

    const [{ data: session, error: sessionErr }, { data: conn, error: connErr }, { data: secretRow, error: secErr }] =
      await Promise.all([
        adminClient
          .from('training_sessions')
          .select(
            'id, scheduled_date, session_type, title, target_distance_km, target_hr_min, target_hr_max, structured_steps_json',
          )
          .eq('id', sessionId)
          .eq('user_id', user.id)
          .maybeSingle(),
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

    if (sessionErr || !session) {
      return errorResponse('Training session not found.', 404);
    }

    const typedSession = session as TrainingSessionRow;
    if (typedSession.session_type === 'strength') {
      return errorResponse(
        'Huawei Health Courses only supports structured running workouts. Follow Strength & Mobility directly in PaceKeong.',
        400,
      );
    }

    if (connErr || secErr || !conn || !conn.is_connected || !secretRow?.api_key_encrypted) {
      return errorResponse('Connect your Intervals.icu account in Profile before pushing workouts.', 400);
    }

    const apiKey = await decryptSecret(secretRow.api_key_encrypted as string);
    const dsl = formatIntervalsWorkoutDsl(typedSession);

    const created = await createWorkoutEvent(conn.athlete_id as string, apiKey, {
      start_date_local: `${typedSession.scheduled_date}T06:00:00`,
      category: 'WORKOUT',
      type: 'Run',
      name: `PaceKeong · ${typedSession.title}`,
      description: dsl,
      external_id: `pacekeong_${typedSession.id}`,
    });

    const pushedAt = new Date().toISOString();
    await adminClient
      .from('training_sessions')
      .update({ pushed_to_watch_at: pushedAt })
      .eq('id', typedSession.id)
      .eq('user_id', user.id);

    return jsonResponse({
      pushed: true,
      event_id: created.id,
      pushed_to_watch_at: pushedAt,
      workout_dsl: dsl,
      huawei_hint: 'Open Huawei Health → Exercise → Courses to start this workout on Huawei Watch Fit 5.',
    });
  } catch (err) {
    if (err instanceof AuthError || err instanceof IntervalsApiError) {
      return errorResponse(err.message, err.status);
    }
    const message = err instanceof Error ? err.message : 'Unexpected server error.';
    return errorResponse(message, 500);
  }
});
