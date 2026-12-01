import { checkoutParameters, isTestKey, verifySignature } from './checkout.mjs';

const returnUrl = 'https://biway1-oss.github.io/around-the-corner/#v18Trust';
const origin = new URL(returnUrl).origin;
const uuid = /^[a-f\d]{8}-(?:[a-f\d]{4}-){3}[a-f\d]{12}$/i;
const cors = {
  'Access-Control-Allow-Origin': origin,
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (body: object, status = 200) => Response.json(body, { status, headers: cors });

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (request.method !== 'POST') return json({ error: 'Method not allowed' }, 405);

  const stripeKey = Deno.env.get('ATC_STRIPE_TEST_KEY');
  const webhookSecret = Deno.env.get('ATC_STRIPE_SANDBOX_WEBHOOK_SECRET');
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const publicKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!isTestKey(stripeKey) || !webhookSecret || !supabaseUrl || !serviceKey || !publicKey) {
    return json({ error: 'Stripe sandbox is disabled' }, 503);
  }
  const db = (path: string, init: RequestInit = {}) => fetch(supabaseUrl + '/rest/v1/' + path, {
    ...init,
    headers: { 'Content-Type': 'application/json', apikey: serviceKey, Authorization: 'Bearer ' + serviceKey, ...init.headers },
  });
  const stripe = (path: string, init: RequestInit = {}) => fetch('https://api.stripe.com/v1/' + path, {
    ...init,
    headers: { Authorization: 'Bearer ' + stripeKey, ...init.headers },
  });
  const table = 'atc_stripe_sandbox_payments';

  try {
    if (request.headers.has('stripe-signature')) {
      const raw = await request.text();
      if (!await verifySignature(raw, request.headers.get('stripe-signature'), webhookSecret)) {
        return json({ error: 'Invalid signature' }, 400);
      }
      const event = JSON.parse(raw);
      if (event.livemode !== false) return json({ error: 'Expected sandbox event' }, 400);
      if (event.type !== 'checkout.session.completed') return json({ received: true });
      const session = event.data.object;
      const attempt = session.client_reference_id;
      if (!uuid.test(attempt ?? '') || !Number.isSafeInteger(session.amount_total) || session.payment_status !== 'paid' || session.currency !== 'cad' ||
          !/^cs_test_[A-Za-z0-9]+$/.test(session.id) || !/^pi_[A-Za-z0-9]+$/.test(session.payment_intent)) {
        return json({ received: true });
      }

      // Keep the original timestamp and update only this recorded amount and session.
      const update = await db(`${table}?attempt_id=eq.${attempt}&total_cents=eq.${session.amount_total}&checkout_session=eq.${session.id}&paid_at=is.null`, {
        method: 'PATCH',
        body: JSON.stringify({ payment_intent: session.payment_intent, paid_at: new Date().toISOString() }),
        headers: { Prefer: 'return=representation' },
      });
      if (!update.ok) return json({ error: 'Payment status could not be saved' }, 500);
      if ((await update.json()).length) return json({ received: true });
      const record = await db(`${table}?select=paid_at,payment_intent,checkout_session,total_cents&attempt_id=eq.${attempt}`);
      if (!record.ok) return json({ error: 'Payment status could not be checked' }, 500);
      const [payment] = await record.json();
      if (!payment) return json({ received: true });
      if (payment.paid_at && payment.payment_intent === session.payment_intent &&
          payment.checkout_session === session.id && payment.total_cents === session.amount_total) {
        return json({ received: true });
      }
      return json({ error: 'Payment is awaiting reconciliation' }, 503);
    }

    const authorization = request.headers.get('authorization');
    if (!authorization?.startsWith('Bearer ')) return json({ error: 'Sign in first' }, 401);
    const auth = await fetch(supabaseUrl + '/auth/v1/user', { headers: { apikey: publicKey, Authorization: authorization } });
    if (!auth.ok) return json({ error: 'Sign in first' }, 401);
    const customer = await auth.json();
    const { quote_id: quote } = await request.json();
    if (typeof quote !== 'string' || !uuid.test(quote)) return json({ error: 'Invalid quote' }, 400);

    const reservation = await db('rpc/atc_reserve_stripe_sandbox_payment', {
      method: 'POST',
      body: JSON.stringify({ p_customer: customer.id, p_quote: quote }),
    });
    if (!reservation.ok) return json({ error: 'An eligible completed booking with a sandbox provider is required' }, 409);
    const payment = await reservation.json();
    if (payment.paid_at) return json({ status: 'paid' });
    if (!payment.checkout_session && Date.now() - Date.parse(payment.created_at) >= 23 * 3600000) {
      return json({ error: 'This sandbox checkout attempt has expired' }, 409);
    }
    const response = payment.checkout_session
      ? await stripe('checkout/sessions/' + encodeURIComponent(payment.checkout_session))
      : await stripe('checkout/sessions', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'Idempotency-Key': `atc-sandbox-${payment.attempt_id}` },
        body: checkoutParameters(payment, returnUrl),
      });
    if (!response.ok) return json({ error: 'Stripe sandbox checkout is temporarily unavailable' }, 502);
    const session = await response.json();
    if (session.livemode !== false || !/^cs_test_[A-Za-z0-9]+$/.test(session.id)) {
      return json({ error: 'Expected sandbox checkout session' }, 502);
    }
    if (!payment.checkout_session) {
      const saved = await db(`${table}?attempt_id=eq.${payment.attempt_id}&checkout_session=is.null`, {
        method: 'PATCH', body: JSON.stringify({ checkout_session: session.id }),
      });
      if (!saved.ok) return json({ error: 'Checkout session could not be saved' }, 500);
    }
    if (session.status === 'complete') return json({ status: 'processing' });
    if (session.status !== 'open' || !session.url) return json({ error: 'Sandbox checkout is closed' }, 409);
    return json({ status: 'open', url: session.url });
  } catch {
    return json({ error: 'Sandbox request could not be processed' }, 500);
  }
});
