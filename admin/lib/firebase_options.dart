import 'package:firebase_core/firebase_core.dart';

/// The Web Admin's Firebase settings: the "SmartShop Admin" web app of the
/// same Firebase project as the phone app (Project settings → Your apps →
/// Web → SDK setup and configuration → Config). These values are not
/// secret; the Firestore rules protect the data.
class AdminFirebaseOptions {
  AdminFirebaseOptions._();

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyA3Snw6JcISMHTD-SyvdVQ4K263g5SxYEk',
    appId: '1:114059968790:web:df9de903a9aac6015bd037',
    messagingSenderId: '114059968790',
    projectId: 'testdb-3da20',
    authDomain: 'testdb-3da20.firebaseapp.com',
    databaseURL: 'https://testdb-3da20-default-rtdb.firebaseio.com',
    storageBucket: 'testdb-3da20.firebasestorage.app',
    measurementId: 'G-T98G477NKD',
  );

  /// False until the web app's config is pasted above.
  static bool get isConfigured => !web.apiKey.startsWith('PASTE_');
}
