// A tiny Stripe API client: form-encoded requests with the secret key,
// which only this server knows.

export class StripeError extends Error {
  constructor(message, { status, code, declineCode } = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.declineCode = declineCode;
  }
}

/** { a: 1, metadata: { uid: 'x' }, types: ['card'] } -> a=1&metadata[uid]=x&types[0]=card */
export function formEncode(params, prefix = '', out = new URLSearchParams()) {
  for (const [k, v] of Object.entries(params)) {
    if (v === undefined || v === null) continue;
    const key = prefix ? `${prefix}[${k}]` : k;
    if (typeof v === 'object') {
      formEncode(Array.isArray(v) ? { ...v } : v, key, out);
    } else {
      out.append(key, String(v));
    }
  }
  return out;
}

/** Calls the Stripe API; throws StripeError when Stripe says no. */
export async function stripe(env, method, path, params = {}, { idempotencyKey } = {}) {
  const url = new URL(path, 'https://api.stripe.com');
  const headers = { Authorization: `Bearer ${env.STRIPE_SECRET_KEY}` };
  const init = { method, headers };
  const form = formEncode(params);
  if (method === 'GET') {
    url.search = form.toString();
  } else {
    headers['Content-Type'] = 'application/x-www-form-urlencoded';
    init.body = form.toString();
  }
  if (idempotencyKey) headers['Idempotency-Key'] = idempotencyKey;

  const res = await fetch(url, init);
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const e = data.error ?? {};
    throw new StripeError(e.message ?? 'Stripe could not do this.', {
      status: res.status,
      code: e.code ?? e.type,
      declineCode: e.decline_code,
    });
  }
  return data;
}
