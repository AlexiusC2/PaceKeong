-- Huawei-First Enhancements: Default Shoe Rotation, Auto-Mileage Recalculation,
-- Activity Type Separation (Run vs Walk vs Strength), Location & Post-Run Feel Tags.

-- 1. Shoe rotation defaults and baseline mileage (pre-PaceKeong wear)
ALTER TABLE public.shoes
  ADD COLUMN IF NOT EXISTS initial_km numeric(7,2) NOT NULL DEFAULT 0 CHECK (initial_km >= 0),
  ADD COLUMN IF NOT EXISTS is_default boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS default_for_types text[] NOT NULL DEFAULT '{}'::text[];

-- Enforce at most one global default shoe per user.
CREATE UNIQUE INDEX IF NOT EXISTS idx_shoes_single_default_per_user
  ON public.shoes (user_id)
  WHERE is_default = true;

-- 2. Activity classification, indoor flag, editable location, and post-run feel tags
ALTER TABLE public.activities
  ADD COLUMN IF NOT EXISTS activity_type text NOT NULL DEFAULT 'run'
    CHECK (activity_type IN ('run', 'trail_run', 'treadmill', 'walk', 'strength', 'other')),
  ADD COLUMN IF NOT EXISTS is_indoor boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS location_label text,
  ADD COLUMN IF NOT EXISTS feel_tags text[] NOT NULL DEFAULT '{}'::text[];

CREATE INDEX IF NOT EXISTS idx_activities_user_type_started
  ON public.activities (user_id, activity_type, started_at DESC);

-- 3. Automatic shoe mileage recalculation (only running activities count toward shoe wear)
CREATE OR REPLACE FUNCTION public.recalculate_shoe_mileage(p_shoe_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  IF p_shoe_id IS NULL THEN
    RETURN;
  END IF;

  UPDATE public.shoes s
  SET current_km = s.initial_km + COALESCE((
    SELECT SUM(a.distance_km)
    FROM public.activities a
    WHERE a.shoe_id = s.id
      AND a.activity_type IN ('run', 'trail_run', 'treadmill')
  ), 0)
  WHERE s.id = p_shoe_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.trg_sync_shoe_mileage_from_activity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM public.recalculate_shoe_mileage(OLD.shoe_id);
    RETURN OLD;
  END IF;

  IF TG_OP = 'UPDATE' AND OLD.shoe_id IS DISTINCT FROM NEW.shoe_id THEN
    PERFORM public.recalculate_shoe_mileage(OLD.shoe_id);
  END IF;

  PERFORM public.recalculate_shoe_mileage(NEW.shoe_id);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_activities_sync_shoe_mileage ON public.activities;
CREATE TRIGGER trg_activities_sync_shoe_mileage
  AFTER INSERT OR UPDATE OF shoe_id, distance_km, activity_type OR DELETE
  ON public.activities
  FOR EACH ROW
  EXECUTE FUNCTION public.trg_sync_shoe_mileage_from_activity();

-- Keep current_km synced if the user edits initial_km on a shoe.
CREATE OR REPLACE FUNCTION public.trg_sync_shoe_initial_km()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.current_km = NEW.initial_km;
  ELSIF NEW.initial_km IS DISTINCT FROM OLD.initial_km THEN
    NEW.current_km = NEW.initial_km + COALESCE((
      SELECT SUM(a.distance_km)
      FROM public.activities a
      WHERE a.shoe_id = NEW.id
        AND a.activity_type IN ('run', 'trail_run', 'treadmill')
    ), 0);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_shoes_sync_initial_km ON public.shoes;
CREATE TRIGGER trg_shoes_sync_initial_km
  BEFORE INSERT OR UPDATE OF initial_km
  ON public.shoes
  FOR EACH ROW
  EXECUTE FUNCTION public.trg_sync_shoe_initial_km();

-- 4. Atomic RLS-enforced helper to switch a user's default running shoe in one transaction
CREATE OR REPLACE FUNCTION public.set_default_shoe(p_shoe_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := (select auth.uid());
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  UPDATE public.shoes
  SET is_default = false
  WHERE user_id = v_uid
    AND is_default = true
    AND id <> p_shoe_id;

  UPDATE public.shoes
  SET is_default = true
  WHERE user_id = v_uid
    AND id = p_shoe_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.set_default_shoe(uuid) TO authenticated;
