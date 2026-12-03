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
import '../../widgets/motion.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/user_avatar.dart';

/// Student Home in the soft AI-assistant style: greeting, quick chips, the
/// UTS campus banner, recommendations, a tip from the AI, categories, Save
/// Food deals and the green campus card. The AI bar at the bottom opens the
/// voice assistant. Sections slide in one after another. Data and actions:
/// [HomeViewModel].
class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>();
    return PearlBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AiBar(onTap: () => context.push('/assistant?listen=1')),
        ),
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
                const _CampusBanner(),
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
                  )
                else
                  _ProductCarousel(products: popular.take(10).toList()),
                _AiTipCard(dayPart: vm.dayPart, question: ask),
                CategoriesAndDeal(featured: vm.featured),
                if (deals.isNotEmpty) ...[
                  SectionHeader(
                    title: '🍞 ${context.tr('Save Food deals')}',
                    action: context.tr('See all'),
                    onAction: () => context.push('/products?saveFood=1'),
                  ),
                  _ProductCarousel(products: deals),
                ],
                const _GreenCampusCard(),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _BudgetPlannerCard(),
                ),
              ];

              return ListView(
                // Room for the AI bar.
                padding: const EdgeInsets.only(bottom: 104),
                children: [
                  for (var i = 0; i < sections.length; i++)
                    FadeSlideIn(
                      delay: stagger(i, stepMs: 60),
                      child: sections[i],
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

/// The UTS campus in Sibu: where the koperasi is. Tap for the map.
/// Photo: Cerevisae, CC BY-SA 4.0, via Wikimedia Commons.
class _CampusBanner extends StatelessWidget {
  const _CampusBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final open = ShopLocation.isOpen(DateTime.now());
    String time(int hour) => formatTime(DateTime(2000, 1, 1, hour));
    const light = Colors.white;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Pressable(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/shop'),
            child: SizedBox(
              height: 168,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ExcludeSemantics(
                    child: Image(
                      image: AssetImage('assets/images/uts_campus.jpg'),
                      fit: BoxFit.cover,
                      alignment: Alignment(0.2, 0),
                    ),
                  ),
                  // Dark at the bottom, so the white text is easy to read.
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.primary.withValues(alpha: 0.05),
                          AppColors.primary.withValues(alpha: 0.88),
                        ],
                        stops: const [0.25, 0.75],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          context.tr('UTS Koperasi · Sibu'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: light,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${open ? context.tr('Open now · until {time}', {'time': time(AppRules.closingHour)}) : context.tr('Closed now · opens {time}', {'time': time(AppRules.openingHour)})}'
                          ' · ${context.tr('Pre-order, skip the queue')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: light,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            context.tr('Photo: {author}, CC BY-SA 4.0', {
                              'author': 'Cerevisae',
                            }),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: light.withValues(alpha: 0.9),
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tip from the AI for this time of day; tap to ask it.
class _AiTipCard extends StatelessWidget {
  const _AiTipCard({required this.dayPart, required this.question});
  final DayPart dayPart;
  final String question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (title, body) = switch (dayPart) {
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Pressable(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(
              '/assistant?q=${Uri.encodeQueryComponent(question)}',
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
              child: Row(
                children: [
                  const AiOrb(size: 44),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(title),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.tr(body),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: context.brand),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Green campus, green shopping: points for no plastic bag and Save Food.
/// Photo: Rain8029, CC BY-SA 4.0, via Wikimedia Commons.
class _GreenCampusCard extends StatelessWidget {
  const _GreenCampusCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Pressable(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/points'),
            // As tall as the text; the photo fills that height.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(
                    width: 110,
                    child: ExcludeSemantics(
                      child: Image(
                        image: AssetImage('assets/images/uts_green.jpg'),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Green campus, green shopping 🌱'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: context.eco,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr(
                              'Skip the plastic bag and pick Save Food to earn '
                              'green points.',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.tr('Photo: {author}, CC BY-SA 4.0', {
                              'author': 'Rain8029',
                            }),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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

/// Typing instead of speaking: the AI Budget Planner with a budget box.
class _BudgetPlannerCard extends StatelessWidget {
  const _BudgetPlannerCard();

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/planner'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    gradient: AppColors.brandGradient,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.auto_awesome, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '✨ ${context.tr('AI Budget Planner')}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr(
                          'What can RM10 buy? Get 3 combos for your budget.',
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
