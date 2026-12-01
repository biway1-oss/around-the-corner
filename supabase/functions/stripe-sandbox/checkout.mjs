export function isTestKey(key) {
  return /^(sk|rk)_test_[A-Za-z0-9]+$/.test(key ?? '');
}

export function checkoutParameters(payment, returnUrl) {
  const params = new URLSearchParams({
    mode: 'payment',
    success_url: returnUrl,
    cancel_url: returnUrl,
    client_reference_id: payment.attempt_id,
    'payment_method_types[0]': 'card',
    'payment_intent_data[application_fee_amount]': String(payment.commission_cents),
    'payment_intent_data[transfer_data][destination]': payment.stripe_account,
  });
  const items = [
    ['Labour', payment.labour_cents],
    ['Materials', payment.materials_cents],
  ].filter(([, cents]) => cents > 0);
  items.forEach(([label, cents], index) => {
    const path = `line_items[${index}]`;
    params.set(`${path}[quantity]`, '1');
    params.set(`${path}[price_data][currency]`, 'cad');
    params.set(`${path}[price_data][unit_amount]`, String(cents));
    params.set(`${path}[price_data][product_data][name]`, label);
  });
  return params;
}

export async function verifySignature(raw, header, secret, now = Date.now()) {
  const fields = (header ?? '').split(',');
  const timestamp = fields.find(field => /^t=\d+$/.test(field))?.slice(2);
  if (!timestamp || Math.abs(now / 1000 - Number(timestamp)) > 300) return false;
  const signatures = fields.filter(field => /^v1=[a-f0-9]{64}$/.test(field));
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey('raw', encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' }, false, ['verify']);
  const payload = encoder.encode(`${timestamp}.${raw}`);
  for (const signature of signatures) {
    const bytes = Uint8Array.from(signature.slice(3).match(/../g), hex => parseInt(hex, 16));
    if (await crypto.subtle.verify('HMAC', key, bytes, payload)) return true;
  }
  return false;
}
