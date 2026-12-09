-- PaceKeong Initial PostgreSQL Schema, Indexes, Triggers & Row Level Security
-- Target: Supabase PostgreSQL 17 (Multi-user isolated via strict owner-only RLS)

-- 1. Non-exposed private schema for server-only secrets & privileged triggers
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

-- 2. Shared updated_at trigger function (SECURITY INVOKER + fixed search_path)
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- 3. User Profiles (1:1 with auth.users)
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text,
  max_hr smallint CHECK (max_hr BETWEEN 100 AND 230),
  resting_hr smallint CHECK (resting_hr BETWEEN 30 AND 120),
  vo2max_latest numeric(4,1) CHECK (vo2max_latest BETWEEN 15 AND 95),
  preferred_unit text NOT NULL DEFAULT 'km' CHECK (preferred_unit IN ('km', 'mi')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 4. Watch Sync Connections (non-secret status exposed to owner; secrets stay in private schema)
CREATE TABLE public.intervals_connections (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  athlete_id text NOT NULL,
  watch_model text,
  is_connected boolean NOT NULL DEFAULT true,
  last_synced_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE private.intervals_secrets (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  api_key_encrypted text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 5. Race Goals
CREATE TABLE public.race_goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  race_name text NOT NULL,
  race_date date NOT NULL,
  target_distance_km numeric(6,2) NOT NULL CHECK (target_distance_km > 0),
  target_time_sec integer NOT NULL CHECK (target_time_sec > 0),
  cut_off_time_sec integer CHECK (cut_off_time_sec > 0),
  weekly_run_days smallint NOT NULL DEFAULT 4 CHECK (weekly_run_days BETWEEN 1 AND 7),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 6. Shoe Rotation Closet
CREATE TABLE public.shoes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  brand text NOT NULL,
  model text NOT NULL,
  role text NOT NULL DEFAULT 'easy' CHECK (role IN ('easy', 'tempo', 'long_run', 'race', 'recovery', 'all_rounder')),
  current_km numeric(7,2) NOT NULL DEFAULT 0 CHECK (current_km >= 0),
  max_km numeric(7,2) NOT NULL DEFAULT 600 CHECK (max_km > 0),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 7. Planned Training Sessions
CREATE TABLE public.training_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  goal_id uuid REFERENCES public.race_goals(id) ON DELETE CASCADE,
  recommended_shoe_id uuid REFERENCES public.shoes(id) ON DELETE SET NULL,
  scheduled_date date NOT NULL,
  phase text NOT NULL CHECK (phase IN ('base', 'endurance', 'peak', 'taper')),
  session_type text NOT NULL CHECK (session_type IN ('easy', 'long_run', 'tempo', 'interval', 'recovery', 'strength', 'race')),
  title text NOT NULL,
  target_distance_km numeric(6,2) CHECK (target_distance_km >= 0),
  target_hr_min smallint CHECK (target_hr_min BETWEEN 60 AND 220),
  target_hr_max smallint CHECK (target_hr_max BETWEEN 60 AND 220),
  structured_steps_json jsonb NOT NULL DEFAULT '[]'::jsonb,
  pushed_to_watch_at timestamptz,
  status text NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'completed', 'missed', 'skipped')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 8. Synced Running Activities & Telemetry
CREATE TABLE public.activities (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  shoe_id uuid REFERENCES public.shoes(id) ON DELETE SET NULL,
  session_id uuid REFERENCES public.training_sessions(id) ON DELETE SET NULL,
  external_source text NOT NULL DEFAULT 'intervals_icu' CHECK (external_source IN ('intervals_icu', 'manual', 'health_connect')),
  external_activity_id text,
  title text NOT NULL DEFAULT 'Run',
  started_at timestamptz NOT NULL,
  distance_km numeric(6,2) NOT NULL CHECK (distance_km >= 0),
  duration_sec integer NOT NULL CHECK (duration_sec > 0),
  avg_pace_sec_km integer CHECK (avg_pace_sec_km > 0),
  avg_hr smallint CHECK (avg_hr BETWEEN 40 AND 230),
  max_hr smallint CHECK (max_hr BETWEEN 40 AND 230),
  avg_cadence smallint CHECK (avg_cadence BETWEEN 60 AND 260),
  elevation_gain_m numeric(7,1) CHECK (elevation_gain_m >= 0),
  cardiac_drift_pct numeric(5,2),
  training_load numeric(6,1),
  gct_ms smallint CHECK (gct_ms BETWEEN 100 AND 500),
  vertical_osc_cm numeric(4,1) CHECK (vertical_osc_cm BETWEEN 2 AND 25),
  balance_left_pct numeric(4,1) CHECK (balance_left_pct BETWEEN 30 AND 70),
  route_polyline text,
  hr_zones_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  splits_json jsonb NOT NULL DEFAULT '[]'::jsonb,
  anomalies_json jsonb NOT NULL DEFAULT '[]'::jsonb,
  rpe smallint CHECK (rpe BETWEEN 1 AND 10),
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, external_source, external_activity_id)
);

-- 9. Daily Wellness & Readiness Logs (Huawei TruSense via Intervals.icu)
CREATE TABLE public.wellness_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  log_date date NOT NULL,
  resting_hr smallint CHECK (resting_hr BETWEEN 30 AND 120),
  hrv_ms numeric(5,1) CHECK (hrv_ms > 0),
  sleep_hours numeric(4,2) CHECK (sleep_hours BETWEEN 0 AND 24),
  sleep_score smallint CHECK (sleep_score BETWEEN 0 AND 100),
  vo2max numeric(4,1) CHECK (vo2max BETWEEN 15 AND 95),
  steps integer CHECK (steps >= 0),
  ctl_fitness numeric(6,2),
  atl_fatigue numeric(6,2),
  tsb_form numeric(6,2),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, log_date)
);

-- 10. Saved Run Share Studio Presets
CREATE TABLE public.share_presets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  preset_name text NOT NULL,
  layout_config_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  is_default boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 11. Indexes on foreign keys and primary access patterns
CREATE INDEX idx_race_goals_user_id ON public.race_goals (user_id);
CREATE INDEX idx_shoes_user_id ON public.shoes (user_id);
CREATE INDEX idx_training_sessions_user_date ON public.training_sessions (user_id, scheduled_date);
CREATE INDEX idx_training_sessions_goal_id ON public.training_sessions (goal_id);
CREATE INDEX idx_training_sessions_shoe_id ON public.training_sessions (recommended_shoe_id);
CREATE INDEX idx_activities_user_started ON public.activities (user_id, started_at DESC);
CREATE INDEX idx_activities_shoe_id ON public.activities (shoe_id);
CREATE INDEX idx_activities_session_id ON public.activities (session_id);
CREATE INDEX idx_wellness_logs_user_date ON public.wellness_logs (user_id, log_date DESC);
CREATE INDEX idx_share_presets_user_id ON public.share_presets (user_id);

-- 12. Attach updated_at triggers
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_intervals_connections_updated_at BEFORE UPDATE ON public.intervals_connections FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_intervals_secrets_updated_at BEFORE UPDATE ON private.intervals_secrets FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_race_goals_updated_at BEFORE UPDATE ON public.race_goals FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_shoes_updated_at BEFORE UPDATE ON public.shoes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_training_sessions_updated_at BEFORE UPDATE ON public.training_sessions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_activities_updated_at BEFORE UPDATE ON public.activities FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_wellness_logs_updated_at BEFORE UPDATE ON public.wellness_logs FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_share_presets_updated_at BEFORE UPDATE ON public.share_presets FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 13. Auto-create profile row when a new user signs up via Supabase Auth
-- Kept in non-exposed `private` schema so it cannot be invoked over the Data API.
CREATE OR REPLACE FUNCTION private.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name)
  VALUES (NEW.id, NEW.raw_user_meta_data ->> 'full_name')
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION private.handle_new_user();

-- 14. Explicit least-privilege API grants (authenticated only; anon has zero access)
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON
  public.profiles,
  public.intervals_connections,
  public.race_goals,
  public.shoes,
  public.training_sessions,
  public.activities,
  public.wellness_logs,
  public.share_presets
TO authenticated;

-- 15. Enable Row Level Security on every table (including private schema defense-in-depth)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.intervals_connections ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.intervals_secrets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.race_goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shoes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.training_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wellness_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.share_presets ENABLE ROW LEVEL SECURITY;

-- 16. Strict owner-only RLS policies (scalar subquery auth.uid() for plan caching)
-- profiles (ownership key: id)
CREATE POLICY "profiles_select_own" ON public.profiles FOR SELECT TO authenticated USING ((select auth.uid()) = id);
CREATE POLICY "profiles_insert_own" ON public.profiles FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = id);
CREATE POLICY "profiles_update_own" ON public.profiles FOR UPDATE TO authenticated USING ((select auth.uid()) = id) WITH CHECK ((select auth.uid()) = id);
CREATE POLICY "profiles_delete_own" ON public.profiles FOR DELETE TO authenticated USING ((select auth.uid()) = id);

-- intervals_connections
CREATE POLICY "intervals_connections_select_own" ON public.intervals_connections FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "intervals_connections_insert_own" ON public.intervals_connections FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "intervals_connections_update_own" ON public.intervals_connections FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "intervals_connections_delete_own" ON public.intervals_connections FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);

-- race_goals
CREATE POLICY "race_goals_select_own" ON public.race_goals FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "race_goals_insert_own" ON public.race_goals FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "race_goals_update_own" ON public.race_goals FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "race_goals_delete_own" ON public.race_goals FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);

-- shoes
CREATE POLICY "shoes_select_own" ON public.shoes FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "shoes_insert_own" ON public.shoes FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "shoes_update_own" ON public.shoes FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "shoes_delete_own" ON public.shoes FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);

-- training_sessions
CREATE POLICY "training_sessions_select_own" ON public.training_sessions FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "training_sessions_insert_own" ON public.training_sessions FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "training_sessions_update_own" ON public.training_sessions FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "training_sessions_delete_own" ON public.training_sessions FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);

-- activities
CREATE POLICY "activities_select_own" ON public.activities FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "activities_insert_own" ON public.activities FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "activities_update_own" ON public.activities FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "activities_delete_own" ON public.activities FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);

-- wellness_logs
CREATE POLICY "wellness_logs_select_own" ON public.wellness_logs FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "wellness_logs_insert_own" ON public.wellness_logs FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "wellness_logs_update_own" ON public.wellness_logs FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "wellness_logs_delete_own" ON public.wellness_logs FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);

-- share_presets
CREATE POLICY "share_presets_select_own" ON public.share_presets FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "share_presets_insert_own" ON public.share_presets FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "share_presets_update_own" ON public.share_presets FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "share_presets_delete_own" ON public.share_presets FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);
