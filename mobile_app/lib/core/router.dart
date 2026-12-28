import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/campus_calendar.dart';
import '../screens/common/calendar_screen.dart';
import '../screens/student/wallet_screen.dart';
import '../viewmodels/common/calendar_view_model.dart';
import '../models/product.dart';
import '../services/auth_service.dart';
import '../services/budget_planner_service.dart';
import '../services/chat_ai_service.dart';
import '../services/location_service.dart';
import '../services/money_service.dart';
import '../services/order_service.dart';
import '../services/payment_gateway.dart';
import '../services/speech_service.dart';
import '../services/product_service.dart';
import '../services/stock_service.dart';
import '../viewmodels/auth_view_model.dart';
import '../viewmodels/cart_view_model.dart';
import '../viewmodels/settings_view_model.dart';
import '../viewmodels/common/order_view_model.dart';
import '../viewmodels/shop_map_view_model.dart';
import '../viewmodels/staff/alerts_view_model.dart';
import '../viewmodels/staff/campus_calendar_view_model.dart';
import '../viewmodels/staff/close_shop_view_model.dart';
import '../viewmodels/staff/counter_sale_view_model.dart';
import '../viewmodels/staff/dashboard_view_model.dart';
import '../viewmodels/staff/money_view_model.dart';
import '../viewmodels/staff/more_view_model.dart';
import '../viewmodels/staff/orders_queue_view_model.dart';
import '../viewmodels/staff/product_form_view_model.dart';
import '../viewmodels/staff/products_view_model.dart';
import '../viewmodels/staff/qr_label_view_model.dart';
import '../viewmodels/staff/reports_view_model.dart';
import '../viewmodels/staff/restock_view_model.dart';
import '../viewmodels/staff/staff_accounts_view_model.dart';
import '../viewmodels/staff/teach_ai_view_model.dart';
import '../viewmodels/staff/stock_view_model.dart';
import '../viewmodels/student/assistant_view_model.dart';
import '../viewmodels/student/budget_planner_view_model.dart';
import '../viewmodels/student/checkout_view_model.dart';
import '../viewmodels/student/green_points_view_model.dart';
import '../viewmodels/student/home_view_model.dart';
import '../viewmodels/student/my_orders_view_model.dart';
import '../viewmodels/student/product_detail_view_model.dart';
import '../viewmodels/student/product_list_view_model.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/profile_missing_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/splash_screen.dart';
import '../screens/common/change_password_screen.dart';
import '../screens/common/edit_profile_screen.dart';
import '../screens/common/profile_screen.dart';
import '../screens/common/receipt_screen.dart';
import '../screens/common/scanner_page.dart';
import '../screens/common/settings_screen.dart';
import '../screens/common/shop_map_screen.dart';
import '../screens/staff/alerts_screen.dart';
import '../screens/staff/campus_calendar_screen.dart';
import '../screens/staff/close_shop_screen.dart';
import '../screens/staff/counter_sale_screen.dart';
import '../screens/staff/dashboard_screen.dart';
import '../screens/staff/money_screen.dart';
import '../screens/staff/more_screen.dart';
import '../screens/staff/orders_queue_screen.dart';
import '../screens/staff/product_form_screen.dart';
import '../screens/staff/products_screen.dart';
import '../screens/staff/qr_label_screen.dart';
import '../screens/staff/reports_screen.dart';
import '../screens/staff/restock_screen.dart';
import '../screens/staff/staff_accounts_screen.dart';
import '../screens/staff/teach_ai_screen.dart';
import '../screens/staff/staff_shell.dart';
import '../screens/staff/stock_screen.dart';
import '../screens/student/assistant_screen.dart';
import '../screens/student/budget_planner_screen.dart';
import '../screens/student/cart_screen.dart';
import '../screens/student/green_points_screen.dart';
import '../screens/student/home_screen.dart';
import '../screens/student/my_orders_screen.dart';
import '../screens/student/order_detail_screen.dart';
import '../screens/student/order_placed_screen.dart';
import '../screens/common/add_card_screen.dart';
import '../screens/common/payment_methods_screen.dart';
import '../screens/student/product_detail_screen.dart';
import '../screens/student/product_list_screen.dart';
import '../screens/student/scan_screen.dart';
import '../screens/student/student_shell.dart';

const _authPages = {'/login', '/register', '/forgot-password'};

/// Pages both roles may open.
bool _isShared(String loc) =>
    loc.startsWith('/receipt/') ||
    loc.startsWith('/account/') ||
    loc == '/settings' ||
    loc == '/shop' ||
    loc == '/calendar' ||
    loc == '/scanner';

/// Staff pages only the owner may open (money, planning, product details,
/// the team). Crew are sent back to their dashboard; the security rules
/// block the data as well.
bool isOwnerOnlyRoute(String loc) =>
    const {
      '/staff/money',
      '/staff/reports',
      '/staff/close',
      '/staff/restock',
      '/staff/calendar',
      '/staff/product-new',
      '/staff/accounts',
      '/staff/teach-ai',
    }.contains(loc) ||
    loc.startsWith('/staff/product/');

/// Keeps the opening animation on screen until it has finished playing.
class SplashGate extends ChangeNotifier {
  bool _done = false;
  bool get done => _done;

  void finish() {
    if (_done) return;
    _done = true;
    notifyListeners();
  }
}

/// The welcome plays once each time someone is signed in: after logging in
/// or signing up, and each time the app opens already signed in (not when
/// it only comes back from the background). It lies over the app (the
/// router already shows Home under it, so Home is ready when it lifts).
class WelcomeGate extends ChangeNotifier {
  WelcomeGate(this._auth, this._splash) {
    _auth.addListener(_changed);
    _splash.addListener(_changed);
  }

  final AuthViewModel _auth;
  final SplashGate _splash;
  String? _welcomed;

  /// The welcome is on screen: signed in, the opening has played, and it
  /// has not been seen since signing in.
  bool get showing {
    final uid = _auth.user?.uid;
    return _splash.done &&
        _auth.status == AuthStatus.signedIn &&
        uid != null &&
        _welcomed != uid;
  }

  void _changed() {
    // Signed out: the next sign-in is welcomed again.
    if (_auth.status == AuthStatus.signedOut) _welcomed = null;
    notifyListeners();
  }

  /// Seen (it ended, or Skip).
  void finish() {
    final uid = _auth.user?.uid;
    if (uid == null || _welcomed == uid) return;
    _welcomed = uid;
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_changed);
    _splash.removeListener(_changed);
    super.dispose();
  }
}

/// The opening screen comes in as a navy curtain: after "Log in" the
/// login header's curve sweeps down over the page (then the home opens).
CustomTransitionPage<void> _curtainPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 700),
      transitionsBuilder: (context, animation, _, child) => ClipPath(
        clipper: CurtainClipper(
          Curves.easeInOutCubic.transform(animation.value),
        ),
        child: child,
      ),
    );

/// No page animation: the login screen plays its own (the navy draws back
/// into the curved header), starting from the opening screen's last frame.
CustomTransitionPage<void> _plainPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      transitionsBuilder: (_, _, _, child) => child,
    );

/// A navy curve sweeping down from the login header's place ([progress]
/// 0) to below the bottom of the screen (1).
class CurtainClipper extends CustomClipper<Path> {
  CurtainClipper(this.progress);
  final double progress;

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height * 0.36 + (size.height * 0.64 + 160) * progress;
    return Path()
      ..lineTo(0, h - 20)
      ..cubicTo(w * 0.34, h + 22, w * 0.74, h - 16, w, h - 100)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(CurtainClipper oldClipper) =>
      oldClipper.progress != progress;
}

/// MVVM wiring: a page (View) together with its ViewModel. The ViewModel
/// gets the services provided at the top of the app (`c.read<...>()`) and
/// is disposed with the page, so its live Firestore streams stop too.
Widget _mvvm<T extends ChangeNotifier>(
  T Function(BuildContext c) create,
  Widget view,
) => ChangeNotifierProvider<T>(create: create, child: view);

/// go_router with role-based redirects: students -> /home, staff -> /staff.
GoRouter createRouter(AuthViewModel auth, SplashGate splash) {
  String uid() => auth.user?.uid ?? '';
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: Listenable.merge([auth, splash]),
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (!splash.done) return loc == '/splash' ? null : '/splash';
      switch (auth.status) {
        case AuthStatus.unknown:
        case AuthStatus.loadingProfile:
          return loc == '/splash' ? null : '/splash';
        case AuthStatus.signedOut:
          return _authPages.contains(loc) ? null : '/login';
        case AuthStatus.profileMissing:
          return loc == '/profile-missing' ? null : '/profile-missing';
        case AuthStatus.signedIn:
          final home = auth.isStaff ? '/staff' : '/home';
          if (_authPages.contains(loc) ||
              loc == '/splash' ||
              loc == '/profile-missing') {
            return home;
          }
          if (_isShared(loc)) return null;
          final staffRoute = loc == '/staff' || loc.startsWith('/staff/');
          // Crew are students too: they may also shop (student pages).
          if (auth.isOwner && !staffRoute) return '/staff';
          if (!auth.isStaff && staffRoute) return '/home';
          if (auth.isCrew && isOwnerOnlyRoute(loc)) return '/staff';
          return null;
      }
    },
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (_, state) =>
            _curtainPage(state, SplashScreen(gate: splash)),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (_, state) => _plainPage(state, const LoginScreen()),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (_, state) => _smoothPage(state, const RegisterScreen()),
      ),
      GoRoute(
        path: '/forgot-password',
        pageBuilder: (_, state) => _smoothPage(
          state,
          ForgotPasswordScreen(
            initialEmail: state.uri.queryParameters['email'],
          ),
        ),
      ),
      GoRoute(
        path: '/profile-missing',
        pageBuilder: (_, state) =>
            _smoothPage(state, const ProfileMissingScreen()),
      ),

      // ------------------------------------------------------------ student
      ShellRoute(
        builder: (context, state, child) =>
            StudentShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) => _mvvm(
              (c) => HomeViewModel(
                c.read<ProductService>(),
                c.read<OrderService>(),
                uid(),
              ),
              const StudentHomeScreen(),
            ),
          ),
          GoRoute(path: '/scan', builder: (_, _) => const ScanScreen()),
          GoRoute(
            path: '/orders',
            builder: (_, _) => _mvvm(
              (c) => MyOrdersViewModel(c.read<OrderService>(), uid()),
              const MyOrdersScreen(),
            ),
          ),
          GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
        ],
      ),
      GoRoute(
        path: '/product/:code',
        pageBuilder: (_, state) {
          final link = state.extra is ProductLink
              ? state.extra! as ProductLink
              : null;
          return _smoothPage(
            state,
            _mvvm(
              (c) => ProductDetailViewModel(
                c.read<ProductService>(),
                c.read<CartViewModel>(),
                state.pathParameters['code']!,
                shown: link?.product,
              ),
              ProductDetailScreen(heroTag: link?.heroTag),
            ),
          );
        },
      ),
      GoRoute(
        path: '/products',
        // Fades and grows in over Home (and back out), like a product page;
        // a "See all" section title flies into the list's title.
        pageBuilder: (_, state) {
          final q = state.uri.queryParameters;
          return _smoothPage(
            state,
            _mvvm(
              (c) => ProductListViewModel(
                c.read<ProductService>(),
                initialCategory: q['category'],
                query: q['q'],
                saveFoodOnly: q['saveFood'] == '1',
                occasion: Occasion.byId(q['occasion']),
              ),
              ProductListScreen(titleHero: _titleTag(state)),
            ),
          );
        },
      ),
      GoRoute(
        path: '/cart',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => CheckoutViewModel(
              c.read<OrderService>(),
              c.read<CartViewModel>(),
              auth,
            ),
            const CartScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/planner',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => BudgetPlannerViewModel(
              c.read<BudgetPlannerService>(),
              c.read<ProductService>(),
              c.read<CartViewModel>(),
              uid(),
            ),
            const BudgetPlannerScreen(),
          ),
        ),
      ),
      // 🤖 AI chat: opens ready to type; ?listen=1 (a mic button) starts
      // listening, ?q=... asks.
      GoRoute(
        path: '/assistant',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => AssistantViewModel(
              c.read<SpeechService>(),
              c.read<ProductService>(),
              c.read<OrderService>(),
              c.read<BudgetPlannerService>(),
              c.read<CartViewModel>(),
              uid(),
              languageCode: c.read<SettingsViewModel>().language,
              ai: c.read<ChatAiService>(),
              user: () => auth.user,
            ),
            AssistantScreen(
              initialQuestion: state.uri.queryParameters['q'],
              listenOnOpen: state.uri.queryParameters['listen'] == '1',
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/order/:id',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => OrderViewModel(
              c.read<OrderService>(),
              state.pathParameters['id']!,
              payments: c.read<PaymentGateway>(),
            ),
            const OrderDetailScreen(),
          ),
        ),
      ),
      // The SmartShop wallet and green points.
      GoRoute(
        path: '/wallet',
        pageBuilder: (_, state) => _smoothPage(state, const WalletScreen()),
      ),
      // Cards saved for paying in the app.
      GoRoute(
        path: '/cards',
        pageBuilder: (_, state) =>
            _smoothPage(state, const PaymentMethodsScreen()),
      ),
      GoRoute(
        path: '/cards/add',
        pageBuilder: (_, state) => _smoothPage(state, const AddCardScreen()),
      ),
      // "Thank you" right after placing a pre-order.
      GoRoute(
        path: '/order-placed/:id',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => OrderViewModel(
              c.read<OrderService>(),
              state.pathParameters['id']!,
            ),
            const OrderPlacedScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/points',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => GreenPointsViewModel(c.read<OrderService>(), uid()),
            const GreenPointsScreen(),
          ),
        ),
      ),

      // ------------------------------------------------------------- shared
      GoRoute(
        path: '/receipt/:id',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => OrderViewModel(
              c.read<OrderService>(),
              state.pathParameters['id']!,
            ),
            const ReceiptScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (_, state) => _smoothPage(state, const SettingsScreen()),
      ),
      // UTS dates, festivals and holidays, with the specials.
      GoRoute(
        path: '/calendar',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => CalendarViewModel(c.read<ProductService>()),
            const CalendarScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/shop',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (_) => ShopMapViewModel(GpsLocationSource()),
            const ShopMapScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/account/edit',
        pageBuilder: (_, state) =>
            _smoothPage(state, const EditProfileScreen()),
      ),
      GoRoute(
        path: '/account/password',
        pageBuilder: (_, state) =>
            _smoothPage(state, const ChangePasswordScreen()),
      ),
      GoRoute(
        path: '/scanner',
        pageBuilder: (_, state) => _smoothPage(
          state,
          ScannerPage(
            title: state.uri.queryParameters['title'] ?? 'Scan',
            hint: state.uri.queryParameters['hint'],
          ),
        ),
      ),

      // -------------------------------------------------------------- staff
      ShellRoute(
        builder: (context, state, child) =>
            StaffShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/staff',
            builder: (_, _) => _mvvm(
              (c) => DashboardViewModel(
                c.read<ProductService>(),
                c.read<OrderService>(),
                c.read<MoneyService>(),
                uid(),
                isOwner: auth.isOwner,
              ),
              const DashboardScreen(),
            ),
          ),
          GoRoute(
            path: '/staff/stock',
            builder: (_, state) => _mvvm(
              (c) => StockViewModel(
                c.read<ProductService>(),
                c.read<StockService>(),
                uid(),
              ),
              StockScreen(
                initialCode: state.uri.queryParameters['code'],
                // Dashboard "Stock in": straight to the camera.
                scanOnOpen: state.uri.queryParameters['scan'] == '1',
              ),
            ),
          ),
          GoRoute(
            path: '/staff/orders',
            builder: (_, state) => _mvvm(
              (c) => OrdersQueueViewModel(
                c.read<OrderService>(),
                uid(),
                payments: c.read<PaymentGateway>(),
              ),
              // Dashboard "Pickup": straight to the pickup QR camera.
              OrdersQueueScreen(
                scanOnOpen: state.uri.queryParameters['scan'] == '1',
              ),
            ),
          ),
          GoRoute(
            path: '/staff/money',
            builder: (_, _) => _mvvm(
              (c) => MoneyViewModel(
                c.read<OrderService>(),
                c.read<StockService>(),
                c.read<ProductService>(),
                c.read<MoneyService>(),
              ),
              const MoneyScreen(),
            ),
          ),
          GoRoute(
            path: '/staff/more',
            builder: (_, _) => _mvvm(
              (c) => MoreViewModel(
                c.read<ProductService>(),
                c.read<MoneyService>(),
                uid(),
              ),
              const MoreScreen(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/staff/reports',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => ReportsViewModel(
              c.read<OrderService>(),
              c.read<StockService>(),
              c.read<ProductService>(),
            ),
            const ReportsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/close',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => CloseShopViewModel(
              c.read<OrderService>(),
              c.read<StockService>(),
              c.read<ProductService>(),
              c.read<MoneyService>(),
              uid(),
            ),
            const CloseShopScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/restock',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => RestockViewModel(
              c.read<ProductService>(),
              c.read<OrderService>(),
              c.read<MoneyService>(),
              auth: c.read<AuthService>(),
              uid: uid(),
            ),
            const RestockScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/calendar',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => CampusCalendarViewModel(c.read<MoneyService>()),
            const CampusCalendarScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/products',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => ProductsViewModel(c.read<ProductService>()),
            const ProductsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/product-new',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => ProductFormViewModel(
              c.read<ProductService>(),
              uid(),
              newBarcode: state.uri.queryParameters['barcode'],
            ),
            ProductFormScreen(titleHero: _titleTag(state)),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/product/:code',
        // From the product list, the name flies into the title.
        pageBuilder: (_, state) {
          final link = state.extra is ProductLink
              ? state.extra! as ProductLink
              : null;
          return _smoothPage(
            state,
            _mvvm(
              (c) => ProductFormViewModel(
                c.read<ProductService>(),
                uid(),
                editBarcode: state.pathParameters['code'],
              ),
              ProductFormScreen(
                titleHero: link?.heroTag,
                name: link?.product?.name,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: '/staff/counter',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => CounterSaleViewModel(
              c.read<AuthService>(),
              c.read<ProductService>(),
              c.read<OrderService>(),
              uid(),
            ),
            CounterSaleScreen(titleHero: _titleTag(state)),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/alerts',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => AlertsViewModel(
              c.read<ProductService>(),
              c.read<StockService>(),
              uid(),
              // Only owners may list the team (to WhatsApp the crew).
              auth: auth.isOwner ? c.read<AuthService>() : null,
            ),
            AlertsScreen(
              initialTab: state.uri.queryParameters['tab'] == 'expiry' ? 1 : 0,
              titleHero: _titleTag(state),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/label/:code',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => QrLabelViewModel(
              c.read<ProductService>(),
              state.pathParameters['code']!,
            ),
            const QrLabelScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/profile',
        pageBuilder: (_, state) =>
            _smoothPage(state, const ProfileScreen(inStaffApp: true)),
      ),
      GoRoute(
        path: '/staff/accounts',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => StaffAccountsViewModel(c.read<AuthService>(), uid()),
            const StaffAccountsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/staff/teach-ai',
        pageBuilder: (_, state) => _smoothPage(
          state,
          _mvvm(
            (c) => TeachAiViewModel(c.read<BudgetPlannerService>()),
            const TeachAiScreen(),
          ),
        ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Not found')),
      body: Center(child: Text('Page not found: ${state.uri}')),
    ),
  );
}

/// The [TitleHero] tag the tapped item handed over (`extra`): its label
/// flies into the opened page's title ("See all", dashboard cards, quick
/// actions).
String? _titleTag(GoRouterState state) =>
    state.extra is String ? state.extra! as String : null;

/// Path-safe product code (barcodes from QR labels may contain any text).
String productPath(String code) => '/product/${Uri.encodeComponent(code)}';

/// What a product card hands to the product page: the product it shows
/// (the page draws at once, no spinner) and the [Hero] tag of its photo,
/// which flies into the page and back.
class ProductLink {
  const ProductLink({this.product, this.heroTag});
  final Product? product;
  final String? heroTag;
}

/// The [Hero] tag of [product]'s photo in [place] (unique on its screen:
/// one product can be in two rows).
String productHeroTag(String place, Product product) =>
    'product/$place/${product.barcode}';

/// Opens [product]'s page; its photo (tag [heroTag]) flies into the page.
Future<void> openProduct(
  BuildContext context,
  Product product, {
  String? heroTag,
}) => context.push(
  productPath(product.barcode),
  extra: ProductLink(product: product, heroTag: heroTag),
);

/// Every page opened on top (product pages, lists, the cart, the staff
/// pages): it fades in over the page before and grows a little, while a
/// photo or title flies over from where it was tapped; back plays it the
/// other way. The same flow everywhere, for students and staff.
CustomTransitionPage<void> _smoothPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 340),
      transitionsBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
