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
  action?: string;
  api_key?: string;
  model_id?: string;
  preferred_language?: string;
}

const VALID_ACTIONS = new Set(['connect', 'disconnect', 'update_model']);

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return errorResponse('Method not allowed. Use POST.', 405);
  }

  let body: AiCoachConnectPayload;
  try {
    const parsed = await req.json();
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return errorResponse('Request body must be a JSON object.', 400);
    }
    body = parsed as AiCoachConnectPayload;
  } catch {
    return errorResponse('Invalid JSON request body.', 400);
  }

  try {
    const { user, adminClient } = await requireAuthenticatedUser(req);
    const action = body.action ?? 'connect';
    if (!VALID_ACTIONS.has(action)) {
      return errorResponse('Invalid action. Use connect, update_model, or disconnect.', 400);
    }

    if (action === 'disconnect') {
      const { error: delErr } = await adminClient
        .from('ai_coach_secrets')
        .delete()
        .eq('user_id', user.id);
      if (delErr) {
        return errorResponse('Failed to remove saved Gemini API key.', 500);
      }

      const { error: updErr } = await adminClient
        .from('ai_coach_settings')
        .update({ is_connected: false })
        .eq('user_id', user.id);
      if (updErr) {
        return errorResponse('Failed to update AI Coach connection status.', 500);
      }

      return jsonResponse({ connected: false });
    }

    const modelId = sanitizeModelId(body.model_id);
    const explicitLang =
      body.preferred_language === 'en' || body.preferred_language === 'id'
        ? body.preferred_language
        : undefined;

    if (action === 'update_model') {
      const { data: secretRow, error: secLookupErr } = await adminClient
        .from('ai_coach_secrets')
        .select('user_id')
        .eq('user_id', user.id)
        .maybeSingle();
      if (secLookupErr) {
        return errorResponse('Failed to verify AI Coach key status.', 500);
      }
      if (!secretRow) {
        return errorResponse('Connect your personal Gemini API Key before switching models.', 400);
      }

      const updateFields: Record<string, unknown> = { model_id: modelId };
      if (explicitLang) {
        updateFields.preferred_language = explicitLang;
      }

      const { data: updated, error: updateErr } = await adminClient
        .from('ai_coach_settings')
        .update(updateFields)
        .eq('user_id', user.id)
        .eq('is_connected', true)
        .select('is_connected, model_id, preferred_language')
        .maybeSingle();

      if (updateErr) {
        return errorResponse('Failed to update AI Coach preferences.', 500);
      }
      if (!updated) {
        return errorResponse('Connect your personal Gemini API Key before switching models.', 400);
      }

      return jsonResponse({
        connected: Boolean(updated.is_connected),
        model_id: updated.model_id,
        preferred_language: updated.preferred_language,
      });
    }

    const apiKey = body.api_key?.trim();
    if (!apiKey || apiKey.length < 20) {
      return errorResponse('Enter a valid personal Gemini API Key from Google AI Studio.', 400);
    }

    // Verify user's personal Gemini key before encrypting and storing it.
    await verifyGeminiApiKey(apiKey, modelId);
    const encryptedKey = await encryptSecret(apiKey);
    const lang = explicitLang ?? 'id';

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
      // Best-effort rollback so secret & settings never diverge.
      await adminClient.from('ai_coach_secrets').delete().eq('user_id', user.id);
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
    console.error('[ai-coach-connect] unexpected error:', err);
    return errorResponse('Unexpected server error.', 500);
  }
});
