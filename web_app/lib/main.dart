import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'firebase_options.dart';

/// `flutter run -d edge --dart-define=USE_FIREBASE_EMULATOR=true` uses the
/// Firebase Local Emulator Suite (`firebase emulators:start`) instead of the
/// real database, like the phone app.
const useFirebaseEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!AdminFirebaseOptions.isConfigured && !useFirebaseEmulator) {
    runApp(const _NotConfigured());
    return;
  }
  await Firebase.initializeApp(options: AdminFirebaseOptions.web);
  if (useFirebaseEmulator) {
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
  }
  runApp(AdminApp(prefs: await SharedPreferences.getInstance()));
}

/// Shown until the web app's Firebase config is in firebase_options.dart.
class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'SmartShop Admin: paste the web app\'s Firebase config into '
            'web_app/lib/firebase_options.dart.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
