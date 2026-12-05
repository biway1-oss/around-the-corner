# Around the Corner — launch readiness
Updated 2026-12-05, V89. This is a testing checklist, not a launch approval.

## Verified so far
- [x] Inline JavaScript syntax checks for V89 (26 sections).
- [x] Database row-level security enabled on public tables.
- [x] Marketplace storage buckets configured as private.
- [x] Portfolio filename validation tests (valid slots 01 and 10, invalid slot and extension rejected).
- [x] Database policies updated to support accepted providers' booked jobs and published portfolio images.
- [x] Frontend job photo account/refresh guards and short-lived image links.
- [x] Live payment controls remain disabled.

## Required before a controlled pilot
- [ ] Two-account browser test: registration, email confirmation, login/logout, account changes and password recovery.
- [ ] Customer job with multiple photos; provider opens details and sends quote; unrelated account denied private thread and photos.
- [ ] Multiple provider quotes; customer accepts exactly one; booked job no longer public; accepted provider retains job access.
- [ ] Scheduling, mutual completion, verified reviews, cancellation and dispute paths.
- [ ] Provider listing, multiple trades, portfolio upload, publish/unpublish and shareable link.
- [ ] Stripe Connect sandbox onboarding, payment success/failure, webhook replay, refund, and payout testing; validate 2% labour-only commission separately from processing fees.
- [ ] Confirm mobile usability and accessibility on Android, iOS and desktop.
- [ ] Review password protection, abuse prevention, backup and restoration procedures.
- [ ] Review Canadian/Ontario privacy, consumer protection, contractor licensing, insurance, payment and tax obligations with appropriate professionals; publish reviewed terms, privacy, cancellation and dispute policies.
- [ ] Confirm administrator support workflow and monitoring.
- [ ] Obtain owner approval before activating live payments, public pilot or paid promotion.

## Evidence standard
Record version, test date, expected and actual result. Static checks, catalog inspection and test-mode simulations do not substitute for end-to-end browser or Stripe sandbox tests. Never store customer information, credentials, API keys or private evidence in this repository.
