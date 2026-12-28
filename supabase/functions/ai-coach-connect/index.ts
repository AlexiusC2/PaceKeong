import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

import { AuthError, requireAuthenticatedUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { encryptSecret } from '../_shared/crypto.ts';
import {
  GeminiApiError,
  sanitizeModelId,
  verifyGeminiApiKey,
} from '../_shared/gemini_client.ts';

interface AiCoachConnectPayload {
  action?: 'connect' | 'disconnect' | 'update_model';
  api_key?: string;
  model_id?: string;
  preferred_language?: 'id' | 'en';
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
    const body = (await req.json()) as AiCoachConnectPayload;
    const action = body.action ?? 'connect';

    if (action === 'disconnect') {
      await adminClient.from('ai_coach_secrets').delete().eq('user_id', user.id);
      await adminClient
        .from('ai_coach_settings')
        .update({ is_connected: false })
        .eq('user_id', user.id);

      return jsonResponse({ connected: false });
    }

    const modelId = sanitizeModelId(body.model_id);
    const lang = body.preferred_language === 'en' ? 'en' : 'id';

    if (action === 'update_model') {
      const { error: updateErr } = await adminClient
        .from('ai_coach_settings')
        .update({ model_id: modelId, preferred_language: lang })
        .eq('user_id', user.id);
      if (updateErr) {
        return errorResponse('Failed to update AI Coach preferences.', 500);
      }
      return jsonResponse({ connected: true, model_id: modelId, preferred_language: lang });
    }

    const apiKey = body.api_key?.trim();
    if (!apiKey || apiKey.length < 20) {
      return errorResponse('Enter a valid personal Gemini API Key from Google AI Studio.', 400);
    }

    // Verify user's personal Gemini key before encrypting and storing it.
    await verifyGeminiApiKey(apiKey, modelId);
    const encryptedKey = await encryptSecret(apiKey);

    const { error: secErr } = await adminClient.from('ai_coach_secrets').upsert(
      {
        user_id: user.id,
        api_key_encrypted: encryptedKey,
      },
      { onConflict: 'user_id' },
    );
    if (secErr) {
      return errorResponse('Failed to store encrypted Gemini API key.', 500);
    }

    const { error: setErr } = await adminClient.from('ai_coach_settings').upsert(
      {
        user_id: user.id,
        model_id: modelId,
        is_connected: true,
        preferred_language: lang,
      },
      { onConflict: 'user_id' },
    );
    if (setErr) {
      return errorResponse('Failed to save AI Coach settings.', 500);
    }

    return jsonResponse({
      connected: true,
      model_id: modelId,
      preferred_language: lang,
    });
  } catch (err) {
    if (err instanceof AuthError || err instanceof GeminiApiError) {
      return errorResponse(err.message, err.status);
    }
    const message = err instanceof Error ? err.message : 'Unexpected server error.';
    return errorResponse(message, 500);
  }
});
