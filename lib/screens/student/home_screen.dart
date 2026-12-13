import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/student/home_view_model.dart';
import '../../widgets/ai_widgets.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/common.dart';
import '../../widgets/deal_widgets.dart';
import '../../widgets/feature_carousel.dart';
import '../../widgets/floating_nav_bar.dart';
import '../../widgets/motion.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/user_avatar.dart';

/// Student Home in the soft AI-assistant style: greeting and search, quick
/// chips, one photo carousel (the koperasi, the AI tip, the planner, green
/// shopping), categories, Save Food deals, then every product in two
/// columns. The AI orb in the bottom bar opens the voice assistant.
/// Sections slide in one after another. Data and actions: [HomeViewModel].
class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>();
    return PearlBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Builder(
            builder: (context) {
              if (vm.error != null) return ErrorView(error: vm.error!);
              final products = vm.products;
              final deals = vm.deals;
              final popular = vm.popular;
              final ask = _mealQuestion(context, vm.dayPart);

              final sections = <Widget>[
                const _Header(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: TextField(
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: context.tr('Search products'),
                      prefixIcon: const Icon(Icons.search),
                      // Or just say it: the AI listens.
                      suffixIcon: IconButton(
                        tooltip: context.tr('Ask the SmartShop AI by voice'),
                        icon: Icon(
                          Icons.mic_none_rounded,
                          color: context.brand,
                        ),
                        onPressed: () => context.push('/assistant?listen=1'),
                      ),
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(28)),
                      ),
                    ),
                    onSubmitted: (q) => context.push(
                      '/products?q=${Uri.encodeQueryComponent(q.trim())}',
                    ),
                  ),
                ),
                _QuickChips(mealQuestion: ask),
                _ReadyOrdersBanner(orders: vm.readyOrders),
                // The koperasi, the AI tip, the planner and green shopping
                // (swipe, or wait) beside today's hot deal; the categories
                // under them.
                _CarouselAndDeal(
                  dayPart: vm.dayPart,
                  question: ask,
                  featured: vm.featured,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  child: CategoryCircles(covers: vm.categoryCovers),
                ),
                if (deals.isNotEmpty) ...[
                  SectionHeader(
                    title: '🍞 ${context.tr('Save Food deals')}',
                    action: context.tr('See all'),
                    onAction: () => context.push('/products?saveFood=1'),
                  ),
                  _ProductCarousel(products: deals),
                ],
                SectionHeader(
                  title: '✨ ${context.tr('Recommended for you')}',
                  action: context.tr('See all'),
                  onAction: () => context.push('/products'),
                ),
                if (products == null)
                  const SizedBox(height: 120, child: LoadingView())
                else if (popular.isEmpty)
                  EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: context.tr(
                      products.isEmpty
                          ? 'No products yet'
                          : 'Everything is sold out',
                    ),
                    message: context.tr(
                      products.isEmpty
                          ? 'The koperasi has not added any products.'
                          : 'Check back after the next delivery.',
                    ),
                  ),
              ];
              // Everything else in stock, best sellers first, two a row
              // (the Save Food deals are already in their row above).
              final more = popular.where((p) => !p.isOnSaveFood).toList();
              final textScale = MediaQuery.textScalerOf(context).scale(1);

              return CustomScrollView(
                slivers: [
                  SliverList.list(
                    children: [
                      for (var i = 0; i < sections.length; i++)
                        FadeSlideIn(
                          delay: stagger(i, stepMs: 60),
                          child: sections[i],
                        ),
                    ],
                  ),
                  if (more.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      sliver: SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: gridColumns(
                            context,
                            minTileWidth: 160,
                          ),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: 150 + 76 * textScale,
                        ),
                        itemCount: more.length,
                        itemBuilder: (context, i) => FadeSlideIn(
                          delay: stagger(i % 6, stepMs: 50),
                          offset: 18,
                          child: ProductCard(
                            product: more[i],
                            width: null,
                            onTap: () =>
                                context.push(productPath(more[i].barcode)),
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: () => context.push('/products'),
                          icon: const Icon(Icons.grid_view_rounded),
                          label: Text(context.tr('Browse all products')),
                        ),
                      ),
                    ),
                  ],
                  // Room to scroll the last row clear of the bottom bar.
                  SliverToBoxAdapter(
                    child: SizedBox(height: 24 + context.navBarRoom),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// What the AI is asked from the chip and the tip card at this time of day.
String _mealQuestion(BuildContext context, DayPart part) =>
    context.tr(switch (part) {
      DayPart.morning => 'Breakfast under RM5',
      DayPart.afternoon => 'Lunch under RM8',
      DayPart.evening => 'Late snack under RM5',
    });

/// "Good morning, Ali 👋", the koperasi's status, points and cart.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthViewModel>().user;
    final part = context.select<HomeViewModel, DayPart>((vm) => vm.dayPart);
    final name = (user?.name ?? '').trim().split(' ').first;
    final greeting = switch (part) {
      DayPart.morning =>
        name.isEmpty ? 'Good morning 👋' : 'Good morning, {name} 👋',
      DayPart.afternoon =>
        name.isEmpty ? 'Good afternoon 👋' : 'Good afternoon, {name} 👋',
      DayPart.evening =>
        name.isEmpty ? 'Good evening 👋' : 'Good evening, {name} 👋',
    };
    final open = ShopLocation.isOpen(DateTime.now());
    final color = open ? context.eco : context.colors.error;
    String time(int hour) => formatTime(DateTime(2000, 1, 1, hour));

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: context.tr('Profile'),
            excludeSemantics: true,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.go('/profile'),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: UserAvatar(
                  name: user?.name ?? '',
                  photo: user?.photo,
                  radius: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(greeting, {'name': name}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.brand,
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        open
                            ? context.tr('UTS Koperasi · open until {time}', {
                                'time': time(AppRules.closingHour),
                              })
                            : context.tr('UTS Koperasi · opens {time}', {
                                'time': time(AppRules.openingHour),
                              }),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GreenPointsChip(points: user?.greenPoints ?? 0),
          const CartButton(),
        ],
      ),
    );
  }
}

/// Quick asks: Save Food, a meal for this time of day, a cold drink and
/// the map.
class _QuickChips extends StatelessWidget {
  const _QuickChips({required this.mealQuestion});
  final String mealQuestion;

  @override
  Widget build(BuildContext context) {
    final drink = context.tr('Cold drink under RM3');
    void ask(String q) =>
        context.push('/assistant?q=${Uri.encodeQueryComponent(q)}');
    final chips = [
      (
        '🍞',
        context.tr('Save Food'),
        () => context.push('/products?saveFood=1'),
      ),
      ('✨', mealQuestion, () => ask(mealQuestion)),
      ('🧋', drink, () => ask(drink)),
      ('📍', context.tr('Find us'), () => context.push('/shop')),
    ];
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        // 48 px left for each chip: Android's minimum tap size.
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          for (final (emoji, label, onTap) in chips)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: Text(emoji),
                label: Text(label),
                onPressed: onTap,
              ),
            ),
        ],
      ),
    );
  }
}

/// The carousel (A) and the hot deal (B) side by side, like a shop's
/// banner row; stacked on a narrow phone or with very large text.
class _CarouselAndDeal extends StatelessWidget {
  const _CarouselAndDeal({
    required this.dayPart,
    required this.question,
    required this.featured,
  });

  final DayPart dayPart;
  final String question;
  final List<Product> featured;

  static const _height = 184.0;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 340 || scale > 1.3) {
          return Column(
            children: [
              _FeatureCarousel(dayPart: dayPart, question: question),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: SizedBox(
                  height: 150,
                  child: HotDealCard(products: featured),
                ),
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: _FeatureCarousel(
                dayPart: dayPart,
                question: question,
                compact: true,
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(5, 12, 16, 0),
                child: SizedBox(
                  height: _height,
                  child: HotDealCard(products: featured, compact: true),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The AI tip for this time of day, the AI Budget Planner and green
/// shopping, in one rectangle: swipe, or wait. Each has a related photo
/// (Wikimedia Commons, CC BY-SA, credited on the slide and in About).
class _FeatureCarousel extends StatelessWidget {
  const _FeatureCarousel({
    required this.dayPart,
    required this.question,
    this.compact = false,
  });
  final DayPart dayPart;
  final String question;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (tipTitle, tipBody) = switch (dayPart) {
      DayPart.morning => (
        'Morning class soon? ☀️',
        'Ask the AI for breakfast under RM5, ready when you arrive.',
      ),
      DayPart.afternoon => (
        'Lunch break 🍛',
        'Tell the AI your budget and what you feel like.',
      ),
      DayPart.evening => (
        'Studying late? 🌙',
        'Ask the AI for a drink and a snack under RM5.',
      ),
    };
    String photo(String author, [String licence = '4.0']) => context.tr(
      'Photo: {author}, CC BY-SA {licence}',
      {'author': author, 'licence': licence},
    );
    final open = ShopLocation.isOpen(DateTime.now());
    String time(int hour) => formatTime(DateTime(2000, 1, 1, hour));
    Widget badge(IconData icon) => Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.22),
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FeatureCarousel(
        compact: compact,
        height: compact ? _CarouselAndDeal._height : 172,
        pagePadding: compact
            ? const EdgeInsets.only(left: 16, right: 5)
            : const EdgeInsets.symmetric(horizontal: 16),
        slides: [
          // Where the koperasi is, and whether it is open.
          FeatureSlide(
            image: 'assets/images/uts_campus.jpg',
            tint: AppColors.primary,
            leading: badge(Icons.storefront_rounded),
            title: context.tr('UTS Koperasi · Sibu'),
            body:
                '${open ? context.tr('Open now · until {time}', {'time': time(AppRules.closingHour)}) : context.tr('Closed now · opens {time}', {'time': time(AppRules.openingHour)})}'
                ' · ${context.tr('Pre-order, skip the queue')}',
            credit: photo('Cerevisae'),
            onTap: () => context.push('/shop'),
          ),
          // A meal the AI could suggest.
          FeatureSlide(
            image: 'assets/images/slide_meal.jpg',
            tint: AppColors.primary,
            leading: const SizedBox(
              height: 40,
              child: FittedBox(child: AiOrb(size: 40)),
            ),
            title: context.tr(tipTitle),
            body: context.tr(tipBody),
            credit: photo('Jpatokal'),
            onTap: () => context.push(
              '/assistant?q=${Uri.encodeQueryComponent(question)}',
            ),
          ),
          // A meal + drink combo, what the planner suggests.
          FeatureSlide(
            image: 'assets/images/slide_combo.jpg',
            tint: const Color(0xFF283593),
            leading: badge(Icons.auto_awesome),
            title: '✨ ${context.tr('AI Budget Planner')}',
            body: context.tr(
              'What can RM10 buy? Get 3 combos for your budget.',
            ),
            credit: photo('مانفی'),
            onTap: () => context.push('/planner'),
          ),
          // Your own bag instead of plastic: green points.
          FeatureSlide(
            image: 'assets/images/slide_bag.jpg',
            tint: AppColors.eco,
            leading: badge(Icons.eco),
            title: context.tr('Green campus, green shopping 🌱'),
            body: context.tr(
              'Bring your own bag and pick Save Food to earn green points.',
            ),
            credit: photo('TooHotToHandle', '3.0'),
            onTap: () => context.push('/points'),
          ),
        ],
      ),
    );
  }
}

class _ProductCarousel extends StatelessWidget {
  const _ProductCarousel({required this.products});
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 228,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: products.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) => FadeSlideIn(
          delay: stagger(i, stepMs: 60),
          offset: 18,
          child: ProductCard(
            product: products[i],
            onTap: () => context.push(productPath(products[i].barcode)),
          ),
        ),
      ),
    );
  }
}

/// "Order A7K2Q9 is READY" for every order waiting for pickup, with a soft
/// pulse so it catches the eye.
class _ReadyOrdersBanner extends StatelessWidget {
  const _ReadyOrdersBanner({required this.orders});
  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      child: Column(
        children: [
          for (final o in orders)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _Pulse(
                child: Card(
                  color: AppColors.accent,
                  child: ListTile(
                    onTap: () => context.push('/order/${o.id}'),
                    leading: const Icon(
                      Icons.shopping_bag,
                      color: AppColors.textOnAccent,
                    ),
                    title: Text(
                      context.tr('Order {no} is READY', {
                        'no': receiptNo(o.id),
                      }),
                      style: const TextStyle(
                        color: AppColors.textOnAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      context.tr('Show your pickup QR at the counter'),
                      style: const TextStyle(color: AppColors.textOnAccent),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: AppColors.textOnAccent,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Gentle repeating scale, for things the student should not miss.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(
      begin: 1.0,
      end: 1.025,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
