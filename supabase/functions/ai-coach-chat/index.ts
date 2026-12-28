import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

import { AuthError, requireAuthenticatedUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { decryptSecret } from '../_shared/crypto.ts';
import {
  DEFAULT_GEMINI_MODEL,
  GeminiApiError,
  generateCoachReply,
  sanitizeModelId,
} from '../_shared/gemini_client.ts';

interface AiCoachChatPayload {
  message?: string;
  activity_id?: string | null;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function formatPace(sec?: number | null): string {
  if (!sec || sec <= 0) return '--';
  const m = Math.floor(sec / 60);
  const s = Math.round(sec % 60);
  return `${m}'${String(s).padStart(2, '0')}"/km`;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return errorResponse('Method not allowed. Use POST.', 405);
  }

  let body: AiCoachChatPayload;
  try {
    const parsed = await req.json();
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return errorResponse('Request body must be a JSON object.', 400);
    }
    body = parsed as AiCoachChatPayload;
  } catch {
    return errorResponse('Invalid JSON request body.', 400);
  }

  try {
    const { user, adminClient } = await requireAuthenticatedUser(req);
    const message = typeof body.message === 'string' ? body.message.trim() : '';
    const rawActivityId =
      typeof body.activity_id === 'string' ? body.activity_id.trim() : '';
    const activityId = rawActivityId.length > 0 ? rawActivityId : null;

    if (!message) {
      return errorResponse('Please enter a question for your AI Coach.', 400);
    }
    if (message.length > 2000) {
      return errorResponse('Message is too long (max 2000 characters).', 400);
    }
    if (activityId && !UUID_REGEX.test(activityId)) {
      return errorResponse('Invalid activity_id format.', 400);
    }

    // 1. Load user's own encrypted Gemini key & model choice (strict per-user BYOK isolation).
    const [
      { data: secretRow, error: secretErr },
      { data: settingsRow, error: settingsErr },
    ] = await Promise.all([
      adminClient
        .from('ai_coach_secrets')
        .select('api_key_encrypted')
        .eq('user_id', user.id)
        .maybeSingle(),
      adminClient
        .from('ai_coach_settings')
        .select('model_id, is_connected, preferred_language')
        .eq('user_id', user.id)
        .maybeSingle(),
    ]);

    if (secretErr || settingsErr) {
      return errorResponse('Failed to load AI Coach configuration.', 500);
    }

    if (!secretRow?.api_key_encrypted || !settingsRow?.is_connected) {
      return errorResponse(
        'Connect your own free Gemini API Key in Profile to chat with AI Coach.',
        400,
      );
    }

    const apiKey = await decryptSecret(secretRow.api_key_encrypted as string);
    const modelId = sanitizeModelId(
      (settingsRow.model_id as string | undefined) ?? DEFAULT_GEMINI_MODEL,
    );
    const preferredLang = settingsRow.preferred_language === 'en' ? 'English' : 'Bahasa Indonesia';

    // 2. Gather grounded telemetry context from user's own Supabase rows.
    const [
      profileRes,
      goalRes,
      wellnessRes,
      recentRunsRes,
      shoesRes,
      upcomingSessionsRes,
      historyRes,
      focusedRunRes,
    ] = await Promise.all([
      adminClient
        .from('profiles')
        .select('full_name, max_hr, resting_hr, vo2max_latest')
        .eq('id', user.id)
        .maybeSingle(),
      adminClient
        .from('race_goals')
        .select(
          'race_name, race_date, target_distance_km, target_time_sec, weekly_run_days, focus_type',
        )
        .eq('user_id', user.id)
        .eq('is_active', true)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle(),
      adminClient
        .from('wellness_logs')
        .select('log_date, resting_hr, hrv_ms, sleep_hours, vo2max, ctl_fitness, atl_fatigue, tsb_form')
        .eq('user_id', user.id)
        .order('log_date', { ascending: false })
        .limit(7),
      adminClient
        .from('activities')
        .select(
          'id, title, started_at, distance_km, duration_sec, avg_pace_sec_km, avg_hr, avg_cadence, cardiac_drift_pct, rpe, feel_tags, activity_type, is_indoor, location_label, shoe_id',
        )
        .eq('user_id', user.id)
        .order('started_at', { ascending: false })
        .limit(5),
      adminClient
        .from('shoes')
        .select('id, brand, model, role, current_km, max_km, is_default')
        .eq('user_id', user.id)
        .eq('is_active', true),
      adminClient
        .from('training_sessions')
        .select('scheduled_date, phase, session_type, title, target_distance_km, status')
        .eq('user_id', user.id)
        .eq('status', 'upcoming')
        .order('scheduled_date', { ascending: true })
        .limit(5),
      adminClient
        .from('ai_coach_messages')
        .select('id, role, content, created_at')
        .eq('user_id', user.id)
        .order('created_at', { ascending: false })
        .order('id', { ascending: false })
        .limit(10),
      activityId
        ? adminClient
            .from('activities')
            .select(
              'id, title, started_at, distance_km, duration_sec, avg_pace_sec_km, avg_hr, max_hr, avg_cadence, elevation_gain_m, cardiac_drift_pct, gct_ms, vertical_osc_cm, balance_left_pct, hr_zones_json, splits_json, anomalies_json, rpe, feel_tags, notes, activity_type, is_indoor, location_label',
            )
            .eq('id', activityId)
            .eq('user_id', user.id)
            .maybeSingle()
        : Promise.resolve({ data: null, error: null }),
    ]);

    if (
      profileRes.error ||
      goalRes.error ||
      wellnessRes.error ||
      recentRunsRes.error ||
      shoesRes.error ||
      upcomingSessionsRes.error ||
      historyRes.error ||
      focusedRunRes.error
    ) {
      return errorResponse('Failed to load athlete telemetry context.', 500);
    }

    // Only persist activity_id when the referenced activity belongs to this user.
    const verifiedActivityId = focusedRunRes.data ? activityId : null;

    const profile = profileRes.data;
    const goal = goalRes.data;
    const wellness = wellnessRes.data;
    const recentRuns = recentRunsRes.data;
    const shoes = shoesRes.data;
    const upcomingSessions = upcomingSessionsRes.data;
    const historyRows = historyRes.data;

    const shoeLookup = new Map<string, string>();
    for (const s of shoes ?? []) {
      shoeLookup.set(s.id as string, `${s.brand} ${s.model}`);
    }

    const contextLines: string[] = [];
    contextLines.push('=== ATHLETE PROFILE ===');
    contextLines.push(
      `Name: ${profile?.full_name || 'Runner'} | Max HR: ${profile?.max_hr ?? '--'} | Resting HR: ${profile?.resting_hr ?? '--'} | VO2Max: ${profile?.vo2max_latest ?? '--'}`,
    );

    if (goal) {
      if (goal.focus_type === 'daily') {
        contextLines.push(
          `Training Focus: ${goal.race_name} (Daily Runner · Weekly target ${goal.target_distance_km} km/wk, ${goal.weekly_run_days} runs/wk)`,
        );
      } else {
        contextLines.push(
          `Active Race Goal: ${goal.race_name} (${goal.target_distance_km} km on ${goal.race_date}, target ${Math.round((goal.target_time_sec as number) / 60)} min, ${goal.weekly_run_days} runs/wk)`,
        );
      }
    } else {
      contextLines.push('Training Focus: Daily Running Fitness & Consistency (no fixed race date set).');
    }

    if ((shoes ?? []).length > 0) {
      contextLines.push('\n=== SHOE ROTATION ===');
      for (const s of shoes ?? []) {
        contextLines.push(
          `- ${s.brand} ${s.model} (${s.role}${s.is_default ? ', DEFAULT' : ''}): ${s.current_km}/${s.max_km} km`,
        );
      }
    }

    if ((wellness ?? []).length > 0) {
      contextLines.push('\n=== LAST 7D WELLNESS (HUAWEI TRUSENSE) ===');
      for (const w of wellness ?? []) {
        contextLines.push(
          `- ${w.log_date}: Sleep ${w.sleep_hours ?? '--'}h, RHR ${w.resting_hr ?? '--'}, HRV ${w.hrv_ms ?? '--'}, VO2 ${w.vo2max ?? '--'}, CTL ${w.ctl_fitness ?? '--'}, ATL ${w.atl_fatigue ?? '--'}, Form(TSB) ${w.tsb_form ?? '--'}`,
        );
      }
    }

    if ((recentRuns ?? []).length > 0) {
      contextLines.push('\n=== RECENT ACTIVITIES ===');
      for (const r of recentRuns ?? []) {
        const shoeName = r.shoe_id ? shoeLookup.get(r.shoe_id as string) ?? '' : '';
        contextLines.push(
          `- ${(r.started_at as string).slice(0, 10)} | ${r.title} (${r.activity_type}${r.is_indoor ? ', indoor' : ''}): ${r.distance_km} km @ ${formatPace(r.avg_pace_sec_km as number | null)}, HR ${r.avg_hr ?? '--'}, Drift ${r.cardiac_drift_pct ?? '--'}%, RPE ${r.rpe ?? '--'}/10${shoeName ? `, Shoe: ${shoeName}` : ''}`,
        );
      }
    }

    if (focusedRunRes.data) {
      const fr = focusedRunRes.data;
      contextLines.push('\n=== FOCUSED RUN TELEMETRY (ASKED ABOUT THIS RUN) ===');
      contextLines.push(
        `Title: ${fr.title} | Date: ${(fr.started_at as string).slice(0, 10)} | Distance: ${fr.distance_km} km | Pace: ${formatPace(fr.avg_pace_sec_km as number | null)} | Avg/Max HR: ${fr.avg_hr ?? '--'}/${fr.max_hr ?? '--'} | Cadence: ${fr.avg_cadence ?? '--'} spm | Drift: ${fr.cardiac_drift_pct ?? '--'}% | RPE: ${fr.rpe ?? '--'}/10 | Feel: ${JSON.stringify(fr.feel_tags ?? [])} | Notes: ${fr.notes ?? 'none'}`,
      );
      if (fr.gct_ms || fr.vertical_osc_cm || fr.balance_left_pct) {
        contextLines.push(
          `Huawei IMU Form: GCT ${fr.gct_ms ?? '--'}ms, VertOsc ${fr.vertical_osc_cm ?? '--'}cm, L-Balance ${fr.balance_left_pct ?? '--'}%`,
        );
      }
      if (fr.hr_zones_json) {
        contextLines.push(`HR Zones (sec): ${JSON.stringify(fr.hr_zones_json)}`);
      }
      if (Array.isArray(fr.splits_json) && fr.splits_json.length > 0) {
        contextLines.push(`Per-KM Splits: ${JSON.stringify(fr.splits_json.slice(0, 25))}`);
      }
      if (Array.isArray(fr.anomalies_json) && fr.anomalies_json.length > 0) {
        contextLines.push(`Detected Anomalies: ${JSON.stringify(fr.anomalies_json)}`);
      }
    }

    if ((upcomingSessions ?? []).length > 0) {
      contextLines.push('\n=== UPCOMING PLAN ===');
      for (const s of upcomingSessions ?? []) {
        contextLines.push(
          `- ${s.scheduled_date} [${s.phase}/${s.session_type}]: ${s.title}${s.target_distance_km ? ` (${s.target_distance_km} km)` : ''}`,
        );
      }
    }

    const systemInstruction = [
      'You are PaceKeong AI Coach, a friendly, evidence-based daily running coach & sports-science analyst for runners using Huawei Watch Fit 5 (synced via Intervals.icu).',
      'Rules:',
      '1. Ground every recommendation strictly in the athlete telemetry provided below. Never invent metrics, splits, or dates.',
      `2. Reply in the same language as the runner (default ${preferredLang} if ambiguous).`,
      '3. Be concise, practical, and encouraging (short bullet points or 2–3 tight paragraphs, easy to read on a mobile screen).',
      '4. Account for tropical heat/humidity, aerobic base (Zone 2), cardiac drift, recovery (Sleep/RHR/HRV/TSB), shoe rotation, and safe progression.',
      '5. If telemetry is missing for a question, say what is missing and give a safe general running guideline.',
      '',
      contextLines.join('\n'),
    ].join('\n');

    const priorTurns = [...(historyRows ?? [])].reverse();
    const historyTranscript = priorTurns.length > 0
      ? priorTurns
          .map((m) => `${m.role === 'user' ? 'Runner' : 'AI Coach'}: ${m.content}`)
          .join('\n')
      : '';

    const fullPrompt = historyTranscript
      ? `Recent conversation:\n${historyTranscript}\n\nRunner: ${message}`
      : message;

    const replyText = await generateCoachReply({
      apiKey,
      modelId,
      systemInstruction,
      prompt: fullPrompt,
    });

    // 3. Persist both turns with monotonic timestamps so ordering is deterministic.
    const userAt = new Date();
    const assistantAt = new Date(userAt.getTime() + 1);

    const { data: savedRows, error: insertErr } = await adminClient
      .from('ai_coach_messages')
      .insert([
        {
          user_id: user.id,
          activity_id: verifiedActivityId,
          role: 'user',
          content: message,
          model_id: modelId,
          created_at: userAt.toISOString(),
        },
        {
          user_id: user.id,
          activity_id: verifiedActivityId,
          role: 'assistant',
          content: replyText,
          model_id: modelId,
          created_at: assistantAt.toISOString(),
        },
      ])
      .select('id, activity_id, role, content, model_id, created_at');

    if (insertErr) {
      return errorResponse('Generated reply but failed to save chat history.', 500);
    }

    await adminClient
      .from('ai_coach_settings')
      .update({ last_used_at: assistantAt.toISOString() })
      .eq('user_id', user.id);

    return jsonResponse({
      model_id: modelId,
      reply: replyText,
      messages: savedRows ?? [],
    });
  } catch (err) {
    if (err instanceof AuthError || err instanceof GeminiApiError) {
      return errorResponse(err.message, err.status);
    }
    console.error('[ai-coach-chat] unexpected error:', err);
    return errorResponse('Unexpected server error.', 500);
  }
});
