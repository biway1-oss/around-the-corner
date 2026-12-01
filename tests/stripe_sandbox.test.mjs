import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import test from 'node:test';
import { checkoutParameters, isTestKey, verifySignature } from '../supabase/functions/stripe-sandbox/checkout.mjs';

const payment = {
  attempt_id: '0814db93-38fd-4532-b8dc-a1849b823b32',
  stripe_account: 'acct_TestProvider',
  commission_cents: 251,
  labour_cents: 12525,
  materials_cents: 40000,
};

test('sandbox key validation rejects live keys', () => {
  assert.equal(isTestKey('sk_live_example'), false);
  assert.equal(isTestKey('rk_live_example'), false);
  assert.equal(isTestKey(), false);
  assert.equal(isTestKey('sk_test_example'), true);
});
test('Stripe receives separate CAD line items and the explicit labour-only fee', () => {
  const params = checkoutParameters(payment, 'https://example.com/');
  assert.equal(params.get('payment_intent_data[transfer_data][destination]'), 'acct_TestProvider');
  assert.equal(params.get('payment_intent_data[application_fee_amount]'), '251');
  assert.equal(params.get('line_items[0][price_data][unit_amount]'), '12525');
  assert.equal(params.get('line_items[1][price_data][unit_amount]'), '40000');
  assert.equal(params.get('line_items[1][price_data][currency]'), 'cad');
  assert.equal(params.get('client_reference_id'), payment.attempt_id);
});
test('zero-priced quote lines are omitted while the explicit zero fee is retained', () => {
  const params = checkoutParameters({ ...payment, labour_cents: 0, commission_cents: 0 }, 'https://example.com/');
  assert.equal(params.get('payment_intent_data[application_fee_amount]'), '0');
  assert.equal(params.get('line_items[0][price_data][product_data][name]'), 'Materials');
  assert.equal(params.has('line_items[1][quantity]'), false);
});
test('signature verification accepts the exact body and rejects modified or stale events', async () => {
  const now = 1733064000000;
  const timestamp = now / 1000;
  const body = '{"livemode":false}';
  const signingSecret = 'whsec_example';
  const hash = createHmac('sha256', signingSecret).update(`${timestamp}.${body}`).digest('hex');
  const signature = `t=${timestamp},v1=${hash}`;
  assert.equal(await verifySignature(body, signature, signingSecret, now), true);
  assert.equal(await verifySignature('{}', signature, signingSecret, now), false);
  assert.equal(await verifySignature(body, signature, signingSecret, now + 301000), false);
  assert.equal(await verifySignature(body, null, signingSecret, now), false);
});

test('endpoint authorizes accounts, creates sandbox sessions idempotently, and reconciles events', async () => {
  const env = {
    ATC_STRIPE_TEST_KEY: 'sk_test_example',
    ATC_STRIPE_SANDBOX_WEBHOOK_SECRET: 'whsec_example',
    SUPABASE_URL: 'https://db.example',
    SUPABASE_SERVICE_ROLE_KEY: 'service_key',
    SUPABASE_ANON_KEY: 'public_key',
  };
  let handler;
  globalThis.Deno = { env: { get: name => env[name] }, serve: fn => { handler = fn; } };
  await import('../supabase/functions/stripe-sandbox/index.ts');
  const originalFetch = globalThis.fetch;
  const requests = [];
  const quote = '08d5eb91-514e-4457-9299-14020ec47be2';
  const customer = '902c8e5e-4ab4-415f-b4ff-b2994e6b1b76';
  const session = { id: 'cs_test_123', livemode: false, status: 'open', url: 'https://checkout.stripe.com/test' };
  const endpoint = 'https://db.example/functions/v1/stripe-sandbox';
  const checkoutRequest = () => new Request(endpoint, {
    method: 'POST', headers: { authorization: 'Bearer test-access-token' }, body: JSON.stringify({ quote_id: quote }),
  });
  function webhookRequest(livemode) {
    const body = JSON.stringify({ type: 'checkout.session.completed', livemode, data: { object: {
      ...session, client_reference_id: payment.attempt_id, payment_status: 'paid',
      currency: 'cad', amount_total: 52525, payment_intent: 'pi_test123',
    } } });
    const timestamp = Math.floor(Date.now() / 1000);
    const hash = createHmac('sha256', env.ATC_STRIPE_SANDBOX_WEBHOOK_SECRET).update(`${timestamp}.${body}`).digest('hex');
    return new Request(endpoint, { method: 'POST', body, headers: { 'Stripe-Signature': `t=${timestamp},v1=${hash}` } });
  }
  let recorded = false;
  globalThis.fetch = async (url, init) => {
    requests.push({ url, init });
    if (url.endsWith('/auth/v1/user')) return Response.json({ id: customer });
    if (url.endsWith('/rpc/atc_reserve_stripe_sandbox_payment')) {
      assert.deepEqual(JSON.parse(init.body), { p_customer: customer, p_quote: quote });
      return Response.json({ ...payment, created_at: new Date().toISOString() });
    }
    if (url === 'https://api.stripe.com/v1/checkout/sessions') {
      assert.equal(init.headers['Idempotency-Key'], 'atc-sandbox-' + payment.attempt_id);
      assert.equal(init.body.get('payment_intent_data[application_fee_amount]'), '251');
      return Response.json(session);
    }
    if (url.endsWith('&checkout_session=is.null')) return Response.json({});
    if (url.endsWith('&paid_at=is.null')) {
      assert.ok(url.includes('total_cents=eq.52525'));
      assert.ok(url.includes('checkout_session=eq.cs_test_123'));
      assert.equal(JSON.parse(init.body).payment_intent, 'pi_test123');
      if (!recorded) {
        recorded = true;
        return Response.json([{ quote_id: quote }]);
      }
      return Response.json([]);
    }
    if (url.includes('?select=paid_at')) {
      return Response.json([{ paid_at: new Date().toISOString(), payment_intent: 'pi_test123',
        checkout_session: session.id, total_cents: 52525 }]);
    }
    throw new Error('Unexpected endpoint');
  };

  try {
    env.ATC_STRIPE_TEST_KEY = 'sk_live_example';
    assert.equal((await handler(checkoutRequest())).status, 503);
    assert.equal(requests.length, 0);
    env.ATC_STRIPE_TEST_KEY = 'sk_test_example';
    assert.equal((await handler(new Request(endpoint, { method: 'POST' }))).status, 401);
    assert.deepEqual(await (await handler(checkoutRequest())).json(), { status: 'open', url: session.url });
    assert.equal((await handler(webhookRequest(true))).status, 400);
    assert.equal((await handler(webhookRequest(false))).status, 200);
    assert.equal((await handler(webhookRequest(false))).status, 200);
    assert.equal(requests.length, 7);
  } finally {
    globalThis.fetch = originalFetch;
    delete globalThis.Deno;
  }
});
