import { GoogleGenAI } from 'npm:@google/genai@^3.8.0';

export const DEFAULT_GEMINI_MODEL = 'gemini-4-hydrogen';
export const ALLOWED_GEMINI_MODELS = new Set([
  'gemini-4-hydrogen',
  'gemini-3.5-flash-lite',
]);

export function sanitizeModelId(raw?: string): string {
  const trimmed = raw?.trim();
  if (trimmed && ALLOWED_GEMINI_MODELS.has(trimmed)) {
    return trimmed;
  }
  return DEFAULT_GEMINI_MODEL;
}

export class GeminiApiError extends Error {
  constructor(
    message: string,
    public readonly status: number,
  ) {
    super(message);
  }
}

function mapGeminiError(err: unknown, fallback: string): GeminiApiError {
  const msg = err instanceof Error ? err.message : String(err);
  const lower = msg.toLowerCase();
  if (
    lower.includes('api key not valid') ||
    lower.includes('api_key_invalid') ||
    lower.includes('401') ||
    lower.includes('403') ||
    lower.includes('permission_denied')
  ) {
    return new GeminiApiError(
      'Invalid Gemini API Key. Verify your personal key in Google AI Studio.',
      401,
    );
  }
  if (lower.includes('429') || lower.includes('quota') || lower.includes('resource_exhausted')) {
    return new GeminiApiError(
      'Your personal Gemini API key hit its rate/quota limit. Wait a moment or switch to Gemini 3.5 Flash-Lite.',
      429,
    );
  }
  return new GeminiApiError(fallback, 502);
}

export async function verifyGeminiApiKey(apiKey: string, modelId?: string): Promise<void> {
  const model = sanitizeModelId(modelId);
  try {
    const ai = new GoogleGenAI({ apiKey });
    const interaction = await ai.interactions.create({
      model,
      input: 'Reply with OK.',
      store: false,
      generation_config: {
        thinking_level: 'low',
        max_output_tokens: 64,
      },
    });
    if (!interaction?.id && !interaction?.output_text) {
      throw new Error('Empty response from Gemini API.');
    }
  } catch (err) {
    throw mapGeminiError(err, 'Failed to verify Gemini API key. Please retry.');
  }
}

export async function generateCoachReply(params: {
  apiKey: string;
  modelId: string;
  systemInstruction: string;
  prompt: string;
}): Promise<string> {
  const model = sanitizeModelId(params.modelId);
  try {
    const ai = new GoogleGenAI({ apiKey: params.apiKey });
    const interaction = await ai.interactions.create({
      model,
      system_instruction: params.systemInstruction,
      input: params.prompt,
      store: false,
      generation_config: {
        thinking_level: 'low',
        max_output_tokens: 2048,
      },
    });

    const text = interaction.output_text?.trim();
    if (!text) {
      throw new GeminiApiError('AI Coach returned an empty response. Please retry.', 502);
    }
    return text;
  } catch (err) {
    if (err instanceof GeminiApiError) {
      throw err;
    }
    throw mapGeminiError(err, 'AI Coach request failed. Please retry.');
  }
}
