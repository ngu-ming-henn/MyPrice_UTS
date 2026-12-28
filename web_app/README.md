# UTS SmartShop · Web Admin

The web admin panel of UTS SmartShop, built with **Flutter web**. It uses the
same Firebase project, models, services and ViewModels as the phone app (the
`smartshop` package in `../mobile_app`), so both always show the same data.

| Page | What the admin can do |
|---|---|
| **Dashboard** | Total users, active users (opened the app in the last 7 days), new accounts this week, today's sales, new accounts per day, users by role, when people last opened the app, newest accounts |
| **Users** | Every account with search and filters (role, active only); change a role (student, crew or owner); send a password-reset email |
| **Analytics** (Power BI style) | Slicers (7/30/90 days, order type, category), KPI cards with the change against the previous period, sales and profit trend, payment mix, busiest hours, sales by category, top products, pre-order vs counter and sustainability figures, and **Export CSV** for Excel or Power BI Desktop |

Products, orders and stock are managed by the shop owner in the phone app.

## Laptop, tablet and phone

- Made for a laptop or tablet: cards side by side are the same height, the
  KPI cards share their rows evenly, and on a very wide screen the page
  stops at 1600 px.
- The side menu folds to icons and opens again (the button left of the page
  name). It starts open on a laptop, folded on a tablet, and is a drawer on
  a phone.
- Light or dark mode: the sun / moon button at the top (also on the login
  page). It follows the computer's setting until the admin picks one.
- The browser remembers both choices.

## Who can log in

Only accounts whose role is **`admin`**. The admin is a system administrator:
they see every account and the sales analytics and can change roles, but they
cannot change products, orders or money (see `firestore.rules`). Nobody can
make themselves an admin in the app; it is given in the Firebase console:

1. Create an account in the SmartShop app (e.g. `admin@uts.edu.my`).
2. Firebase console → **Firestore Database** → `users` → that account's
   document → change **role** to `admin`.

## Run and publish

```sh
cd web_app
flutter pub get
flutter run -d edge          # or chrome
flutter test

# publish: build into ../firebase/public, deploy from the firebase folder
flutter build web -o ../firebase/public
cd ../firebase
firebase login
firebase deploy --only hosting,firestore:rules
```

It is published at **https://uts-smartshop.web.app** (Firebase Hosting site
`uts-smartshop`). The web app's Firebase settings are in
`lib/firebase_options.dart` (Firebase console → Project settings → Your apps
→ SmartShop Admin → Config).

## Structure (MVVM, as in the app)

```
lib/
  main.dart, app.dart        Firebase start-up, router (login → pages)
  theme.dart                 The app's theme, sized for a laptop or tablet
  screens/                   Views: login, shell (side menu), dashboard, users, analytics
  viewmodels/                AdminDashboard / AdminUsers / AdminAnalytics / AdminSettings ViewModels
  widgets/                   Page layout, KPI cards, tags, charts (fl_chart)
test/admin_test.dart         ViewModel tests; every page on a laptop, tablet and phone, light
                             and dark, with accessibility checks; side menu and theme
```
