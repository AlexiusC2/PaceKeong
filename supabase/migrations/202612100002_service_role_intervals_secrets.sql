-- Allow Edge Functions (service_role) to read/write encrypted Intervals.icu API keys
-- over PostgREST while revoking all privileges from anon and authenticated roles.

DROP TABLE IF EXISTS private.intervals_secrets;

CREATE TABLE public.intervals_secrets (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  api_key_encrypted text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_intervals_secrets_updated_at
  BEFORE UPDATE ON public.intervals_secrets
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

REVOKE ALL ON TABLE public.intervals_secrets FROM PUBLIC, anon, authenticated;
ALTER TABLE public.intervals_secrets ENABLE ROW LEVEL SECURITY;
