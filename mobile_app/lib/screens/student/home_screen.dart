import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/campus_calendar.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/student/home_view_model.dart';
import '../../widgets/ai_widgets.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/common.dart';
import '../../widgets/deal_widgets.dart';
import '../../widgets/feature_carousel.dart';
import '../../widgets/festive.dart';
import '../../widgets/live_icons.dart';
import '../../widgets/floating_nav_bar.dart';
import '../../widgets/motion.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/user_avatar.dart';

/// Student Home in the soft AI-assistant style: greeting and search, four
/// shortcuts, one carousel (the koperasi, the AI tip, the planner, green
/// shopping) beside the top pick, categories, special deals, then every
/// product in two columns. The AI robot in the bottom bar opens the voice
/// assistant.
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
              // The festival (or exam weeks) with specials on now: its
              // deals lead the row.
              final now = DateTime.now();
              final specials = [
                ?festiveNow(context),
                if (occasionIsOn(Occasion.exams, now)) Occasion.exams,
              ].where((o) => (vm.occasionDeals[o] ?? 0) > 0).firstOrNull;

              final sections = <Widget>[
                const _Header(),
                // Crew shopping for themselves: the way back to work.
                const _BackToWork(),
                // Search, and three tabs under it, in one box.
                const _TopPanel(),
                _ReadyOrdersBanner(
                  orders: vm.readyOrders,
                  onHide: vm.hideReady,
                ),
                // The koperasi, the AI tip, the planner and green shopping
                // (swipe, or wait) beside today's hot deal; the categories
                // under them.
                _CarouselAndDeal(
                  dayPart: vm.dayPart,
                  question: ask,
                  featured: vm.featured,
                  occasionDeals: vm.occasionDeals,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  child: CategoryCircles(covers: vm.categoryCovers),
                ),
                if (deals.isNotEmpty) ...[
                  SectionHeader(
                    title: specials == null
                        ? '🏷️ ${context.tr('Special deals')}'
                        : '${specials.emoji} ${context.tr('{name} specials & deals', {'name': context.tr(specials.isFestival ? specials.label : 'Exam')})}',
                    action: context.tr('See all'),
                    heroTag: 'section/deals',
                    onAction: () => context.push(
                      '/products?saveFood=1',
                      extra: 'section/deals',
                    ),
                  ),
                  _ProductCarousel(
                    products: [
                      ...deals.where((p) => p.dealOccasion == specials?.id),
                      ...deals.where((p) => p.dealOccasion != specials?.id),
                    ],
                  ),
                ],
                SectionHeader(
                  title: '✨ ${context.tr('Recommended for you')}',
                  action: context.tr('See all'),
                  heroTag: 'section/all',
                  onAction: () =>
                      context.push('/products', extra: 'section/all'),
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
                            heroTag: productHeroTag('grid', more[i]),
                            onTap: () => openProduct(
                              context,
                              more[i],
                              heroTag: productHeroTag('grid', more[i]),
                            ),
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

/// The search box. While typing, the products that match drop down under
/// it (names starting with the letters first); Enter shows them all. The
/// mic asks the AI by voice.
class _SearchBox extends StatefulWidget {
  const _SearchBox();

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _searchAll(String q) {
    final query = q.trim();
    if (query.isEmpty) return;
    _focus.unfocus();
    context.push('/products?q=${Uri.encodeQueryComponent(query)}');
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.read<HomeViewModel>();
    return LayoutBuilder(
      builder: (context, box) => RawAutocomplete<Product>(
        textEditingController: _text,
        focusNode: _focus,
        displayStringForOption: (p) => p.name,
        optionsBuilder: (value) => vm.suggestions(value.text),
        onSelected: (p) {
          _text.clear();
          _focus.unfocus();
          openProduct(context, p);
        },
        fieldViewBuilder: (context, text, focus, _) => TextField(
          controller: text,
          focusNode: focus,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: context.tr('Search products'),
            prefixIcon: const Icon(Icons.search),
            // Or just say it: the AI listens.
            suffixIcon: IconButton(
              tooltip: context.tr('Ask the SmartShop AI by voice'),
              icon: Icon(Icons.mic_none_rounded, color: context.brand),
              onPressed: () => context.push('/assistant?listen=1'),
            ),
            // A soft pill inside the top box.
            filled: true,
            fillColor: context.isDark
                ? const Color(0xFF2A2D50)
                : const Color(0xFFF1F0F8),
            border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(24)),
              borderSide: BorderSide.none,
            ),
            enabledBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(24)),
              borderSide: BorderSide.none,
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(24)),
              borderSide: BorderSide(
                color: AppColors.primaryBright,
                width: 1.5,
              ),
            ),
          ),
          onSubmitted: _searchAll,
        ),
        optionsViewBuilder: (context, onSelected, options) => _Suggestions(
          width: box.maxWidth,
          typed: _text.text,
          products: options.toList(),
          onPick: onSelected,
          onAll: () => _searchAll(_text.text),
        ),
      ),
    );
  }
}

/// The drop-down under the search box: each match with its photo and
/// price, the typed letters in bold; "See all" at the bottom.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.width,
    required this.typed,
    required this.products,
    required this.onPick,
    required this.onAll,
  });

  final double width;
  final String typed;
  final List<Product> products;
  final ValueChanged<Product> onPick;
  final VoidCallback onAll;

  /// The name with the typed letters in bold.
  TextSpan _name(BuildContext context, String name) {
    final style = Theme.of(context).textTheme.bodyLarge;
    final q = typed.trim().toLowerCase();
    final at = q.isEmpty ? -1 : name.toLowerCase().indexOf(q);
    if (at < 0) return TextSpan(text: name, style: style);
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: name.substring(0, at)),
        TextSpan(
          text: name.substring(at, at + q.length),
          style: TextStyle(fontWeight: FontWeight.w800, color: context.brand),
        ),
        TextSpan(text: name.substring(at + q.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Material(
          elevation: 10,
          shadowColor: AppColors.primary.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          color: context.isDark ? AppColors.surfaceDark : Colors.white,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width, maxHeight: 360),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              shrinkWrap: true,
              children: [
                for (final (i, p) in products.indexed)
                  FadeSlideIn(
                    delay: stagger(i, stepMs: 30),
                    offset: 8,
                    child: ListTile(
                      onTap: () => onPick(p),
                      leading: ProductImage(product: p, size: 44, radius: 10),
                      title: Text.rich(
                        _name(context, p.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${formatRM(p.effectivePriceSen)} · ${context.tr(p.category)}'
                        '${p.isOutOfStock ? ' · ${context.tr('Out of stock')}' : ''}',
                        style: theme.textTheme.bodySmall,
                      ),
                      trailing: p.isOnSaveFood
                          ? const Icon(
                              Icons.local_offer_rounded,
                              color: AppColors.accent,
                              size: 20,
                            )
                          : null,
                    ),
                  ),
                ListTile(
                  onTap: onAll,
                  leading: const Icon(Icons.search),
                  title: Text(
                    context.tr('See all results for “{q}”', {
                      'q': typed.trim(),
                    }),
                    style: TextStyle(
                      color: context.brand,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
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

/// "Good morning, Ali 👋", the koperasi's status, points and cart. Live:
/// it follows the clock (morning, afternoon, evening; open or closed).
class _Header extends StatefulWidget {
  const _Header();

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthViewModel>().user;
    context.select<HomeViewModel, DayPart>((vm) => vm.dayPart);
    final part = dayPartOf(DateTime.now());
    final name = (user?.name ?? '').trim().split(' ').first;
    final greeting = switch (part) {
      DayPart.morning =>
        name.isEmpty ? 'Good morning 👋' : 'Good morning, {name} 👋',
      DayPart.afternoon =>
        name.isEmpty ? 'Good afternoon 👋' : 'Good afternoon, {name} 👋',
      DayPart.evening =>
        name.isEmpty ? 'Good evening 👋' : 'Good evening, {name} 👋',
    };
    final holiday = holidayOn(DateTime.now());
    final open = holiday == null && ShopLocation.isOpen(DateTime.now());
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
                        holiday != null
                            ? context.tr(
                                'UTS Koperasi · closed today ({day})',
                                {'day': context.tr(holiday.title)},
                              )
                            : open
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

/// For crew shopping as a customer: a slim strip back to the staff app. It
/// replaced a "Work" tab, which pushed the AI robot off the middle of the
/// bottom bar. Nothing for students.
class _BackToWork extends StatelessWidget {
  const _BackToWork();

  @override
  Widget build(BuildContext context) {
    final isCrew = context.select<AuthViewModel, bool>((a) => a.isCrew);
    if (!isCrew) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final dark = context.isDark;
    final line = dark ? const Color(0xFF34375A) : const Color(0xFFD5D8E5);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Semantics(
        button: true,
        label: context.tr('Back to work'),
        excludeSemantics: true,
        child: Material(
          color: dark ? const Color(0xFF1F2240) : Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: line),
          ),
          child: InkWell(
            onTap: () => context.go('/staff'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              child: Row(
                children: [
                  Icon(Icons.badge_outlined, size: 20, color: context.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr('Shopping as a customer'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Looks like a button; the whole strip is the target.
                  Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: context.colors.primary,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          context.tr('Back to work'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: context.colors.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: context.colors.onPrimary,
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

/// The top box (the student's sketch): the search on top, and three tabs
/// under it: the deals (the festival's or the exam weeks' specials while
/// they are on), the campus calendar (with what is next) and the map.
class _TopPanel extends StatelessWidget {
  const _TopPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = context.isDark;
    final line = dark ? const Color(0xFF34375A) : const Color(0xFFD5D8E5);
    final now = DateTime.now();

    // The wallet: its balance (and green points).
    final user = context.watch<AuthViewModel>().user;
    final points = user?.greenPoints ?? 0;
    final wallet = (
      const LiveWalletIcon(colour: FeatureColors.wallet),
      FeatureColors.wallet,
      context.tr('Wallet'),
      points > 0
          ? '${formatRM(user?.walletSen ?? 0)} · '
                '${context.tr('{points} pts', {'points': points})}'
          : formatRM(user?.walletSen ?? 0),
      '/wallet',
    );

    // The calendar tab says what is next.
    final next = nextHighlight(now);
    final days = next?.span.daysUntil(now) ?? 0;
    final name = context.tr(next?.occasion?.shortLabel ?? 'Exams');
    final calendar = (
      const LiveCalendarIcon(colour: FeatureColors.calendar),
      FeatureColors.calendar,
      context.tr('Calendar'),
      next == null
          ? context.tr('UTS dates')
          : days <= 0
          ? context.tr('{name} now', {'name': name})
          : context.tr('{days} days to {name}', {'days': days, 'name': name}),
      '/calendar',
    );
    final map = (
      const LivePinIcon(colour: FeatureColors.map),
      FeatureColors.map,
      context.tr('Find us'),
      context.tr('Campus map'),
      '/shop',
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Material(
        color: dark ? const Color(0xFF1F2240) : Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: line),
        ),
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(10, 10, 10, 6),
              child: _SearchBox(),
            ),
            Divider(height: 1, thickness: 1, color: line),
            IntrinsicHeight(
              child: Row(
                children: [
                  for (final (i, (icon, tint, title, caption, path)) in [
                    wallet,
                    calendar,
                    map,
                  ].indexed) ...[
                    if (i > 0)
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        indent: 14,
                        endIndent: 14,
                        color: line,
                      ),
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: '$title, $caption',
                        excludeSemantics: true,
                        child: InkWell(
                          onTap: () => context.push(path),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: tint.withValues(
                                      alpha: dark ? 0.24 : 0.16,
                                    ),
                                  ),
                                  child: icon,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                            ),
                                      ),
                                      Text(
                                        caption,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                              height: 1.15,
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
                  ],
                ],
              ),
            ),
          ],
        ),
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
    required this.occasionDeals,
  });

  final DayPart dayPart;
  final String question;
  final List<Product> featured;
  final Map<Occasion, int> occasionDeals;

  static const _height = 184.0;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 340 || scale > 1.3) {
          return Column(
            children: [
              _FeatureCarousel(
                dayPart: dayPart,
                question: question,
                occasionDeals: occasionDeals,
              ),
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
                occasionDeals: occasionDeals,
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

/// The koperasi, the AI tip for this time of day, the AI Budget Planner
/// and green shopping, in one rectangle: swipe, or wait. Every slide has
/// the same look: its own colour, with real shop items standing on it.
class _FeatureCarousel extends StatelessWidget {
  const _FeatureCarousel({
    required this.dayPart,
    required this.question,
    required this.occasionDeals,
    this.compact = false,
  });
  final DayPart dayPart;
  final String question;
  final Map<Occasion, int> occasionDeals;
  final bool compact;

  /// The first slide: today's festival (its greeting and specials), else
  /// the exam weeks, else what is coming up on the campus calendar.
  FeatureSlide _season(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    Widget icons(List<String> list) => SizedBox(
      width: 150,
      height: 120,
      child: Stack(
        children: [
          Positioned(
            left: 18,
            top: 8,
            child: Text(list[0], style: const TextStyle(fontSize: 74)),
          ),
          Positioned(
            right: 4,
            bottom: 4,
            child: Text(list[1], style: const TextStyle(fontSize: 42)),
          ),
          Positioned(
            right: 16,
            top: 0,
            child: Text(list[2], style: const TextStyle(fontSize: 30)),
          ),
        ],
      ),
    );
    String specials(Occasion o) => (occasionDeals[o] ?? 0) > 0
        ? ' · ${context.tr('{count} specials', {'count': occasionDeals[o]})}'
        : '';
    String to(Occasion o) => (occasionDeals[o] ?? 0) > 0
        ? '/products?occasion=${o.id}'
        : '/calendar';

    final festival = festiveNow(context);
    if (festival != null) {
      final look = festiveLooks[festival]!;
      final day = sarawakHolidays
          .where((h) => h.occasion == festival && !h.span.end.isBefore(today))
          .firstOrNull;
      final days = day?.span.daysUntil(now) ?? 0;
      return FeatureSlide(
        colors: look.colors,
        art: icons(look.icons),
        leading: SizedBox(
          height: 40,
          child: FittedBox(child: AiMascot(size: 44, hat: look.hat)),
        ),
        title: context.tr(look.greeting),
        body:
            (day == null
                ? ''
                : days <= 0
                ? context.tr('{name} is today!', {
                    'name': context.tr(day.title),
                  })
                : context.tr('{name} in {days} day(s)', {
                    'name': context.tr(day.title),
                    'days': days,
                  })) +
            specials(festival),
        onTap: () => context.push(to(festival)),
      );
    }
    if (occasionIsOn(Occasion.exams, now)) {
      return FeatureSlide(
        colors: examColors,
        art: icons(examIcons),
        leading: SizedBox(
          height: 40,
          child: FittedBox(child: AiMascot(size: 44)),
        ),
        title: context.tr('Exam season: you have got this!'),
        body:
            context.tr('Good luck in your exams 📚') + specials(Occasion.exams),
        onTap: () => context.push(to(Occasion.exams)),
      );
    }
    final next = nextHighlight(now);
    final o = next?.occasion ?? Occasion.exams;
    final days = next?.span.daysUntil(now) ?? 0;
    return FeatureSlide(
      colors: festiveLooks[o]?.colors ?? examColors,
      art: icons(festiveLooks[o]?.icons ?? examIcons),
      leading: SizedBox(
        height: 40,
        child: FittedBox(child: AiMascot(size: 44)),
      ),
      title: context.tr('Coming up: {name}', {
        'name': context.tr(next?.title ?? 'Final exams'),
      }),
      body: context.tr('In {days} day(s). See the campus calendar.', {
        'days': days,
      }),
      onTap: () => context.push('/calendar'),
    );
  }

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
    final meal = switch (dayPart) {
      DayPart.morning => 'roti_canai_with_dhal',
      DayPart.afternoon => 'nasi_lemak_bungkus',
      DayPart.evening => 'maggi_curry_cup_noodles',
    };
    // Several items placed on a 150 x 120 board.
    Widget board(List<(String, double, double, double, double)> items) =>
        SizedBox(
          width: 150,
          height: 120,
          child: Stack(
            children: [
              for (final (slug, left, top, size, turn) in items)
                Positioned(
                  left: left,
                  top: top,
                  child: SlideCutout(slug, size: size, turn: turn),
                ),
            ],
          ),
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
          // A festival, the exam weeks, or what is coming up.
          _season(context),
          // Where the koperasi is, and whether it is open.
          FeatureSlide(
            colors: const [Color(0xFF0E7490), Color(0xFF164E63)],
            art: board([
              ('milo_can_400g', 2, 22, 86, -0.03),
              ('a5_notebook', 62, 16, 90, 0.035),
              ('gardenia_classic_bread', 32, 30, 88, 0),
            ]),
            leading: badge(Icons.storefront_rounded),
            title: context.tr('UTS Koperasi · Sibu'),
            body:
                '${open ? context.tr('Open now · until {time}', {'time': time(AppRules.closingHour)}) : context.tr('Closed now · opens {time}', {'time': time(AppRules.openingHour)})}'
                ' · ${context.tr('Pre-order, skip the queue')}',
            onTap: () => context.push('/shop'),
          ),
          // A meal the AI could suggest.
          FeatureSlide(
            colors: const [Color(0xFFC2410C), Color(0xFF9A3412)],
            art: SlideCutout(meal, size: 120),
            leading: SizedBox(
              height: 40,
              child: FittedBox(
                child: AiMascot(size: 44, hat: festiveHat(context)),
              ),
            ),
            title: context.tr(tipTitle),
            body: context.tr(tipBody),
            onTap: () => context.push(
              '/assistant?q=${Uri.encodeQueryComponent(question)}',
            ),
          ),
          // A meal + drink combo, what the planner suggests.
          FeatureSlide(
            colors: const [Color(0xFF7C3AED), Color(0xFF5B21B6)],
            art: Stack(
              clipBehavior: Clip.none,
              children: [
                board([
                  ('mee_goreng_mamak', 0, 14, 104, 0),
                  ('teh_ais_cup', 80, 30, 84, 0.02),
                ]),
                // What the planner works with: a budget.
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'RM10',
                      style: TextStyle(
                        color: AppColors.textOnAccent,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            leading: badge(Icons.auto_awesome),
            title: '✨ ${context.tr('AI Budget Planner')}',
            body: context.tr(
              'What can RM10 buy? Get 3 combos for your budget.',
            ),
            onTap: () => context.push('/planner'),
          ),
          // Your own bag instead of plastic: green points.
          FeatureSlide(
            colors: const [Color(0xFF047857), Color(0xFF065F46)],
            art: SizedBox(
              width: 150,
              height: 120,
              child: Stack(
                children: [
                  Positioned(
                    left: 8,
                    top: 6,
                    child: Image.asset(
                      'assets/images/reusable_bag.png',
                      height: 110,
                    ),
                  ),
                  const Positioned(
                    left: 76,
                    top: 34,
                    child: SlideCutout(
                      'reusable_water_bottle_500ml',
                      size: 86,
                      turn: 0.03,
                    ),
                  ),
                ],
              ),
            ),
            leading: badge(Icons.eco),
            title: context.tr('Green campus, green shopping 🌱'),
            body: context.tr(
              'Bring your own bag and pick deals to earn green points.',
            ),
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
            heroTag: productHeroTag('deals', products[i]),
            onTap: () => openProduct(
              context,
              products[i],
              heroTag: productHeroTag('deals', products[i]),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Order A7K2Q9 is READY" for every order waiting for pickup, with a soft
/// pulse so it catches the eye. Swipe it away to hide it ([onHide]); the
/// order stays in Orders.
class _ReadyOrdersBanner extends StatelessWidget {
  const _ReadyOrdersBanner({required this.orders, required this.onHide});
  final List<Order> orders;
  final ValueChanged<String> onHide;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      child: Column(
        children: [
          for (final o in orders)
            Dismissible(
              key: ValueKey('ready-${o.id}'),
              onDismissed: (_) {
                onHide(o.id);
                showSnack(
                  context,
                  context.tr('Hidden. Your pickup QR is still in Orders.'),
                  action: SnackBarAction(
                    label: context.tr('Orders'),
                    onPressed: () => context.go('/orders'),
                  ),
                );
              },
              child: Padding(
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
