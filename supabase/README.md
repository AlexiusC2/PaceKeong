# PaceKeong Supabase Backend

This folder stores declarative/versioned SQL migrations and future Edge Functions for PaceKeong.

## Security Architecture

- **Strict Row Level Security (RLS):** Every exposed table in `public` enforces owner-only access (`TO authenticated`, `(select auth.uid()) = user_id`). The `anon` role has zero table privileges.
- **Secret Isolation:** Encrypted Intervals.icu API keys live in `private.intervals_secrets` inside a non-exposed `private` schema, accessible only to server-side Edge Functions (`service_role`).
- **Auto Profile Provisioning:** `private.handle_new_user()` automatically inserts a `public.profiles` row when a user signs up via Supabase Auth.
