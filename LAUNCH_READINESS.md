# Around the Corner — launch readiness
Updated 2026-12-05, V102. This is a testing checklist, not a launch approval. Later verified evidence supersedes earlier historical pending items.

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

## V90 payment audit
- [x] Confirmed Stripe connector targets Around the Corner sandbox, not live mode.
- [x] Both simulation and Stripe reservation database functions require CAD, accepted quote, completed schedule and both parties' completion confirmations for new records.
- [x] Verified existing per-quote duplicate guards and six commission arithmetic cases (including materials-only and cent rounding).
- [x] Mapped a test provider and completed a genuine CAD sandbox checkout and successful payment webhook reconciliation (V94).
- [ ] Verify compromised-password protection warning and resolve before pilot.

## V94 sandbox payment and refund evidence
- [x] Customer completed hosted Stripe checkout for CAD $350 ($250 labour, $100 non-commissionable expenses); Stripe confirmed success and Supabase recorded payment confirmation.
- [x] Stripe application fee was CAD $5, exactly 2% of labour. Destination-charge processing fee was CAD $13.25 in this test.
- [x] Full sandbox refund succeeded; verified $350 refunded, $350 transfer reversed and $5 application fee refunded using Stripe read-back.
- [x] Persist verified original full refund and display it separately from historical paid status (V95 database and frontend code; browser verification pending).
- [ ] Verify automated direct-charge refund webhook reconciliation, including partial refunds and event replays.
- [ ] Migrate to and test direct charges with connected-account fee responsibility, correct merchant identity and connected-account webhook reconciliation. Retest refunds, disputes, payouts and failure/replay handling before live payments.
- [ ] Confirm tax and fee treatment before launch. All above activity was sandbox only; no real payments authorized.

## V95 direct-charge migration (sandbox)
- [x] Confirmed test connected account has card payments enabled and Stripe fee payer set to the connected account.
- [x] Existing destination-charge history retained; verified full CAD $350 refund stored, authenticated clients cannot update refund amount.
- [x] Deployed direct-charge checkout code, account-scoped webhook signature validation, refund reconciliation and guard against new destination checkouts. Direct checkout is blocked until the separate connected-account signing secret is configured.
- [x] Created separate connected-account sandbox event destination, and a private unpaid CAD $350 direct-charge test reservation.
- [x] Frontend displays both sandbox records with refund totals and charge mode; 26 inline scripts passed syntax validation.
- [ ] Save separate connected-account webhook signing secret in Supabase Edge Function Secrets, complete direct checkout and verify actual fee allocation, payment/refund webhook delivery and browser history. Test booking reservation expires after 23 hours if no checkout is created; reconcile before retrying an expired attempt.
- [ ] Resolve remaining merchant-of-record, fee, refund/dispute, payout and tax obligations before launch. No live payments enabled.

## V95 direct-charge successful test
- [x] Hosted direct-charge sandbox checkout completed for CAD $350; Supabase recorded paid timestamp and payment intent via connected-account reconciliation.
- [x] Stripe platform application fee verified at CAD $5.00, with balance transaction fee $0 and net $5.00. Stripe expanded charge balance transaction subsequently confirmed provider paid CAD $13.25 processing fee and $5 application fee, net CAD $331.75; platform application-fee balance transaction net CAD $5.00. Sandbox balances pending, not payouts.
- [x] Fixed removed Checkout API payment_method_types parameter using allowed_payment_method_types; recovered rejected fixture with connected-account session lookup and stable replacement idempotency key.
- [ ] Test direct-charge refund and automated refund status reconciliation, payout readiness, failure and replay cases. Direct test payment remains unrefunded. No real payments enabled.

## V96–V102 preparation
- [x] V96: Added sandbox-only full-refund action for the single existing private direct-charge fixture, authenticated original customer only, fixed amount and account, verified Stripe charge, prior refund lookup, stable idempotency key, application-fee refund, signed-webhook reconciliation. User-triggered full refund subsequently succeeded and webhook reconciliation verified (V99). The unilateral test action has now been retired.
- [x] V97: Deployed administrator-only read-only diagnostics for the test provider's card payments, payouts, fee payer, outstanding requirements and connected webhook configuration. Bank payouts remain restricted and untested.
- [x] V98: Improved private support guidance for cancellations and disputes without changing booking or refund state. End-to-end support testing remains pending.
- [x] V99: 33/33 public tables have RLS; security advisor warning remains for leaked-password protection. Subsequent database connector errors prevented completing participant/outsider permission re-test and storage verification this session.
- [x] V100: All 26 inline scripts parsed; eight static guards and UI checks passed. Device testing remains pending.
- [x] V101–V102: Prepared draft policy decisions and operational acceptance matrix in [PILOT_ACCEPTANCE_RUNBOOK.md](PILOT_ACCEPTANCE_RUNBOOK.md); not approved legal terms, completed tests, or public launch authorization.
- [ ] Confirm full direct-charge refund in Stripe and ledger; replay and partial refund behavior; provider payouts; end-to-end user and admin tests; secure backups; approved legal, tax and operational policies; explicit launch approval. No-go for live payments until cleared.

## V99 mutual refund agreement
- [x] Direct-charge sandbox full refund independently verified: $350 customer refund, $5 application fee refunded; database automatically recorded $350 refunded via signed webhook.
- [x] Retired the one-sided test refund action on the server and frontend. No client can initiate a Stripe refund through this action.
- [x] Added itemized refund proposals for unrefunded paid direct-charge sandbox bookings. Separate labour and materials amounts, required explanation, distinct proposer and deciding party, immutable decided amounts, decline/counterproposal, withdrawal and agreed-awaiting-review status. No funds move on agreement. Disagreement goes to existing support; statutory rights and mandatory disputes/refunds cannot be waived.
- [x] Rollback-only database test verified amount bounds, participant-only access, proposer cannot self-approve, outsider denial, one active request, decline/counterproposal, both-party approval, replay denial, approval does not mutate payment ledger, and original refund history restored. 26 frontend scripts passed syntax checks.
- [ ] Test in two separate browser accounts using a new sandbox fixture. Implement administrator execution and reconciliation only after reviewed agreement; partial labour/material refunds need separate application-fee handling to preserve labour-only commission. Confirm notices, dispute/consumer rights and exception handling before live launch. Live payments disabled.

## V100 mutual-refund acceptance test
- [x] Created fresh private completed CAD $350 sandbox booking ($250 labour, $100 materials) with the existing designated test participants; direct-charge reservation is unpaid. V100 frontend exposes the test booking; all 26 scripts parse.
- [x] Verified database refuses false paid state without required Stripe references. A rollback-only role-based test passed: unpaid/already-refunded booking denied; customer full refund proposal; provider decline; provider counterproposal withdrawal; other party cannot withdraw; final $200 labour-only counterproposal with $0 materials refund; customer approval; outsider read/approval denied; self-approval and replay denied; agreement does not change ledger. Original refunded history and fresh unpaid reservation preserved. No Stripe refund triggered.
- [ ] Complete actual browser checkout for the fresh fixture and test agreement controls in both signed-in accounts. Administrator review/approval queue and partial-refund execution with correct labour-only commission reconciliation are still unimplemented. No real payments authorized.

## V101 administrator sandbox settlement
- [x] V100 actual $350 direct-charge sandbox payment recorded by signed webhook. Test customer proposed $250 labour refund/$0 materials. Using designated test-account roles, provider declined and counterproposed $200 labour/$0 materials; customer agreed. Agreement persisted, ledger remained unrefunded.
- [x] Deployed fixed-fixture administrator-only sandbox review/execution endpoint. Separate exact $200 customer refund and $4 application-fee refund preserve the $100 materials amount and $1 retained platform commission. Validates both-party agreement, distinct admin, expected account, sandbox charge and fee; stable idempotency keys, existing-refund checks, bounded retry window, final Stripe readback. Ordinary users cannot edit admin approval or settlement columns. Eight calculation/history checks and nine static guards passed; 26 frontend scripts parsed. Security advisor still flags disabled leaked-password protection.
- [ ] Administrator must sign in, review, and approve the fixed V100 test in V101. Actual $200 Stripe refund and $4 fee adjustment not yet executed. Verify both Stripe records and webhook ledger; test retry/replay and browser behavior. Generalized production refund execution remains unimplemented. No real money authorized.

## V101.1 verified sandbox settlement
- [x] Administrator account and authorization RPC verified; added direct admin refund shortcut and overview error recovery. User completed administrator review/approval in browser. Stripe confirms original $350 CAD charge partially refunded $200 CAD and original $5 CAD application fee refunded $4 CAD, leaving $1 commission. Database signed-webhook ledger matches $200; agreement marked reviewed and settled with $4 commission refund. No live money involved.
- [ ] Verify repeat review/replay on the authenticated browser without duplicate refunds; production generalization, complete device/role tests, leaked-password protection, legal/policy and payout readiness remain launch gates. Fixed test fixture only.

## V102 release candidate — private sandbox only
- [x] Confirmed 34/34 public base tables have RLS enabled and both marketplace photo/portfolio buckets are private. Latest security advisor still reports leaked-password protection disabled.
- [x] Read-only four-role database audit passed: customer/provider see only the expected payment and two refund agreement records for the test booking; outsider/admin cannot directly read participant records through the participant API; only designated admin passes authorization RPC; anonymous agreement reads and authenticated ledger/approval edits denied. Admin queue is served via separately authenticated, authorized server function.
- [x] V102 administrator dashboard shows launch gates and a bounded read-only agreed-refund queue (50 pending, 20 settled); signed-in admin authorization checked server-side and frontend account-switch guards retained. Existing verified V100 settlement remains the only automated execution fixture. Other agreements require manual reconciliation; production/general sandbox execution NOT enabled.
- [x] Deployed refund endpoint v2; mock tests passed for queue ordering and supported marker, settled readback, settled replay without writes, rejection of unsupported request IDs, denial to nonadmins before data access. All 26 frontend script sections parsed and six static guards passed. Earlier generalized-execution mock harness could not run; that code was NOT deployed.
- [ ] Browser test V102 queue as admin, confirm settled $200 refund and $4 fee return; attempt read-only repeat verification; no duplicate payment mutation. Generalized execution, payout/onboarding and failure/refund/replay workflows, full account/device usability, compromised-password protection, backup/restore and professional review of policies and obligations are remaining gates. No public pilot, advertising or live payments approved.

## V105–V108 development candidate (2026-12-05)
- V105: new sandbox payment reservations default to direct charges. Server-filtered checkout eligibility uses authenticated customer, accepted completed CAD quote, both-party completion and mapped sandbox provider, not a job title. Verified eligible customer and denied provider/outsider, anon RPC and authenticated reservation write; historical payment records unchanged. Frontend displays all participant sandbox records and eligible bookings. Actual new booking checkout remains to test. Generalized refund replacement not deployed after mock harness syntax error; fixed-fixture execution and read-only queue remain.
- V106: 35/35 public base tables now have RLS enabled; security advisor still flags compromised-password protection disabled. Added SECURITY_AND_RECOVERY.md with backup/restore, MFA and configuration gates. No password settings or paid plan changes, backup or restore performed.
- V107: explicit cancellation request and payment dispute support categories; private notification for reporter on admin status/response change. Rollback-only role test verified recipient visibility, outsider/provider/admin denial and mark read. No case/notification persisted by test. In-app notifications only; not automatic booking cancellation or refund. Browser verification pending.
- V108: POLICY_DRAFTS_V108.md with proposed customer terms, provider agreement, privacy (including optional BigDataCloud location lookup), refund/cancellation/dispute policies, Ontario/CRA review requirements. Proposed ATC Marketplace Inc. name not registered or cleared; not binding terms. Admin links to documents. All 26 inline scripts parsed, seven static release guards passed. Website version V108 committed, actual Pages deployment and phone browser tests not verified. No real payments, paid services, public pilot or advertising approved.

## V109 provider onboarding and payment regression
- Guided provider setup displays saved/published state, service location, optional portfolio count, and actual main-service credential verification; existing forms and controls retained. Saved profile and portfolio sections collapse; publication requires explicit confirmation; auth transitions invalidate stale editor state. All 26 inline scripts parsed and seven static checks passed. Mobile and two-account browser testing still required.
- Read-only payment regression: all three existing sandbox ledger records have correct 2% labour-only commission and total arithmetic; all three have recorded refunds, two direct charges. Four privilege checks passed (server-only reservation, no anonymous eligibility, client refund ledger/settlement writes denied). Fourteen pure refund calculation/history checks passed. No new charges or refunds, no live payments or generalized execution enabled. Outstanding: generalized refund settlement, browser checkout for new eligible booking, failure/replay/payout tests, security configuration and recovery, policy clearance, domain/email and owner approval.


## V110 static usability checks — 2026-12-05
- [x] Hardened malformed URL fragments, nested collapsed-section navigation and hidden-section handling. Seven isolated helper checks passed: plain, encoded, malformed, empty and non-fragment inputs, nested details, and hidden targets.
- [x] Checked all 26 inline script bodies for syntax (16 classic; 10 module bodies after removal of their single external import, compiled in async function context); no duplicate static HTML IDs detected. This is not a full module loader or browser test.
- [x] Added reduced-motion CSS and form/card width constraints. Visual and device verification pending.
- [x] Confirmed updated frontend stored in GitHub at commit 1ad5a4e579e68d231584c9b4b1f69ab684ae049f. No database, Stripe or live-payment settings changed.
- [ ] Browser regression on Android, iOS and desktop; independent account and unauthorized-access checks; real sandbox payout and failure/replay tests; MFA and backup/restore evidence. V110 is not a security sign-off or launch approval.


## V111 payout readiness and checkout recovery — 2026-12-05
- Stripe connector confirmed named sandbox, livemode false. Five Canadian connected accounts, one card-enabled, none payout-enabled; platform payout list empty. Card-enabled test account uses connected-account processing fees and has outstanding proof-of-liveness verification. Other four accounts incomplete. Platform available CAD balance zero, pending CAD -12.25 (test only; not real debt or revenue). Connected-account payout histories not verified.
- Frontend admin readiness distinguishes enabled payout capability from verified payout delivery; refuses a positive readiness label when sandbox identity, provider, boolean payout capability, or no-outstanding-requirements flag is unverified. Rechecks actor after asynchronous health call. Checkout guidance asks users to refresh history before retry, and avoid duplicate bookings when pending or under review. 26 script bodies parsed; seven isolated readiness cases passed. Commit 5b204e9de2e1dd17ec286ac17eb8b276ff474c5f verified in source.
- No Stripe or database writes or settings changes. No new charge or refund, no bank details needed. Browser behavior, actual declined card, interrupted checkout, webhook replay, successful/failed connected-account payouts and generalized mutual refund execution remain unverified. Keep real payments and public launch disabled until explicit approval.
