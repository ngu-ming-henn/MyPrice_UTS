import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../core/constants.dart';
import '../../models/budget_plan.dart';
import '../../models/campus_calendar.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/student/assistant_view_model.dart';
import '../../widgets/ai_widgets.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/common.dart';
import '../../widgets/festive.dart';
import '../../widgets/motion.dart';
import '../../widgets/planner_widgets.dart';
import '../../widgets/product_widgets.dart';

/// 🤖 SmartShop AI, a chat: type (or tap the mic and speak) in English or
/// Malay. A live robot greets you, listens, thinks and answers: meal combos
/// within a budget, the order status or the special deals. Data and
/// actions: [AssistantViewModel].
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    this.initialQuestion,
    this.listenOnOpen = false,
  });

  /// Asked straight away, e.g. from a Home chip.
  final String? initialQuestion;

  /// Opened from a mic button: start listening at once (otherwise the
  /// page opens ready to type).
  final bool listenOnOpen;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _typed = TextEditingController();
  final _typing = FocusNode();
  final _robot = GlobalKey<RobotBuddyState>();

  /// What the robot says when tapped (one after another).
  static const _greetings = [
    'Hi! What can I find for you today? 👋',
    'Tell me your budget, I will do the maths 🧮',
    'Hehe, that tickles! 😆',
    'Hungry? Try "lunch under RM8" 🍛',
    'I know every item in the koperasi 🛒',
  ];
  int _greeting = 0;

  AssistantViewModel get _vm => context.read<AssistantViewModel>();

  /// Examples the student can tap (they also show what to say).
  static const _examples = [
    'Breakfast under RM5, tak pedas',
    'Nak air sejuk, kurang manis',
    'Pen and shampoo under RM15',
    'Hostel stuff under RM20',
    'Where is my order?',
    'Any special deals?',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final question = widget.initialQuestion;
      if (question != null && question.trim().isNotEmpty) {
        _vm.ask(question);
      } else if (widget.listenOnOpen) {
        _vm.startListening();
      } else {
        _robot.currentState?.hello(); // waves hello
      }
    });
  }

  @override
  void dispose() {
    _typed.dispose();
    _typing.dispose();
    super.dispose();
  }

  /// "Ask something else": back to the robot, ready to type.
  void _askAgain() {
    _vm.reset();
    _typing.requestFocus();
  }

  void _send() {
    final text = _typed.text;
    if (text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    _typed.clear();
    _vm.ask(text);
  }

  Future<void> _preorder(Combo combo) async {
    final vm = _vm;
    var replace = false;
    if (vm.cartHasItems) {
      replace = await confirm(
        context,
        title: context.tr('Replace your cart?'),
        message: context.tr(
          'Your cart already has items. Replace them with this combo?',
        ),
        confirmLabel: context.tr('Replace'),
        cancelLabel: context.tr('Keep both'),
      );
      if (!mounted) return;
    }
    vm.addToCart(combo, replaceCart: replace);
    await context.push('/cart');
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AssistantViewModel>();
    return PearlBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(context.tr('SmartShop AI')),
          actions: const [CartButton(), SizedBox(width: 4)],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (vm.status == AssistantStatus.answered)
                    ..._answer(vm)
                  else
                    _stage(vm),
                ],
              ),
            ),
            _InputBar(
              controller: _typed,
              focusNode: _typing,
              listening: vm.listening,
              onSend: _send,
              onMic: vm.listening ? vm.stopListening : vm.startListening,
            ),
          ],
        ),
      ),
    );
  }

  /// Before an answer: the robot, waiting, listening or thinking.
  Widget _stage(AssistantViewModel vm) {
    final theme = Theme.of(context);
    final listening = vm.listening;
    final thinking = vm.status == AssistantStatus.thinking;
    final say = thinking
        ? context.tr('Let me think… 🤔')
        : listening
        ? (vm.heard.isEmpty
              ? context.tr('I am listening… 👂')
              : '“${vm.heard}”')
        : context.tr(_greetings[_greeting % _greetings.length]);
    return Column(
      children: [
        const SizedBox(height: 8),
        SpeechBubble(text: say),
        const SizedBox(height: 4),
        RobotBuddy(
          key: _robot,
          size: 150,
          mood: thinking
              ? MascotMood.thinking
              : listening
              ? MascotMood.listening
              : MascotMood.idle,
          level: vm.level,
          hat: festiveHat(context),
          onTap: () => setState(() => _greeting++),
          semanticLabel: context.tr('The SmartShop AI robot. Tap to say hi.'),
        ),
        const SizedBox(height: 12),
        if (listening)
          SoundWave(level: vm.level)
        else if (thinking)
          const TypingDots()
        else ...[
          Text(
            context.tr('Type what you need, or tap the mic'),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: context.brand,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            vm.canAskAnything
                ? context.tr(
                    'English or Bahasa Melayu. Ask me anything, or tell me '
                    'your budget and what you feel like, for example:',
                  )
                : context.tr(
                    'English or Bahasa Melayu. Tell me your budget and what '
                    'you feel like, for example:',
                  ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, example) in _examples.indexed)
                FadeSlideIn(
                  delay: stagger(i, stepMs: 70),
                  offset: 12,
                  child: ActionChip(
                    label: Text(context.tr(example)),
                    onPressed: () => vm.ask(context.tr(example)),
                  ),
                ),
            ],
          ),
          if (vm.voiceUnavailable) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.mic_off_outlined),
                title: Text(
                  context.tr(
                    'Voice is not available on this phone (or the '
                    'microphone is off). Type your question below.',
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  /// The answer as a chat: the question on the right, the robot's reply
  /// on the left, then the combos, orders or deals.
  List<Widget> _answer(AssistantViewModel vm) {
    final answer = vm.answer;
    final failed = vm.failure != null || answer == null;
    final reply = failed
        ? context.tr('Oops, something went wrong 😥')
        : switch (answer.task) {
            AssistantTask.plan =>
              answer.combos.isEmpty
                  ? context.tr('Hmm, nothing fits that budget 😅')
                  : context.tr('Here are {count} combos for you 👇', {
                      'count': answer.combos.length,
                    }),
            AssistantTask.orders => context.tr('Here is your order status 👇'),
            AssistantTask.deals =>
              answer.deals.isEmpty
                  ? context.tr('No deals right now, check back soon!')
                  : context.tr('Today\'s special deals 👇'),
            AssistantTask.chat =>
              answer.aiReply ?? _chatReply(answer.request.chatTopic!),
          };
    final byAi = !failed && answer.aiReply != null;
    final body = failed
        ? [ErrorView(error: vm.failure ?? '')]
        : switch (answer.task) {
            AssistantTask.plan => _planAnswer(answer),
            AssistantTask.orders => _ordersAnswer(answer),
            AssistantTask.deals => _dealsAnswer(answer),
            AssistantTask.chat => _chatAnswer(
              answer.request.chatTopic!,
              byAi: byAi,
            ),
          };
    return [
      FadeSlideIn(child: _ChatBubble(text: vm.heard, mine: true)),
      const SizedBox(height: 10),
      FadeSlideIn(
        delay: const Duration(milliseconds: 160),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AiMascot(
              size: 44,
              mood: MascotMood.happy,
              hat: festiveHat(context),
            ),
            const SizedBox(width: 6),
            Flexible(child: _ChatBubble(text: reply, mine: false)),
          ],
        ),
      ),
      if (byAi)
        Padding(
          padding: const EdgeInsets.only(left: 56, top: 4),
          child: Text(
            context.tr('✨ Answered by Gemini AI'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      const SizedBox(height: 12),
      for (var i = 0; i < body.length; i++)
        FadeSlideIn(delay: stagger(i + 3, stepMs: 90), child: body[i]),
      const SizedBox(height: 16),
      Center(
        child: TextButton.icon(
          onPressed: _askAgain,
          icon: const Icon(Icons.chat_bubble_outline_rounded),
          label: Text(context.tr('Ask something else')),
        ),
      ),
    ];
  }

  /// The robot's reply to everyday talk and common questions.
  String _chatReply(ChatTopic topic) {
    String time(int hour) => formatTime(DateTime(2000, 1, 1, hour));
    final now = DateTime.now();
    final holiday = holidayOn(now);
    final hours = {
      'from': time(AppRules.openingHour),
      'to': time(AppRules.closingHour),
    };
    return switch (topic) {
      ChatTopic.hello => context.tr('Hi there! 👋 What can I get you today?'),
      ChatTopic.thanks => context.tr('You are welcome! 😊 Anything else?'),
      ChatTopic.howAreYou => context.tr(
        'I am great, thanks for asking! 🤖 Hungry for something?',
      ),
      ChatTopic.whoAreYou => context.tr(
        'I am the SmartShop AI, the UTS Koperasi helper robot 🤖 I find '
        'meals within your budget, check your orders and show the deals.',
      ),
      ChatTopic.help => context.tr('Here is what I can do for you 👇'),
      ChatTopic.hours =>
        holiday != null
            ? context.tr(
                'We are closed today ({day}). We open Monday to Friday, '
                '{from} – {to}.',
                {...hours, 'day': context.tr(holiday.title)},
              )
            : AppRules.openWeekdays.contains(now.weekday) &&
                  ShopLocation.isOpen(now)
            ? context.tr('We are open now until {to} 🕗', hours)
            : context.tr(
                'We are closed now. We open Monday to Friday, {from} – {to}.',
                hours,
              ),
      ChatTopic.location => context.tr(
        'The UTS Koperasi is the glass-front shop beside the Recreational & '
        'Student Centre (12) on the Sibu campus. Tap below for the map, '
        'photos and directions 📍',
      ),
      ChatTopic.payment => context.tr(
        'Pre-orders are paid before we pack them: in the app (SmartShop '
        'wallet, card or TNG eWallet) or in cash at the counter 💳',
      ),
      ChatTopic.points => context.tr(
        'You have {points} green points 🌱 You get +5 for skipping the '
        'plastic bag and +10 for each deal item.',
        {'points': context.read<AuthViewModel>().user?.greenPoints ?? 0},
      ),
      ChatTopic.pickup => context.tr(
        'When your order is READY, show its pickup QR at the counter. I will '
        'tell you when it is ready 🛍️',
      ),
      ChatTopic.bye => context.tr('Bye! See you at the koperasi 👋'),
      ChatTopic.unknown => context.tr(
        'Sorry, I did not get that 😅 I am still learning! Try one of these:',
      ),
    };
  }

  /// Under a chat reply: things to tap next ([byAi]: Gemini answered, so
  /// no "try one of these" after a question it understood).
  List<Widget> _chatAnswer(ChatTopic topic, {bool byAi = false}) {
    Widget go(IconData icon, String label, VoidCallback onTap) => Center(
      child: FilledButton.tonalIcon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
    return switch (topic) {
      ChatTopic.location => [
        go(Icons.map_outlined, context.tr('Open the map'), () {
          context.push('/shop');
        }),
      ],
      ChatTopic.pickup => [
        go(Icons.receipt_long, context.tr('My orders'), () {
          context.go('/orders');
        }),
      ],
      ChatTopic.points => [
        go(Icons.eco_outlined, context.tr('Green points'), () {
          context.push('/points');
        }),
      ],
      ChatTopic.unknown when byAi => const [],
      ChatTopic.hello ||
      ChatTopic.help ||
      ChatTopic.unknown ||
      ChatTopic.howAreYou => [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final example in _examples)
              ActionChip(
                label: Text(context.tr(example)),
                onPressed: () => _vm.ask(context.tr(example)),
              ),
          ],
        ),
      ],
      _ => const [],
    };
  }

  List<Widget> _planAnswer(AssistantAnswer answer) {
    final request = answer.request;
    return [
      UnderstoodCard(
        wishes: answer.wishes,
        unmatched: answer.unmatched,
        extraLines: [
          '💰 ${context.tr(request.budgetHeard ? 'Budget {price}' : 'Budget {price} (say e.g. "bawah RM8" to change it)', {'price': formatRM(request.budgetSen)})}',
          if (answer.things.isEmpty)
            '🍽️ ${[for (final slot in request.slots) context.tr(slot)].join(' + ')}'
          else
            '🛒 ${answer.things.map((t) => t.word).join(' + ')}',
        ],
      ),
      if (answer.combos.isEmpty)
        EmptyState(
          icon: Icons.savings_outlined,
          title: context.tr('No combo fits this budget. Try a higher amount.'),
        )
      else
        for (var i = 0; i < answer.combos.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ComboCard(
              combo: answer.combos[i],
              rank: i + 1,
              wishes: answer.wishes,
              onPreorder: () => _preorder(answer.combos[i]),
            ),
          ),
    ];
  }

  List<Widget> _ordersAnswer(AssistantAnswer answer) {
    if (answer.orders.isEmpty) {
      return [
        Card(
          child: ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: Text(context.tr('You have no open orders.')),
            subtitle: Text(context.tr('Ask me for a meal and pre-order it!')),
          ),
        ),
      ];
    }
    return [
      for (final o in answer.orders)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              onTap: () => context.push('/order/${o.id}'),
              leading: Icon(
                o.isReady ? Icons.shopping_bag : Icons.hourglass_top,
                color: o.isReady ? context.eco : context.brand,
              ),
              title: Text(
                context.tr(
                  o.isReady
                      ? 'Order {no} is READY'
                      : 'Order {no} is being prepared',
                  {'no': receiptNo(o.id)},
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                context.tr(
                  o.isReady
                      ? 'Show your pickup QR at the counter'
                      : 'We will let you know when it is ready.',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        ),
    ];
  }

  List<Widget> _dealsAnswer(AssistantAnswer answer) {
    if (answer.deals.isEmpty) {
      return [
        Card(
          child: ListTile(
            leading: const Icon(Icons.eco_outlined),
            title: Text(context.tr('No special deals right now.')),
            subtitle: Text(
              context.tr('They appear when the koperasi marks items down.'),
            ),
          ),
        ),
      ];
    }
    return [
      for (final p in answer.deals.take(8))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ProductTile(product: p, onTap: () => openProduct(context, p)),
        ),
    ];
  }
}

/// One message in the chat: the student's on the right in the brand
/// colour, the robot's on the left.
class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.text, required this.mine});
  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const round = Radius.circular(20);
    const corner = Radius.circular(6);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine
              ? context.brand
              : (context.isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.only(
            topLeft: round,
            topRight: round,
            bottomLeft: mine ? round : corner,
            bottomRight: mine ? corner : round,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          text,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: mine ? context.colors.onPrimary : null,
          ),
        ),
      ),
    );
  }
}

/// The mic on the left, the question, and Send on the right where the
/// thumb is (side by side they were easy to mix up).
class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.listening,
    required this.onSend,
    required this.onMic,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool listening;
  final VoidCallback onSend;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Row(
          children: [
            // The mic: a soft button, red while listening.
            IconButton.filledTonal(
              tooltip: context.tr(listening ? 'Stop listening' : 'Speak'),
              iconSize: 24,
              style: IconButton.styleFrom(
                backgroundColor: listening ? AppColors.error : null,
                foregroundColor: listening ? Colors.white : context.brand,
                minimumSize: const Size(52, 52),
              ),
              icon: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded),
              onPressed: onMic,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: context.tr('Type your question…'),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(28)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Send: the main button, on the right.
            IconButton.filled(
              tooltip: context.tr('Send'),
              iconSize: 22,
              style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
              icon: const Icon(Icons.send_rounded),
              onPressed: onSend,
            ),
          ],
        ),
      ),
    );
  }
}
