# SmartShop payment server (Stripe test mode)

A tiny server between the app and Stripe, running free on Cloudflare
Workers. It exists for one reason: **Stripe's secret key must never be
inside the app** (anyone can unpack an APK). The key lives here, as an
encrypted Cloudflare secret.

```
 App (Stripe's card field, 3-D Secure page)
   │  Firebase sign-in token
   ▼
 This Worker  ──  secret key  ──►  Stripe (test mode)
   │  reads the order AS THE CALLER (Firestore rules decide)
   ▼
 Firestore
```

| Call | What it does |
|---|---|
| `GET /health` | `{"ok":true,"stripe":"test"}` when the key is set |
| `POST /setup` | Starts saving a card to the student's Stripe customer |
| `POST /pay` `{paymentMethod, amountSen}` | Starts a payment in ringgit (RM 2.00 to RM 1,000) with a card saved to *this* student |
| `POST /detach` `{paymentMethod}` | Removes the student's own card |
| `POST /refund` `{orderId}` | Refunds a **cancelled** order paid by card. The order is read with the caller's own sign-in, so a student can refund only their own order, and staff any order |

Safety built in:
- Every call needs a valid Firebase sign-in for project `testdb-3da20`.
- Only **test** keys work: the server refuses `sk_live_…` and the app
  refuses `pk_live_…`. No real money can move.
- One refund per order, even if it is asked for twice.

## Set it up (about 10 minutes, all free, no credit card)

### 1. Stripe: get the two test keys
1. Sign up at <https://dashboard.stripe.com/register>. You do **not** need
   to activate the account (no bank or IC details) for test mode.
2. Make sure the dashboard is in **Test mode** (or a Sandbox).
3. **Developers → API keys**. You will see:
   - **Publishable key** `pk_test_…`: this one goes in the app.
   - **Secret key** `sk_test_…`: this one goes ONLY into Cloudflare in
     step 2. Don't paste it in chat, into the code or into GitHub.

### 2. Cloudflare: put the server online
1. Sign up at <https://dash.cloudflare.com/sign-up>.
2. In a terminal, in this `server` folder:

   ```sh
   npm install
   npx wrangler login                      # opens the browser: Allow
   npx wrangler deploy                     # prints https://smartshop-pay.<you>.workers.dev
   npx wrangler secret put STRIPE_SECRET_KEY
   #   paste the sk_test_… key when it asks, then Enter
   ```

   The first deploy may ask you to choose a `workers.dev` name. Any name
   is fine.
3. Open `https://smartshop-pay.<you>.workers.dev/health` in a browser. It
   should say `{"ok":true,"stripe":"test"}`.

### 3. The app
In `lib/core/payment_config.dart` fill in:

```dart
static const stripePublishableKey = 'pk_test_…';
static const paymentServerUrl = 'https://smartshop-pay.<you>.workers.dev';
```

Then **stop the app and Run it again** (Stripe is native code, so hot
reload is not enough). While these two are empty, the app uses its own
test mode, as before.

## Try it

Profile → **Payment methods** → **Add a card**. The number goes into
Stripe's own field (the app shows these cards with a Copy button):

| Card | What happens |
|---|---|
| `4242 4242 4242 4242` | Paid at once |
| `4000 0027 6000 3184` | Stripe's real 3-D Secure test page, when saving and when paying: tap **Complete** (or **Fail**) |
| `4000 0000 0000 0341` | Saves fine, then **declined** when paying |

Any future expiry date and any CVC. Then pre-order something (at least
RM 2.00), pay with the card, and look in the Stripe dashboard under
**Payments**. Cancel the order (student: while pending; staff: reject)
and the refund shows up there too.

TNG eWallet and DuitNow QR stay in the app's own test mode. Each would
need its own provider account.

## For the report: what a live shop would add
- **Check the amount on the server.** The app sends the basket total.
  With real money, the server would work out the total from the products
  in Firestore, using a Firebase admin service account.
- **Stripe webhooks**, to mark an order paid even if the phone goes
  offline right after paying.
- Live keys, after Stripe has checked the koperasi's business details.

## Tests

```sh
npm test      # node --test: fake Google, Firestore and Stripe
```
