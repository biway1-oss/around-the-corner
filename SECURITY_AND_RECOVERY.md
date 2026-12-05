# V106 security and recovery gates — private pilot preparation
2026-12-05. No launch or live-payment approval.
## Current controls
- All public marketplace tables are expected to use RLS; photo and portfolio buckets are private. Verify catalog and participant, outsider and administrator test cases after migrations.
- Server-only Stripe test key and webhook secrets; never copy into HTML, GitHub, screenshots or chat. Existing historical sandbox payments remain separate from internal simulations. Keep real-mode secrets absent until approved.
- Approved sandbox providers only. New reservations default to direct charges; eligible quote IDs are returned only for the authenticated customer. The reservation RPC remains service-role only.
- Administrator authorization is checked server-side, not inferred from email or editable user metadata. Require MFA before production administrative operations; do not enable a mandatory MFA gate until the owner enrolls and tests recovery. Verify admin revocation and session isolation.
## Required configuration
- Supabase Dashboard > Authentication: inspect password policy; enable leaked-password protection if available on plan; set strong minimum length and password requirements, confirm email verification and reset links. Do not claim enabled until verified. See https://supabase.com/docs/guides/auth/password-security .
- Enable MFA on owner accounts at GitHub, Supabase, Stripe and email provider. Store recovery codes in owner-controlled secure storage, never in repository.
- Restrict collaborators, rotate any exposed credentials, verify email sender and rate limits. Test unauthorized writes, session expiration, signed photo link expiry, abuse reporting, and account recovery.
## Backup and restore
- GitHub versioned source is not a database or storage backup. Record deployment SHA, migration history, function versions and configuration names (not values).
- Check actual Supabase plan and available backup schedule. Export encrypted logical database backups to owner-controlled private storage, including schema, roles/grants/policies, application records and auth information as supported. Separately back up private object storage; database backups do not contain stored file bytes. Do not export user data into public GitHub.
- Restore into an isolated non-production project with only test Stripe keys, isolated email settings and disabled external webhooks/automations. Verify counts and sample records, permissions, account login, photos, no cross-account data, webhook reconciliation and rollback steps. Record date, duration and results; no restore has been performed yet.
- Suggested initial recovery objective: daily backups, recover within one business day; confirm actual achievable objectives before promises.
- Incident response: restrict checkout/onboarding, preserve redacted evidence, revoke affected sessions/keys, assess notification duties and restore only after review.
Reference: https://supabase.com/docs/guides/platform/backups
## Release gate
No pilot until password protection or accepted alternative, MFA, backup/restore evidence and device/role acceptance tests are reviewed. No real charges or bank payouts until separate Stripe approval and owner authorization.
