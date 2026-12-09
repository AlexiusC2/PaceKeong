import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

import { AuthError, requireAuthenticatedUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { encryptSecret } from '../_shared/crypto.ts';
import { fetchAthleteProfile, IntervalsApiError } from '../_shared/intervals_client.ts';

interface ConnectPayload {
  athlete_id?: string;
  api_key?: string;
  watch_model?: string;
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
    const body = (await req.json()) as ConnectPayload;

    const athleteId = body.athlete_id?.trim();
    const apiKey = body.api_key?.trim();
    const watchModel = body.watch_model?.trim() || 'Huawei Watch Fit 5';

    if (!athleteId || !apiKey) {
      return errorResponse('Both athlete_id and api_key are required.', 400);
    }

    // Verify credentials directly against Intervals.icu before storing anything.
    const athlete = await fetchAthleteProfile(athleteId, apiKey);
    const encryptedKey = await encryptSecret(apiKey);

    const { error: secretErr } = await adminClient.from('intervals_secrets').upsert(
      {
        user_id: user.id,
        api_key_encrypted: encryptedKey,
      },
      { onConflict: 'user_id' },
    );
    if (secretErr) {
      return errorResponse('Failed to store encrypted watch credentials.', 500);
    }

    const { error: connErr } = await adminClient.from('intervals_connections').upsert(
      {
        user_id: user.id,
        athlete_id: athlete.id || athleteId,
        watch_model: watchModel,
        is_connected: true,
      },
      { onConflict: 'user_id' },
    );
    if (connErr) {
      return errorResponse('Failed to save watch connection status.', 500);
    }

    // Backfill resting/max HR into profile when Intervals.icu provides them.
    const profilePatch: Record<string, unknown> = {};
    if (typeof athlete.restingHR === 'number' && athlete.restingHR >= 30 && athlete.restingHR <= 120) {
      profilePatch.resting_hr = Math.round(athlete.restingHR);
    }
    if (typeof athlete.max_hr === 'number' && athlete.max_hr >= 100 && athlete.max_hr <= 230) {
      profilePatch.max_hr = Math.round(athlete.max_hr);
    }
    if (Object.keys(profilePatch).length > 0) {
      await adminClient.from('profiles').update(profilePatch).eq('id', user.id);
    }

    return jsonResponse({
      connected: true,
      athlete_id: athlete.id || athleteId,
      athlete_name: athlete.name ?? null,
      watch_model: watchModel,
    });
  } catch (err) {
    if (err instanceof AuthError || err instanceof IntervalsApiError) {
      return errorResponse(err.message, err.status);
    }
    const message = err instanceof Error ? err.message : 'Unexpected server error.';
    return errorResponse(message, 500);
  }
});
