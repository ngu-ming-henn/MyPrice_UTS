# UTS SmartShop

A mobile pre-order and QR code pickup app for **UTS Koperasi**, built for a
Sustainable Smart Campus (CSS3344 Mobile Application Development, Group 23).

| Folder | What it is | Built with |
|---|---|---|
| [`mobile_app/`](mobile_app/README.md) | The Android app for the three roles: **students** (shop, pre-order, pay, pickup QR, SmartShop AI), **crew** (counter, orders, stock) and the **koperasi owner** (products, money, planning, team) | Flutter, Firebase |
| [`web_app/`](web_app/README.md) | The **Web Admin**: every account (roles, active users, password resets) and Power BI-style sales analytics. Live at **https://uts-smartshop.web.app** | Flutter web, Firebase |

Both apps use the same Firebase project (Authentication and Cloud Firestore)
and the same code for data: the web app depends on the mobile app's models,
services and ViewModels (`smartshop: path: ../mobile_app`).

## Shared Firebase files (`firebase/`)

| File | What it does |
|---|---|
| `firestore.rules` | Who may read and write what, for both apps (student, crew, owner, admin) |
| `firestore.indexes.json` | Firestore indexes |
| `firebase.json`, `.firebaserc` | Firebase CLI settings: rules, the Web Admin's hosting, the local emulators |
| `public/` | The built Web Admin that is published (made by `flutter build web`, not in Git) |

## Quick start

```sh
# Mobile app (Android)
cd mobile_app
flutter pub get
flutter run

# Web Admin
cd web_app
flutter pub get
flutter run -d edge

# Publish the Web Admin and the rules
cd web_app && flutter build web -o ../firebase/public && cd ..
cd firebase && firebase deploy --only hosting,firestore:rules
```

The APK is on the [Releases](https://github.com/ngu-ming-henn/MyPrice_UTS/releases) page.
