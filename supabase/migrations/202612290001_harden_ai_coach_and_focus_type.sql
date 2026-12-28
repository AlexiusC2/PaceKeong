-- Harden ai_coach_settings (server-managed writes only) and add explicit
-- focus_type ('daily' | 'race') to race_goals to eliminate fragile name heuristics.

REVOKE INSERT, UPDATE, DELETE ON TABLE public.ai_coach_settings FROM authenticated;
DROP POLICY IF EXISTS "ai_coach_settings_insert_own" ON public.ai_coach_settings;
DROP POLICY IF EXISTS "ai_coach_settings_update_own" ON public.ai_coach_settings;
DROP POLICY IF EXISTS "ai_coach_settings_delete_own" ON public.ai_coach_settings;
ALTER TABLE public.ai_coach_settings ALTER COLUMN is_connected SET DEFAULT false;

ALTER TABLE public.race_goals
  ADD COLUMN IF NOT EXISTS focus_type text NOT NULL DEFAULT 'race'
  CHECK (focus_type IN ('daily', 'race'));

UPDATE public.race_goals
SET focus_type = 'daily'
WHERE lower(race_name) LIKE '%daily%'
   OR lower(race_name) = 'daily running fitness';
