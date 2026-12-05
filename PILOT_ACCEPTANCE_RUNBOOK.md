# V99–V102 launch gates and test runbook
2026-12-05 • Engineering preparation only. V102 frontend is the committed candidate. See LAUNCH_READINESS.md for later evidence superseding historical status. No live payment or launch approval.

## V99 — Security and privacy
- Passed: 33/33 public base tables have row-level security enabled, according to current database catalog. Current security advisor shows one outstanding warning: leaked-password protection disabled.
- Reviewed payment SELECT policy: participants only; support case INSERT: reporter must be a conversation participant; support case SELECT: reporter or admin; UPDATE: admin only, with restricted status. Prior verification found users cannot update refund amount.
- Remaining: repeat actual authenticated customer/provider/outsider read and write denial tests; verify private storage and signed URL expiry; verify administrator privilege revocation, account recovery and session isolation. Latest connector returned internal errors during subsequent queries; no new claim of successful access tests.
- Enable compromised-password protection if plan supports it; otherwise evaluate a secure alternative and enforce strong passwords and admin MFA. Do not claim this has been enabled.
- Test backups and restore in a separate non-production project. Never expose service-role keys, Stripe secrets, raw private photos or account details in this repository.
- Confirm code and deployed functions have a reproducible versioned backup and rollback plan.

## V100 — Acceptance and usability test matrix
Status: code-level checks only; live browser tests still required. Use synthetic data and test cards exclusively.
| Scenario | Expected result | Evidence/status |
|---|---|---|
| Register and confirm, password reset, sign out/in | Correct portal, no cross-account data | Pending two-account browser test |
| Post private job with 2+ photos | Provider can view authorized job/photos; outsider denied | Pending |
| Multiple quotes | Exactly one accepted, booked job removed from open list | Pending browser test |
| Schedule, reschedule, mutual completion | No single-party completion; correct statuses | Prior backend test; browser pending |
| Direct checkout | $350 CAD; $5 application fee; no platform processing fee | Passed V95 end-to-end sandbox |
| Full direct-charge refund | $350 refunded; $5 fee returned; webhook updates ledger; repeated action cannot issue duplicate | V96 deployed, pending test |
| Declined test payment, abandon checkout, event replay | No false paid record; duplicate-safe | Pending |
| Provider payout | Correct connected-account eligibility and settlement | Restricted onboarding; no bank payout attempted |
| Provider profile, portfolio, trades, verification | Published listing only; correct public/private permissions | Pending |
| Private help request, admin review, cancellation/dispute | Only authorized report access; response visible to reporter | Guidance deployed; pending |
| Android, iOS, desktop | Responsive layout, keyboard navigation, readable labels and focus | Android checkout passed previously; broader browser and accessibility testing pending |
Static V98 audit: 26 inline scripts parsed successfully; viewport, sandbox guards, explicit refund confirmation, session guard, readiness rendering and status announcements checked. Not a substitute for device tests.

## V101 — Draft policy decisions for professional review (not operative terms)
Do not publish these as binding terms, accept real payments, or promise remedies until the legal entity, actual practices and applicable law are confirmed.
- Marketplace role: independent providers supply agreed services and are intended to be the merchant of record under direct charges. Platform facilitates discovery, quotes, communication and payment; confirm responsibilities and required consumer disclosures rather than disclaiming mandatory rights.
- Quotes: show legal business name, service scope, labour, materials, other charges, applicable taxes, total and cancellation terms before acceptance. Deliver a durable copy of the accepted agreement. Obtain express agreement to changes.
- Pricing: proposed 2% platform commission on labour only; no commission on materials or disposal. Providers pay applicable payment processing fees. Confirm tax base, whether fees are tax-inclusive, and refund allocation including partial labour versus material refunds; no surcharge or invented fee.
- Provider duties: licensing where required, permits, insurance and safety checks, truthful credentials, no fake reviews, lawful disposal. Electrical jobs require appropriate ESA licensing. Verification badges should identify the actual check and date, not guarantee quality.
- Safety: initial pilot adult customers/providers only; defer youth work until guardian/age, safety and labour obligations have been reviewed. No hazardous or illegal work.
- Cancellation/refunds: request through booking support; define stage-dependent cancellation and expenses, statutory rights take precedence. Record reason, agreed amount, responsible party and receipts; provide timely status. Stripe direct-charge refunds/disputes are handled on provider account with platform support. No arbitrary automatic forfeitures.
- Privacy notice: state actual operator/contact, purposes and data collected (account details, location/service area, job photos, messages, quote and payment references, provider credentials, support and security events), actual sharing with participants and processors (Supabase/Stripe and other verified processors), retention schedule, access/correction/deletion process, safeguards and incident response. Do not claim all data stays in Canada without verification. Never store full card details. Confirm cookie/analytics and communications practices; obtain necessary consent and avoid marketing opt-ins by default.
- Complaint escalation: confidential reporting and admin case tracking; no emergency response promise. Define hours, escalation for safety/financial issues, and complaint record retention. Provide appropriate regulator and processor pathways; preserve legal rights.
- Confirm business registration, GST/HST, platform operator reporting, insurance, consumer protection and privacy obligations with Canadian counsel/accountant.
Official references for review:
  - Ontario agreements: https://www.ontario.ca/document/business-guide-consumer-protection/types-agreements
  - Ontario cancellation: https://www.ontario.ca/page/your-rights-when-signing-or-cancelling-contract
  - OPC privacy breach guidance: https://www.priv.gc.ca/en/privacy-topics/privacy-for-businesses/privacy-breaches-at-your-business/
  - CRA platform reporting: https://www.canada.ca/en/revenue-agency/news/newsroom/tax-tips/tax-tips-2024/operating-digital-platform.html
  - ESA licensing: https://esasafe.com/compliance/hiring-a-licensed-electrical-contractor/
  - Stripe direct charges: https://docs.stripe.com/connect/direct-charges

## V102 — Go/no-go operational runbook
Current V102 decision: NO-GO for real money or public pilot. Verified sandbox full refund and $200 partial refund with $4 fee adjustment are complete; queue and administrator authorization tested in code and database; generalized execution, payout and browser tests remain. Continue private sandbox testing. Owner must explicitly approve any activation.
1. Require completed acceptance matrix, independent RLS/access checks, reviewed policies, tax and licensing/insurance decisions.
2. Complete sandbox onboarding, successful/failed/refunded payments, duplicate events, refunds/disputes and payout verification; confirm direct charges and application fee with real-mode eligibility before enabling live mode. Keep separate keys, webhook secrets, tables or environment and clear mode labels.
3. Verify admin access, support queues, expiry/reminder jobs, monitoring and incident handling. Record escalation owner; establish response targets; test restore and rollback.
4. Confirm account deletion/export and retention procedure. Publish approved legal terms with operator/contact and capture versions/acceptance.
5. Obtain explicit owner approval for private pilot, choose a small initial area and manually vetted providers; no advertising spend without approval.
6. During pilot, review booking completion, complaints, refund rates, payment reconciliation, provider retention and cost per booking. Stop onboarding or checkout on discrepancy, severe security issue or inability to support complaints; investigate before reopening.
No migration to a cheaper payment processor until a viable marketplace payout and fee model is verified. Keep payment integration modular and compare bank debit/interchange-plus options after launch testing.
