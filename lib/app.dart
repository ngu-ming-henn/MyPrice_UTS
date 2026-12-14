import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/payment_config.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'l10n/strings.dart';
import 'screens/auth/welcome_screen.dart';
import 'viewmodels/auth_view_model.dart';
import 'viewmodels/cart_view_model.dart';
import 'services/notification_watcher.dart';
import 'viewmodels/settings_view_model.dart';
import 'viewmodels/wallet_view_model.dart';
import 'services/auth_service.dart';
import 'services/budget_planner_service.dart';
import 'services/cart_store.dart';
import 'services/money_service.dart';
import 'services/card_store.dart';
import 'services/chat_ai_service.dart';
import 'services/order_service.dart';
import 'services/payment_gateway.dart';
import 'services/product_service.dart';
import 'services/speech_service.dart';
import 'services/stock_service.dart';
import 'services/stripe_gateway.dart';
import 'services/wallet_service.dart';

class SmartShopApp extends StatefulWidget {
  const SmartShopApp({super.key, required this.prefs});
  final SharedPreferences prefs;

  @override
  State<SmartShopApp> createState() => _SmartShopAppState();
}

class _SmartShopAppState extends State<SmartShopApp> {
  final _authService = AuthService();
  final _productService = ProductService();
  final _stockService = StockService();
  final _orderService = OrderService();
  final _moneyService = MoneyService();
  final _budgetPlanner = BudgetPlannerService();
  final _speech = SpeechService();
  final _chatAi = ChatAiService();
  // Saved on the phone (SQLite), so Android closing the app keeps it.
  late final _cart = CartViewModel(
    store: CartStore(),
    products: _productService,
  );
  late final AuthViewModel _auth = AuthViewModel(_authService);
  late final SettingsViewModel _settings = SettingsViewModel(widget.prefs);
  late final CardStore _cards = CardStore(widget.prefs);

  /// Paying in the app: cards through Stripe's test mode once the payment
  /// server is set up (core/payment_config.dart), else the app's own test
  /// mode.
  late final PaymentGateway _gateway = PaymentConfig.stripeOn
      ? StripeGateway(
          server: PaymentServer(
            PaymentConfig.paymentServerUrl,
            idToken: _authService.idToken,
          ),
        )
      : SandboxGateway();
  late final WalletViewModel _wallet = WalletViewModel(
    _cards,
    _gateway,
    uid: () => _auth.user?.uid ?? '',
    account: _auth,
    user: () => _auth.user,
    walletService: WalletService(),
  );
  final _splash = SplashGate();
  late final _welcome = WelcomeGate(_auth, _splash);
  late final GoRouter _router = createRouter(_auth, _splash);
  late final NotificationWatcher _watcher = NotificationWatcher(
    products: _productService,
    orders: _orderService,
  );

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
  }

  /// Start/stop alert listeners, bring back the saved cart after login and
  /// forget it on sign-out.
  void _onAuthChanged() {
    final user = _auth.user;
    if (_auth.status == AuthStatus.signedIn && user != null) {
      _watcher.start(user);
      // Students and crew shop; the owner has no cart.
      if (!user.isOwner) unawaited(_cart.restoreFor(user.uid));
    } else {
      _watcher.stop();
      if (_auth.status == AuthStatus.signedOut) _cart.forgetUser();
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _watcher.stop();
    _welcome.dispose(); // first: it listens to the login and the opening
    _auth.dispose();
    _cart.dispose();
    _settings.dispose();
    _wallet.dispose();
    _cards.dispose();
    _router.dispose();
    _splash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider.value(value: _authService),
        Provider.value(value: _productService),
        Provider.value(value: _stockService),
        Provider.value(value: _orderService),
        Provider.value(value: _moneyService),
        Provider.value(value: _budgetPlanner),
        Provider.value(value: _speech),
        Provider.value(value: _chatAi),
        Provider.value(value: _gateway),
        ChangeNotifierProvider.value(value: _wallet),
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider.value(value: _cart),
        ChangeNotifierProvider.value(value: _settings),
      ],
      // Rebuilds the whole app when the language or light/dark mode changes.
      child: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) => MaterialApp.router(
          title: 'UTS SmartShop',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildAppTheme(brightness: Brightness.dark),
          themeMode: _settings.themeMode,
          locale: _settings.locale,
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _router,
          // Status bar icons dark on light pages and light in dark mode.
          // The navy screens (opening, sign-in, profile) set their own.
          // The welcome lies over the pages after signing in.
          builder: (context, child) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
                statusBarBrightness: dark ? Brightness.dark : Brightness.light,
              ),
              child: WelcomeLayer(gate: _welcome, child: child!),
            );
          },
        ),
      ),
    );
  }
}
