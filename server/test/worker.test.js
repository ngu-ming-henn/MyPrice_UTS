// The payment server against a fake Google, Firestore and Stripe:
// npm test  (node --test)
import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { forgetGoogleKeys } from '../src/firebase-auth.js';
import worker, { MIN_SEN } from '../src/index.js';
import { formEncode } from '../src/stripe.js';

const PROJECT = 'testdb-3da20';
const env = { STRIPE_SECRET_KEY: 'sk_test_123', FIREBASE_PROJECT_ID: PROJECT };

// --- Sign-in tokens, signed like Google's --------------------------------

const rsa = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
const newKeys = () =>
  crypto.subtle.generateKey(
    { ...rsa, modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]) },
    true,
    ['sign', 'verify'],
  );
const google = await newKeys();
const stranger = await newKeys();
const googleJwk = {
  ...(await crypto.subtle.exportKey('jwk', google.publicKey)),
  kid: 'k1',
  alg: 'RS256',
  use: 'sig',
};

const b64url = (bytes) => Buffer.from(bytes).toString('base64url');
const now = () => Math.floor(Date.now() / 1000);

async function signIn(claims = {}, { key = google.privateKey, kid = 'k1' } = {}) {
  const h = b64url(JSON.stringify({ alg: 'RS256', kid, typ: 'JWT' }));
  const p = b64url(
    JSON.stringify({
      iss: `https://securetoken.google.com/${PROJECT}`,
      aud: PROJECT,
      sub: 'stu1',
      email: 'ali@student.uts.edu.my',
      iat: now() - 10,
      exp: now() + 3600,
      ...claims,
    }),
  );
  const sig = await crypto.subtle.sign(rsa, key, new TextEncoder().encode(`${h}.${p}`));
  return `${h}.${p}.${b64url(new Uint8Array(sig))}`;
}

const uidOf = (token) =>
  JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString()).sub;

// --- Fake Google, Firestore and Stripe ----------------------------------

let customers, cards, intents, refunds, orders, stripeCalls, seen;
const staff = new Set(['staff1']);

beforeEach(() => {
  forgetGoogleKeys();
  customers = [];
  cards = {
    pm_ali: { id: 'pm_ali', customer: null },
    pm_other: { id: 'pm_other', customer: 'cus_someone_else' },
  };
  intents = {};
  refunds = [];
  orders = {};
  stripeCalls = [];
  seen = new Map(); // Stripe idempotency keys
});

const stripeError = (status, message, code) =>
  Response.json({ error: { message, code } }, { status });

function fakeStripe(url, init) {
  const form = new URLSearchParams(init.method === 'GET' ? url.search : init.body);
  const key = init.headers['Idempotency-Key'];
  stripeCalls.push({ method: init.method, path: url.pathname, form, key });
  if (init.headers.Authorization !== `Bearer ${env.STRIPE_SECRET_KEY}`) {
    return stripeError(401, 'Invalid API key');
  }
  if (key && seen.has(key)) return Response.json(seen.get(key));
  const remember = (body) => {
    if (key) seen.set(key, body);
    return Response.json(body);
  };
  const p = url.pathname;
  let m;
  if (p === '/v1/customers' && init.method === 'GET') {
    return Response.json({ data: customers.filter((c) => c.email === form.get('email')) });
  }
  if (p === '/v1/customers') {
    const c = {
      id: `cus_${customers.length + 1}`,
      email: form.get('email'),
      metadata: { firebase_uid: form.get('metadata[firebase_uid]') },
    };
    customers.push(c);
    return remember(c);
  }
  if (p === '/v1/setup_intents') {
    // Like confirming it in the app: the card is saved to the customer.
    cards.pm_ali.customer = form.get('customer');
    return Response.json({ id: 'seti_1', client_secret: 'seti_1_secret' });
  }
  if ((m = /^\/v1\/payment_methods\/(\w+)(\/detach)?$/.exec(p))) {
    const card = cards[m[1]];
    if (!card) return stripeError(404, 'No such PaymentMethod', 'resource_missing');
    if (m[2]) card.customer = null;
    return Response.json(card);
  }
  if (p === '/v1/payment_intents') {
    const id = `pi_${Object.keys(intents).length + 1}`;
    intents[id] = {
      id,
      client_secret: `${id}_secret`,
      amount: Number(form.get('amount')),
      currency: form.get('currency'),
      customer: form.get('customer'),
      payment_method: form.get('payment_method'),
      metadata: { firebase_uid: form.get('metadata[firebase_uid]') },
    };
    return remember(intents[id]);
  }
  if ((m = /^\/v1\/payment_intents\/(\w+)$/.exec(p))) return Response.json(intents[m[1]]);
  if (p === '/v1/refunds') {
    const r = { id: `re_${refunds.length + 1}`, status: 'succeeded', payment_intent: form.get('payment_intent') };
    refunds.push(r);
    return remember(r);
  }
  return stripeError(404, `Unknown ${p}`);
}

/** Firestore as the caller: the owner or staff may read an order. */
function fakeFirestore(url, init) {
  const id = url.pathname.split('/').pop();
  const uid = uidOf(init.headers.Authorization.slice('Bearer '.length));
  const order = orders[id];
  if (!order) return new Response('{}', { status: staff.has(uid) ? 404 : 403 });
  if (order.userId !== uid && !staff.has(uid)) return new Response('{}', { status: 403 });
  const fields = {
    status: { stringValue: order.status },
    userId: { stringValue: order.userId },
    paidInApp: { booleanValue: order.paidInApp },
  };
  if (order.paymentRef) fields.paymentRef = { stringValue: order.paymentRef };
  return Response.json({ name: id, fields });
}

globalThis.fetch = async (input, init = {}) => {
  const url = new URL(input);
  if (url.hostname === 'www.googleapis.com') {
    return Response.json(
      { keys: [googleJwk] },
      { headers: { 'cache-control': 'public, max-age=20000' } },
    );
  }
  if (url.hostname === 'firestore.googleapis.com') return fakeFirestore(url, init);
  if (url.hostname === 'api.stripe.com') return fakeStripe(url, init);
  throw new Error(`Unexpected fetch ${url}`);
};

async function call(path, { token, body, method = 'POST', headers = {}, env: e = env } = {}) {
  const res = await worker.fetch(
    new Request(`https://pay.example${path}`, {
      method,
      headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...headers },
      body: body === undefined ? undefined : JSON.stringify(body),
    }),
    e,
  );
  return { status: res.status, body: await res.json() };
}

// --- Tests -----------------------------------------------------------------

test('health shows whether Stripe is set up, and live keys are refused', async () => {
  assert.deepEqual((await call('/health', { method: 'GET' })).body, { ok: true, stripe: 'test' });
  const live = { ...env, STRIPE_SECRET_KEY: 'sk_live_123' };
  assert.equal((await call('/health', { method: 'GET', env: live })).body.stripe, 'live-refused');
  const r = await call('/setup', { token: await signIn(), env: live });
  assert.equal(r.status, 503);
  assert.equal(stripeCalls.length, 0);
});

test('nothing happens without a valid sign-in for this project', async () => {
  const bad = [
    undefined,
    'not-a-token',
    await signIn({ aud: 'another-project', iss: 'https://securetoken.google.com/another-project' }),
    await signIn({ exp: now() - 1 }),
    await signIn({ iat: now() + 3600 }),
    await signIn({ sub: '' }),
    await signIn({}, { key: stranger.privateKey }),
    await signIn({}, { kid: 'unknown' }),
  ];
  for (const token of bad) {
    const r = await call('/setup', { token, body: {} });
    assert.equal(r.status, 401, `token ${token}`);
  }
  assert.equal(stripeCalls.length, 0);
});

test('saving a card makes one Stripe customer per student and reuses it', async () => {
  const token = await signIn();
  const first = await call('/setup', { token });
  assert.equal(first.status, 200);
  assert.equal(first.body.clientSecret, 'seti_1_secret');
  await call('/setup', { token, body: {} });
  assert.equal(customers.length, 1);
  assert.equal(customers[0].metadata.firebase_uid, 'stu1');
  assert.equal(customers[0].email, 'ali@student.uts.edu.my');

  // Same email, another Firebase account: not the same customer.
  await call('/setup', { token: await signIn({ sub: 'stu2' }) });
  assert.equal(customers.length, 2);
});

test('paying: own saved card only, in ringgit, from RM 2.00', async () => {
  const token = await signIn();
  await call('/setup', { token });

  const small = await call('/pay', { token, body: { paymentMethod: 'pm_ali', amountSen: MIN_SEN - 1 } });
  assert.equal(small.status, 400);
  assert.equal(small.body.error, 'Card payments start at RM 2.00.');
  for (const amountSen of [950.5, '950', -1, 100000000]) {
    const r = await call('/pay', { token, body: { paymentMethod: 'pm_ali', amountSen } });
    assert.equal(r.status, 400, `amount ${amountSen}`);
  }
  assert.equal((await call('/pay', { token, body: { paymentMethod: 'tok_test_1', amountSen: 950 } })).status, 400);
  assert.equal((await call('/pay', { token, body: { paymentMethod: 'pm_other', amountSen: 950 } })).status, 403);
  assert.equal(Object.keys(intents).length, 0);

  const headers = { 'Idempotency-Key': 'try-abc12345' };
  const paid = await call('/pay', { token, headers, body: { paymentMethod: 'pm_ali', amountSen: 950 } });
  assert.equal(paid.status, 200);
  assert.deepEqual(paid.body, { id: 'pi_1', clientSecret: 'pi_1_secret' });
  assert.deepEqual(
    { ...intents.pi_1, metadata: intents.pi_1.metadata.firebase_uid },
    {
      id: 'pi_1',
      client_secret: 'pi_1_secret',
      amount: 950,
      currency: 'myr',
      customer: 'cus_1',
      payment_method: 'pm_ali',
      metadata: 'stu1',
    },
  );
  // The app retried with the same key: still one payment.
  await call('/pay', { token, headers, body: { paymentMethod: 'pm_ali', amountSen: 950 } });
  assert.equal(Object.keys(intents).length, 1);
  assert.equal(stripeCalls.find((c) => c.path === '/v1/payment_intents').key, 'pay-stu1-try-abc12345');
});

test('removing a card: only your own', async () => {
  const token = await signIn();
  await call('/setup', { token });
  assert.equal((await call('/detach', { token, body: { paymentMethod: 'pm_other' } })).status, 403);
  assert.equal(cards.pm_other.customer, 'cus_someone_else');
  assert.deepEqual((await call('/detach', { token, body: { paymentMethod: 'pm_ali' } })).body, { ok: true });
  assert.equal(cards.pm_ali.customer, null);
  // Removed twice (two phones): fine.
  assert.equal((await call('/detach', { token, body: { paymentMethod: 'pm_ali' } })).status, 200);
});

test('refunds: a cancelled card order, once, by its student or staff', async () => {
  const ali = await signIn();
  await call('/setup', { token: ali });
  await call('/pay', { token: ali, body: { paymentMethod: 'pm_ali', amountSen: 950 } });
  orders.o1 = { userId: 'stu1', status: 'pending', paidInApp: true, paymentRef: 'pi_1' };
  orders.o2 = { userId: 'stu1', status: 'cancelled', paidInApp: false };
  orders.o3 = { userId: 'stu1', status: 'cancelled', paidInApp: true, paymentRef: 'pay_test_x' };

  const notYet = await call('/refund', { token: ali, body: { orderId: 'o1' } });
  assert.equal(notYet.status, 409);

  orders.o1.status = 'cancelled';
  const other = await call('/refund', { token: await signIn({ sub: 'stu2' }), body: { orderId: 'o1' } });
  assert.equal(other.status, 403);
  assert.equal(refunds.length, 0);

  const done = await call('/refund', { token: ali, body: { orderId: 'o1' } });
  assert.deepEqual(done.body, { refunded: true, id: 're_1', status: 'succeeded' });
  const again = await call('/refund', { token: await signIn({ sub: 'staff1' }), body: { orderId: 'o1' } });
  assert.equal(again.body.id, 're_1');
  assert.equal(refunds.length, 1);
  assert.equal(refunds[0].payment_intent, 'pi_1');

  // Paid at the counter, or in the app's own test mode: nothing at Stripe.
  for (const orderId of ['o2', 'o3']) {
    assert.deepEqual((await call('/refund', { token: ali, body: { orderId } })).body, { refunded: false });
  }
  assert.equal((await call('/refund', { token: ali, body: { orderId: '../users/x' } })).status, 400);
});

test('a refund only for the payment of that order', async () => {
  const ali = await signIn();
  await call('/setup', { token: ali });
  await call('/pay', { token: ali, body: { paymentMethod: 'pm_ali', amountSen: 950 } });
  // Someone else's order pointing at Ali's payment.
  orders.o9 = { userId: 'stu2', status: 'cancelled', paidInApp: true, paymentRef: 'pi_1' };
  const r = await call('/refund', { token: await signIn({ sub: 'stu2' }), body: { orderId: 'o9' } });
  assert.equal(r.status, 409);
  assert.equal(refunds.length, 0);
});

test('a wrong Stripe key is reported, not leaked', async () => {
  const r = await call('/setup', { token: await signIn(), env: { ...env, STRIPE_SECRET_KEY: 'sk_test_wrong' } });
  assert.equal(r.status, 502);
  assert.equal(r.body.error, 'The payment server is not set up (Stripe key).');
});

test('Stripe form encoding', () => {
  assert.equal(
    decodeURIComponent(
      formEncode({ a: 1, metadata: { uid: 'x' }, types: ['card'], skip: undefined }).toString(),
    ),
    'a=1&metadata[uid]=x&types[0]=card',
  );
});
