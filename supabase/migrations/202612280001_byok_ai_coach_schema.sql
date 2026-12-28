-- BYOK AI Coach Schema: per-user encrypted Gemini API keys (service_role only),
-- non-secret user AI settings, and persistent grounded chat history.

-- 1. Server-only encrypted per-user Gemini API keys (0 access for anon/authenticated)
CREATE TABLE public.ai_coach_secrets (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  api_key_encrypted text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_ai_coach_secrets_updated_at
  BEFORE UPDATE ON public.ai_coach_secrets
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

REVOKE ALL ON TABLE public.ai_coach_secrets FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.ai_coach_secrets TO service_role;
ALTER TABLE public.ai_coach_secrets ENABLE ROW LEVEL SECURITY;

-- 2. User-visible AI Coach settings (model choice, connection state, language)
CREATE TABLE public.ai_coach_settings (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  model_id text NOT NULL DEFAULT 'gemini-4-hydrogen'
    CHECK (model_id IN ('gemini-4-hydrogen', 'gemini-3.5-flash-lite')),
  is_connected boolean NOT NULL DEFAULT true,
  preferred_language text NOT NULL DEFAULT 'id'
    CHECK (preferred_language IN ('id', 'en')),
  last_used_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_ai_coach_settings_updated_at
  BEFORE UPDATE ON public.ai_coach_settings
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

REVOKE ALL ON TABLE public.ai_coach_settings FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.ai_coach_settings TO authenticated, service_role;
ALTER TABLE public.ai_coach_settings ENABLE ROW LEVEL SECURITY;

CREATE POLICY "ai_coach_settings_select_own"
  ON public.ai_coach_settings FOR SELECT TO authenticated
  USING ((select auth.uid()) = user_id);
CREATE POLICY "ai_coach_settings_insert_own"
  ON public.ai_coach_settings FOR INSERT TO authenticated
  WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "ai_coach_settings_update_own"
  ON public.ai_coach_settings FOR UPDATE TO authenticated
  USING ((select auth.uid()) = user_id)
  WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "ai_coach_settings_delete_own"
  ON public.ai_coach_settings FOR DELETE TO authenticated
  USING ((select auth.uid()) = user_id);

-- 3. Persistent AI Coach conversation & run-review history
CREATE TABLE public.ai_coach_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  activity_id uuid REFERENCES public.activities(id) ON DELETE SET NULL,
  role text NOT NULL CHECK (role IN ('user', 'assistant')),
  content text NOT NULL,
  model_id text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_ai_coach_messages_user_created
  ON public.ai_coach_messages (user_id, created_at DESC);
CREATE INDEX idx_ai_coach_messages_activity_id
  ON public.ai_coach_messages (activity_id)
  WHERE activity_id IS NOT NULL;

REVOKE ALL ON TABLE public.ai_coach_messages FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.ai_coach_messages TO authenticated, service_role;
ALTER TABLE public.ai_coach_messages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "ai_coach_messages_select_own"
  ON public.ai_coach_messages FOR SELECT TO authenticated
  USING ((select auth.uid()) = user_id);
CREATE POLICY "ai_coach_messages_insert_own"
  ON public.ai_coach_messages FOR INSERT TO authenticated
  WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "ai_coach_messages_delete_own"
  ON public.ai_coach_messages FOR DELETE TO authenticated
  USING ((select auth.uid()) = user_id);
