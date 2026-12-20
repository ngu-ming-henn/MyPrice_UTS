import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartshop/l10n/strings.dart';
import 'package:smartshop/services/auth_service.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/viewmodels/auth_view_model.dart';

import 'screens/analytics_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'screens/users_screen.dart';
import 'theme.dart';
import 'viewmodels/admin_analytics_view_model.dart';
import 'viewmodels/admin_dashboard_view_model.dart';
import 'viewmodels/admin_settings_view_model.dart';
import 'viewmodels/admin_users_view_model.dart';

/// The Web Admin: the app's services and login, and a page per route, each
/// with its own ViewModel (MVVM, as in the phone app).
class AdminApp extends StatefulWidget {
  const AdminApp({
    super.key,
    required this.prefs,
    this.auth,
    this.orders,
    this.products,
  });

  /// Where the light / dark choice and the folded menu are kept.
  final SharedPreferences prefs;

  /// Tests pass fakes; the real ones talk to Firebase.
  final AuthService? auth;
  final OrderService? orders;
  final ProductService? products;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  late final AuthService _authService = widget.auth ?? AuthService();
  late final OrderService _orders = widget.orders ?? OrderService();
  late final ProductService _products = widget.products ?? ProductService();
  late final AuthViewModel _auth = AuthViewModel(_authService);
  late final AdminSettingsViewModel _settings = AdminSettingsViewModel(
    widget.prefs,
  );
  late final GoRouter _router = _buildRouter();

  String get _uid => _auth.user?.uid ?? '';

  /// Creates [view]'s ViewModel with the page and disposes it with the page.
  static Widget _page<T extends ChangeNotifier>(
    T Function() create,
    Widget view,
  ) => ChangeNotifierProvider<T>(create: (_) => create(), child: view);

  GoRouter _buildRouter() => GoRouter(
    refreshListenable: _auth,
    redirect: (context, state) {
      final status = _auth.status;
      final atLogin = state.matchedLocation == '/login';
      // Still finding out who is signed in: the shell shows a spinner.
      if (status == AuthStatus.unknown || status == AuthStatus.loadingProfile) {
        return null;
      }
      if (status != AuthStatus.signedIn) return atLogin ? null : '/login';
      return atLogin ? '/' : null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      ShellRoute(
        builder: (_, state, child) =>
            AdminShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => _page(
              () => AdminDashboardViewModel(_authService, _orders),
              const DashboardScreen(),
            ),
          ),
          GoRoute(
            path: '/users',
            builder: (_, _) => _page(
              () => AdminUsersViewModel(_authService, _uid),
              const UsersScreen(),
            ),
          ),
          GoRoute(
            path: '/analytics',
            builder: (_, _) => _page(
              () => AdminAnalyticsViewModel(_orders, _products),
              const AnalyticsScreen(),
            ),
          ),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    _auth.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider.value(value: _settings),
      ],
      child: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) => MaterialApp.router(
          title: 'SmartShop Admin',
          debugShowCheckedModeBanner: false,
          theme: buildAdminTheme(),
          darkTheme: buildAdminTheme(brightness: Brightness.dark),
          // Light and dark fade into each other when the admin switches.
          themeMode: _settings.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 300),
          // English; the shared widgets look their words up by the locale.
          locale: const Locale(AppStrings.english),
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _router,
        ),
      ),
    );
  }
}
