# UTS SmartShop

A mobile pre-order and QR code pickup app for UTS Koperasi, built for a Sustainable Smart Campus. It's an Android app built in Flutter with a Firebase backend, and it needs only a phone (no IoT hardware).

Team **Sustainable Smart Campus**. The build guide is `MAD_SmartShop_App_Development.md` (v2.0), and the section and feature numbers below refer to it.

## What's in the app

| # | Feature | Where |
|---|---|---|
| M1 | Register / login / logout, role-based redirect (student → `/home`, staff → `/staff`) | `screens/auth`, `core/router.dart` |
| M2 | Catalogue with categories, search, live price and stock | Student Home, `product_list_screen.dart` |
| M3 | Scan a barcode → price and stock | Student Scan → Product Detail |
| M4 | Cart and pre-order with the "No plastic bag" option; pay at counter | Cart |
| M5 | Pickup QR code and order status (Pending → Ready → Collected) | My Orders → order |
| M6 | Orders queue: Accept & pack (stock deducted) → Ready → scan pickup QR → Collected | Staff → Orders |
| M7 | Product management: add / edit / disable, scan the barcode to fill it in | Staff → More → Products |
| M8 | Stock in / out by scan or search, low-stock alerts, all logged in `stock_movements` | Staff → Stock, Alerts |
| M9 | Digital receipts and purchase history | My Orders, receipt screen |
| S1 | "Order ready" notification (plus Save Food deals for students, stock alerts for staff) | `services/notification_watcher.dart` |
| S2 | Green points: +5 for no plastic bag (+10 per Save Food item) | Cart, Green Points, Profile |
| S3 | Sales chart, top products, sustainability metrics (section 10) | Staff → Reports |
| S4 | ⭐ AI Budget Planner: budget + any categories + "personalise" text (e.g. `kurang manis, no peanuts, under RM3` / `tak nak pedas`) → 3 best combos → pre-order in one tap. Checks product names, staff tags and ingredients, reads small typos, and shows what it understood | Student Home → AI Budget Planner |
| S5 | ⭐ AI Expiry-Date Scanner (Google ML Kit, on-device, works offline) and near-expiry alerts | Stock in, Product form, Alerts |
| S6 | Cancel uncollected orders after the pickup window; stock returned | Staff → Orders → Ready |
| S7 | Counter sale: scan items (+ member QR), checkout in a transaction, digital receipt | Staff → Counter sale |
| C1 | Save Food deals on near-expiry items | Staff → Alerts, Student Home carousel |
| C2 | QR labels for items without a barcode (`SK-000123` codes) | Products → ⋮ → QR label |
| C4 | English / Bahasa Melayu, plus light / dark mode | Profile → Preferences |
| Extra | Profile: edit name, ID and phone; change password (with strength line); member QR | Profile |
| Extra | ⭐ **SmartShop AI (voice)**: tap the glowing orb and speak in English or Malay ("nak sarapan bawah RM5, tak pedas", "where is my order?", "any Save Food deals?"), or type. Plans combos within the budget (the AI Budget Planner), shows open orders or Save Food deals. Uses the phone's own speech recogniser (free) | Home → AI bar, or a Home chip |
| Extra | **New student Home** (soft AI-assistant style): greeting by time of day, quick chips, UTS campus banner, "Recommended for you", a tip from the AI, green campus card | Home |
| Extra | ⭐ **Teach the AI**: words students typed in the planner that no product matched, most asked first. Staff add them as product **tags** (or stock what students want) | Staff → More → Teach the AI |
| Extra | Product **ingredients** and **tags**, shown on the product page; search also finds tags | Products → edit |
| Extra | **Shop-style design**: product cards with the photo and a round **+** (quick add), a 2-column product grid, round category pictures, and a product page with a big photo (swipe for other sides), a price pill and an **Add to cart** bar with − / + | Student Home, Products, product page |

### Roles: student, crew and owner

| Role | Who | Can do | Joins by |
|---|---|---|---|
| 🎓 **Student** (`student`) | Customers | Browse, pre-order, AI Budget Planner, green points | Registering as Student |
| 🧑‍🍳 **Crew** (`crew`) | Part-time students working shifts | Everything a student can (**Shop** tab), plus the **Work** tab: orders queue, counter sale, stock in/out with the expiry scanner, alerts (write-off), QR labels. **No** prices, cost prices, profit, Money tab, planning, Teach the AI or team | The owner adds their email in **More → Team** as Crew; they register as Student (or are changed straight away if they already have an account) |
| 👑 **Owner** (`staff`) | Koperasi owner / manager | Everything | The very first "Koperasi staff" account, or added as Owner in **More → Team** |

- **Team** (More → Team, owner only): add by email (Crew or Owner), **Make owner / Make crew / Remove from team** (back to student; their orders and points stay). Nobody can change their own role, so there is always an owner.
- The limits are enforced in `firestore.rules`, not only hidden in the menus: crew can change stock but not prices, can add green points to others but not to themselves, and can't read `product_costs`, `closings`, `calendar` or `wish_words`. In the app, staff can't hand over their own order or scan their own member QR.

### Owner features (money and planning)

These are on the owner's side only.

| # | Feature | Where |
|---|---|---|
| O1 | **Cost price** for each product, with a live "Profit RM 0.60 per item (30%)" line. Stored in `product_costs`, which only staff can read, so students never see the margins | Products → edit |
| O2 | **Cash or DuitNow QR** chosen when the money is taken, shown on the receipt | Counter sale, Orders → Collect |
| O3 | **Close shop**: count the drawer note by note (RM100 … RM1 + coins), compare with float + cash sales, save the day's summary (`closings/{yyyy-MM-dd}`) | Dashboard card, More |
| O4 | **6 pm reminder** "Time to close shop", every day, even when the app is closed | `services/notification_service.dart` |
| O5 | **Money tab**: sales, cost and profit for today / 7 / 30 days, daily profit chart, the products that earn the most and the least, waste vs Save Food, closing history with short-cash days flagged | Money tab (Reports moved to the 📊 button and More) |
| O6 | ⭐ **Campus calendar**: mark weeks as Normal / Exam / Semester break / Event (`calendar/{monday}`) | More → Campus calendar |
| O7 | ⭐ **AI Restock plan**: learns sales per day for each kind of campus week from the closed days, looks up the coming week in the calendar, takes off pre-orders not packed yet, and suggests how many to order. One tap sends the list on WhatsApp | Dashboard card, More |
| O8 | **Campus weeks compared**: profit per day in exam weeks, breaks and event weeks vs a normal week | Money tab |

Not in this version: C3 (CSV import).

**Translations:** English text in the code is the key; the Malay is in `lib/l10n/malay.dart`. Use `context.tr('...')` for new text. `test/translations_test.dart` fails if a text has no Malay entry.

## Architecture: MVVM

The app follows **Model-View-ViewModel** with the `provider` package:

| Layer | Folder | Job |
|---|---|---|
| **Model** | `models/` + `services/` | The data (Product, Order, AppUser...) and everything that talks to Firebase, GPS or ML Kit |
| **ViewModel** | `viewmodels/` | One per screen (e.g. `DashboardViewModel`, `HomeViewModel`): holds the screen's data and actions, follows live Firestore streams, no UI code |
| **View** | `screens/` + `widgets/` | Draws the ViewModel and passes taps to it; never calls a service or Firebase |

- `core/router.dart` creates each screen together with its ViewModel (`_mvvm(...)`), so the ViewModel and its live streams are disposed with the page.
- App-wide ViewModels: `AuthViewModel` (login and role), `CartViewModel`, `SettingsViewModel` (language, light / dark mode).
- `viewmodels/view_model.dart` is the base class: `follow()` keeps data live from Firestore (the View redraws by itself), `run()` shows a spinner while an action runs.
- `test/architecture_test.dart` checks the rules on every test run; `test/view_model_test.dart` tests ViewModels with fake services (no phone, no Firebase).

## Project structure

```
lib/
├── main.dart               Firebase init (+ emulator mode), runApp
├── app.dart                services + app-wide ViewModels, MaterialApp.router, theme
├── firebase_options.dart   from `flutterfire configure`
├── core/                   theme, go_router (+ MVVM wiring, role redirect), business rules, utils
├── models/                 AppUser, Product, Order, StockMovement, budget plan
├── services/               all Firebase / GPS / ML Kit calls, AI Budget Planner, notifications
├── viewmodels/             base ViewModel, Auth / Cart / Settings, and {student,staff,common}/ per screen
├── screens/{auth,student,staff,common}/   Views
└── widgets/                scanner, product cards, 3D picture, receipt, shared UI
test/                       business rules, AI planner, expiry parser, ViewModels, architecture, UI
server/                     the payment server (Cloudflare Worker, Stripe test mode)
../firestore.rules          security rules (section 7.5), shared with the Web Admin
../web_app/                 the Web Admin (Flutter web)
```

## Setup

### 1. Flutter
```bash
flutter pub get
flutter test
```

### 2. Connect Firebase (one-time, done by the team lead)
1. In the [Firebase Console](https://console.firebase.google.com), create a project. Turn on **Authentication → Email/Password** and **Firestore**. The free Spark plan is enough.
2. In this folder (`mobile_app`), run the first two lines; deploy the rules
   from the project folder one level up, where `firebase.json` is:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure            # choose the project, platform: android
   cd .. && firebase deploy --only firestore:rules
   ```
   `flutterfire configure` overwrites `lib/firebase_options.dart` and adds `google-services.json`. The Android package is `com.ssc.smartshop`. Until you run it, the app opens on a "Firebase could not start" screen.

### 3. Create the owner account and the team
Users can't make themselves staff, because the security rules block it.
1. **The first owner:** register in the app and choose **Koperasi staff**. The very first one becomes the owner (`config/setup` is written, so this works only once). If a test owner already exists, that owner adds the real owner in **More → Team** as Owner first.
2. **More owners or part-time crew:** the owner opens **More → Team → Add to team**, types the email and picks **Crew** or **Owner**. Someone who already has an account changes straight away; otherwise they register with that email (crew as **Student**, owners as **Koperasi staff**).
3. Go to **More → Load sample products** to add the demo products (with cost prices, and real photos for 38 of them with the background removed; credits in `assets/sample_photos/CREDITS.md`). Pressing it again later adds photos to sample products that have none, gives expired sample items a fresh date, and adds 3 demo Save Food deals. They use GS1 "200" in-store barcodes, so they never clash with real products, and come with a starting `soldCount` so "Popular now" and the AI Budget Planner have data. To use real products, scan their barcodes from **Products → Add product**. Then **More → Load sample sales history** adds 8 weeks of sample closed days (marked "Sample"), a semester break, an exam week and an event week in the Campus calendar, and an exam week next week, so the Money tab and the restock plan have data for the demo.

### 4. Run on a phone
Turn on USB debugging, plug the phone in, then run `flutter run`. Use a real phone for scanning, because the emulator camera is limited. For the demo, use one phone logged in as **staff** and one as a **student**.

## Developing without a Firebase project (local emulators)

```bash
firebase emulators:start --only auth,firestore --project testdb-3da20   # in the project folder
flutter run --dart-define=USE_FIREBASE_EMULATOR=true                    # in mobile_app
```
This uses the Firebase Local Emulator Suite with the real `firestore.rules`. The emulator UI is at http://localhost:4000, where you can set a user's `role` to `staff`. Debug builds allow plain HTTP to `10.0.2.2`/`localhost` for this (`android/app/src/debug/res/xml/network_security_config.xml`). Release builds don't.

## Design notes
- **Owner data is owner only.** `product_costs`, `closings`, `calendar` and `wish_words` can only be read by the owner (`firestore.rules`). Run `firebase deploy --only firestore:rules` after updating, or these screens show "You do not have permission" and crew can't join.
- **A closed day is the record.** Close shop saves the day's totals and a short line per product. The Money tab uses the saved summary for days already closed and adds up the orders only for today (and days that were not closed). The restock plan and the week comparison read one document per day, which keeps Firestore reads low on the Spark plan.
- **Expected cash** = float + cash sales (orders paid in cash, or collected before the app asked how). DuitNow QR goes to the bank, so it is not in the drawer.
- **Restock plan:** for each of the next `AppRules.restockCoverDays` (7) days the koperasi is open (`AppRules.openWeekdays`, Mon–Fri), it uses the product's sales per day in that kind of campus week (or all weeks if there is no history for that kind). Order = expected sales + low-stock level − (stock − pending pre-orders).
- **Money is stored in sen** (integers), so RM18.50 is stored as `1850`.
- **Product document ID = barcode.** Items without a barcode get `SK-000123` and a printable QR label.
- **Stock only changes through `StockService` / `OrderService`**, and every change writes a `stock_movements` entry. Sales and packed pre-orders also add to `soldCount` (the AI Budget Planner's popularity score); a cancelled packed order takes it back off.
- **Transactions protect the last item.** Counter sale, Accept & pack, stock out and cancel-after-pack all run in Firestore transactions. When offline, they show "No connection, try again". Stock-in uses `FieldValue.increment`, so it's queued offline and synced later.
- **The app total is never trusted.** "Accept & pack" and counter sales re-price items from the current product data.
- **SmartShop wallet and green points.** Students top up a wallet (card, TNG eWallet or DuitNow QR, test mode) and pay pre-orders from it; a cancelled order goes back to the wallet. Green points pay part of an order: 100 points = RM 1.00 off, taken when the order is collected (cancelling simply frees them). The books stay simple: sales are counted at the **normal price**, and Money / Close shop show the points discount ("Green points (reward discount)") and wallet payments ("SmartShop wallets (paid at top-up)") apart, so the expected cash in the drawer is right. The balance and its last 30 moves live in `users/{uid}` (`walletSen`, `walletMoves`). Deploy the rules (`firebase deploy --only firestore:rules`) so crew can take points and refund wallets at the counter.
- **Paying in the app** (card, TNG eWallet, DuitNow QR, or cash at the counter). Out of the box everything runs in the app's own test mode (`services/payment_gateway.dart`). For **real Stripe test payments by card**, run the free payment server in [`server/`](server/README.md) (a Cloudflare Worker that keeps the Stripe secret key) and fill in `lib/core/payment_config.dart`. Cards are then typed into Stripe's own field, the bank check is Stripe's real 3-D Secure test page, and cancelling a paid order refunds it in Stripe. Only test keys are accepted.
- **Pickup window.** A READY order can be collected until the koperasi closes (`AppRules.closingHour`, 6 pm) on the day it was packed. After that, **Cancel uncollected** cancels it, restores the stock and sets `cancelReason: 'not_collected'`, so the student sees "Cancelled: not collected".
- **AI Budget Planner** (`services/budget_planner_service.dart`) runs in the app, with no paid AI service. Breakfast uses Food + Drinks, Lunch uses Food + Drinks + Snacks, and Snack uses Drinks + Snacks.
- **What the planner understands** (`models/budget_plan.dart`): likes (name or tag +10, only the ingredients +4), "no / tak / tanpa / kurang ..." (name, tags or ingredients; "coconut milk" is not dairy), "under RM3" / "bawah RM3" (price per item), "murah" / "cheap" (cheaper items first) and small typos. It is keyword matching, not a language model: new words are taught with tags.
- **The cart is saved on the phone (SQLite).** `services/cart_store.dart` keeps the barcode, quantity and "No plastic bag" choice in `smartshop.db`, so the cart is still there when Android closed the app in the background. After login the prices and stock are read fresh (never more than the stock now); on sign-out the saved cart is deleted, so the next person on the phone does not see it. The staff Counter Sale cart is never saved.
- **Voice assistant** (`models/assistant.dart`, `services/speech_service.dart`, `viewmodels/student/assistant_view_model.dart`): the request is parsed on the phone (task: plan / orders / deals; budget from "bawah RM5", "RM8", "lima ringgit"; meal from "sarapan", "lunch", "snek", "drink"), then the AI Budget Planner answers. Said aloud, "under RM5" is the whole budget. Needs the microphone permission (`RECORD_AUDIO`, only while listening); without a speech recogniser the student types instead.
- **Home slides** show the sample products' cut-out photos (`assets/sample_photos/`, credits in its `CREDITS.md`) on a colour gradient, so all four match the top-pick card beside them. The reusable bag (`assets/images/reusable_bag.png`, background removed) is by TooHotToHandle on Wikimedia Commons, CC BY-SA 3.0, credited in About.
- **AI product photos:** the owner snaps the front (needed) and, if wanted, the right, back and left (Products → edit). Google ML Kit Subject Segmentation removes the background on the phone (`services/product_photo_service.dart`); each side is saved as a small JPEG plus a PNG of its shape (`core/utils/photo_cut.dart`, about 35 KB) in `product_photos/{barcode}`, with a 200 px thumbnail on the product. One photo: the 3D picture; 2+ sides: students drag to turn through the real photos. Needs Android 7.0+ (minSdk 24); the first cut-out downloads the AI model (internet once).
- **Accessibility (TalkBack).** `test/screens_test.dart` checks every screen against Android's guidelines on every run: each button has a label, is at least 48 × 48 px, and text has enough contrast (also checked in dark mode). Product pictures next to their name are hidden from TalkBack so the name is read once; the 3D picture on the product page is read as "Milo Can 400g, 3D picture, drag to turn".
- **Teach the AI** saves only the word and a count in `wish_words/{word}`, never who typed it. Students can only add 1; only staff can read or delete. Deploy the rules (`firebase deploy --only firestore:rules`) or the list stays empty.
- **No composite indexes needed.** "My orders" filters by `userId` and sorts on the phone.
- **Spark plan:** product images are URLs, and notifications come from Firestore listeners + `flutter_local_notifications`. They work while the app is open or in the background. Push notifications when the app is closed need Blaze (Cloud Functions + FCM).

## Test cases (section 12.2)

| ID | How it is covered |
|---|---|
| TC01–TC02 | Role redirect in `core/router.dart` (manual: log in as student / staff) |
| TC03–TC04 | Product Detail shows price/stock, or "Product not found — ask staff" |
| TC05 | Stock screen → Stock in 24 → stock +24 and a `stock_in` movement |
| TC06 | Cart can't exceed the stock shown (unit test), and the transaction re-checks with "Not enough stock…" |
| TC07–TC08 | Orders queue + `OrderService` transactions; students can only cancel pending orders |
| TC09–TC10 | `needsRestock` / `isNearExpiry` unit tests + Alerts screen |
| TC11 | Points unit test (+5 no plastic bag), added on collection |
| TC12 | `firestore.rules`: a student can't change `role` |
| TC13–TC14 | `test/expiry_parser_test.dart` + "Date not found, please pick it manually" |
| TC15–TC17 | `test/budget_planner_test.dart` + "No combo fits this budget. Try a higher amount." + "Pre-order this combo" fills the cart |
| TC18–TC19 | Pickup-window unit tests + Orders → Ready → "Cancel uncollected"; scanning a cancelled order shows "Order not ready for pickup" |

Run the automated tests with `flutter test`.
