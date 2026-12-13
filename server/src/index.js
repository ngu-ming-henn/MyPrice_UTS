// SmartShop payment server: a Cloudflare Worker between the app and Stripe.
//
// The Stripe secret key lives here (a Worker secret), never in the app.
// Every request must carry the student's Firebase sign-in token, so the
// server only acts for a signed-in SmartShop user, and only on that
// user's own cards and orders. Test keys only: no real money can move.
//
//   GET  /health   is the server up, is Stripe set up?
//   POST /setup    start saving a card            -> { clientSecret }
//   POST /pay      { paymentMethod, amountSen }   -> { id, clientSecret }
//   POST /detach   { paymentMethod }              -> { ok }
//   POST /refund   { orderId }                    -> { refunded, id? }

import { AuthError, verifyFirebaseToken } from './firebase-auth.js';
import { StripeError, stripe } from './stripe.js';

/** Stripe's smallest MYR charge is RM 2.00. */
export const MIN_SEN = 200;

/** RM 1,000: far more than any koperasi basket. */
export const MAX_SEN = 100000;

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}

function stripeMode(env) {
  const key = env.STRIPE_SECRET_KEY ?? '';
  if (key.startsWith('sk_test_') || key.startsWith('rk_test_')) return 'test';
  return key ? 'live-refused' : 'missing';
}

export default {
  async fetch(request, env) {
    try {
      return await route(request, env);
    } catch (e) {
      if (e instanceof HttpError) return json({ error: e.message }, e.status);
      if (e instanceof AuthError) return json({ error: e.message }, 401);
      if (e instanceof StripeError) {
        if (e.status === 401) {
          return json({ error: 'The payment server is not set up (Stripe key).' }, 502);
        }
        return json(
          { error: e.message, code: e.code, declineCode: e.declineCode },
          e.status >= 500 ? 502 : e.status === 402 ? 402 : 400,
        );
      }
      console.error(e);
      return json({ error: 'The payment server had a problem. Try again.' }, 500);
    }
  },
};

async function route(request, env) {
  const { pathname } = new URL(request.url);
  if (pathname === '/health' && request.method === 'GET') {
    return json({ ok: true, stripe: stripeMode(env) });
  }
  const actions = { '/setup': setup, '/pay': pay, '/detach': detach, '/refund': refund };
  const action = actions[pathname];
  if (!action) throw new HttpError(404, 'Not found.');
  if (request.method !== 'POST') throw new HttpError(405, 'Use POST.');

  if (stripeMode(env) !== 'test') {
    throw new HttpError(503, 'The payment server only works with Stripe test keys.');
  }
  const token = /^Bearer (.+)$/.exec(request.headers.get('Authorization') ?? '')?.[1];
  const user = await verifyFirebaseToken(token, env.FIREBASE_PROJECT_ID);
  let body = {};
  try {
    body = await request.json();
  } catch {
    // An empty body is fine for /setup.
  }
  return action({ env, user, token, body, request });
}

/**
 * The student's Stripe customer (made on first use). Found by email, and
 * only if it belongs to this Firebase account.
 */
async function customerFor(env, user) {
  if (!user.email) throw new HttpError(403, 'Sign in with your email to pay by card.');
  const found = await stripe(env, 'GET', '/v1/customers', { email: user.email, limit: 100 });
  const mine = found.data.find((c) => c.metadata?.firebase_uid === user.uid);
  if (mine) return mine.id;
  const made = await stripe(
    env,
    'POST',
    '/v1/customers',
    {
      email: user.email,
      name: user.name ?? undefined,
      metadata: { firebase_uid: user.uid, app: 'smartshop' },
    },
    { idempotencyKey: `customer-${user.uid}` },
  );
  return made.id;
}

function paymentMethodOf(body) {
  const pm = body.paymentMethod;
  if (typeof pm !== 'string' || !/^pm_[A-Za-z0-9_]{1,100}$/.test(pm)) {
    throw new HttpError(400, 'Pick a saved card.');
  }
  return pm;
}

/** The card must be saved to this student's customer. */
async function ownCard(env, customer, pm) {
  const card = await stripe(env, 'GET', `/v1/payment_methods/${pm}`);
  if (card.customer !== customer) {
    throw new HttpError(403, 'This card is not saved to your account. Add it again.');
  }
  return card;
}

async function setup({ env, user }) {
  const customer = await customerFor(env, user);
  const intent = await stripe(env, 'POST', '/v1/setup_intents', {
    customer,
    payment_method_types: ['card'],
    usage: 'on_session',
    metadata: { firebase_uid: user.uid, app: 'smartshop' },
  });
  return json({ clientSecret: intent.client_secret });
}

async function pay({ env, user, body, request }) {
  const pm = paymentMethodOf(body);
  const amount = body.amountSen;
  if (!Number.isInteger(amount) || amount > MAX_SEN) {
    throw new HttpError(400, 'This amount cannot be paid by card.');
  }
  if (amount < MIN_SEN) {
    throw new HttpError(400, 'Card payments start at RM 2.00.');
  }
  const customer = await customerFor(env, user);
  await ownCard(env, customer, pm);
  // The same key twice (the app retried) gives the same payment, never two.
  const key = request.headers.get('Idempotency-Key');
  const intent = await stripe(
    env,
    'POST',
    '/v1/payment_intents',
    {
      amount,
      currency: 'myr',
      customer,
      payment_method: pm,
      payment_method_types: ['card'],
      description: 'UTS Koperasi SmartShop pre-order',
      metadata: { firebase_uid: user.uid, app: 'smartshop' },
    },
    { idempotencyKey: key && /^[\w-]{8,64}$/.test(key) ? `pay-${user.uid}-${key}` : undefined },
  );
  return json({ id: intent.id, clientSecret: intent.client_secret });
}

async function detach({ env, user, body }) {
  const pm = paymentMethodOf(body);
  const customer = await customerFor(env, user);
  const card = await stripe(env, 'GET', `/v1/payment_methods/${pm}`);
  if (card.customer === null) return json({ ok: true }); // already removed
  if (card.customer !== customer) throw new HttpError(403, 'This card is not yours.');
  await stripe(env, 'POST', `/v1/payment_methods/${pm}/detach`);
  return json({ ok: true });
}

/**
 * Reads the order from Firestore AS THE CALLER (their own sign-in), so the
 * database rules decide: a student sees only their own orders, staff see
 * all. No admin key is needed on this server.
 */
async function readOrder(env, token, orderId) {
  const url =
    `https://firestore.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}` +
    `/databases/(default)/documents/orders/${orderId}`;
  const res = await fetch(url, { headers: { Authorization: `Bearer ${token}` } });
  if (res.status === 404) throw new HttpError(404, 'Order not found.');
  if (res.status === 401 || res.status === 403) {
    throw new HttpError(403, 'You cannot refund this order.');
  }
  if (!res.ok) throw new Error(`Firestore: HTTP ${res.status}`);
  const f = (await res.json()).fields ?? {};
  return {
    status: f.status?.stringValue ?? null,
    userId: f.userId?.stringValue ?? null,
    paidInApp: f.paidInApp?.booleanValue === true,
    paymentRef: f.paymentRef?.stringValue ?? null,
  };
}

async function refund({ env, user, token, body }) {
  const orderId = body.orderId;
  if (typeof orderId !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(orderId)) {
    throw new HttpError(400, 'Order not found.');
  }
  const order = await readOrder(env, token, orderId);
  if (order.status !== 'cancelled') {
    throw new HttpError(409, 'Only a cancelled order is refunded.');
  }
  // Paid at the counter, or by the app's own test mode: nothing at Stripe.
  if (!order.paidInApp || !order.paymentRef?.startsWith('pi_')) {
    return json({ refunded: false });
  }
  const intent = await stripe(env, 'GET', `/v1/payment_intents/${order.paymentRef}`);
  if (intent.metadata?.firebase_uid !== order.userId) {
    throw new HttpError(409, 'This payment is not for this order.');
  }
  const done = await stripe(
    env,
    'POST',
    '/v1/refunds',
    {
      payment_intent: intent.id,
      metadata: { order_id: orderId, by: user.uid, app: 'smartshop' },
    },
    // One refund per order, however many times it is asked for.
    { idempotencyKey: `refund-${orderId}` },
  );
  return json({ refunded: true, id: done.id, status: done.status });
}
