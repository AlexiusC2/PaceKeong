-- Grant PostgREST CRUD privileges to service_role for Edge Functions (intervals-connect,
-- intervals-sync, intervals-push-workout) while keeping anon/authenticated revoked on intervals_secrets.
GRANT SELECT, INSERT, UPDATE, DELETE ON
  public.profiles,
  public.intervals_connections,
  public.intervals_secrets,
  public.race_goals,
  public.shoes,
  public.training_sessions,
  public.activities,
  public.wellness_logs,
  public.share_presets
TO service_role;

-- Ensure service_role can invoke helper functions (e.g. recalculate_shoe_mileage).
GRANT EXECUTE ON FUNCTION public.recalculate_shoe_mileage(uuid) TO service_role;
