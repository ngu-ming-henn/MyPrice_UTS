import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/budget_plan.dart';
import '../../viewmodels/student/assistant_view_model.dart';
import '../../widgets/ai_widgets.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/planner_widgets.dart';
import '../../widgets/product_widgets.dart';

/// 🎙️ SmartShop AI: tap the orb and speak in English or Malay (or type).
/// Meal combos within a budget, the order status or the Save Food deals.
/// Data and actions: [AssistantViewModel].
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    this.initialQuestion,
    this.listenOnOpen = false,
  });

  /// Asked straight away, e.g. from a Home chip.
  final String? initialQuestion;

  /// Opened from the Home AI bar: start listening at once.
  final bool listenOnOpen;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _typed = TextEditingController();

  AssistantViewModel get _vm => context.read<AssistantViewModel>();

  /// Examples the student can tap (they also show what to say).
  static const _examples = [
    'Breakfast under RM5, tak pedas',
    'Nak air sejuk, kurang manis',
    'Pen and shampoo under RM15',
    'Hostel stuff under RM20',
    'Where is my order?',
    'Any Save Food deals?',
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
      }
    });
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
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
              listening: vm.listening,
              onSend: _send,
              onMic: vm.listening ? vm.stopListening : vm.startListening,
            ),
          ],
        ),
      ),
    );
  }

  /// Before an answer: the orb, waiting, listening or thinking.
  Widget _stage(AssistantViewModel vm) {
    final theme = Theme.of(context);
    final listening = vm.listening;
    final thinking = vm.status == AssistantStatus.thinking;
    return Column(
      children: [
        const SizedBox(height: 24),
        AiOrb(
          size: 132,
          listening: listening,
          level: vm.level,
          onTap: listening ? vm.stopListening : vm.startListening,
          semanticLabel: context.tr(
            listening ? 'Stop listening' : 'Tap to speak',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          thinking
              ? context.tr('Thinking…')
              : listening
              ? context.tr('Listening…')
              : context.tr('Tap the orb and speak'),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: context.brand,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        if (listening || thinking) ...[
          if (vm.heard.isNotEmpty)
            Text(
              '“${vm.heard}”',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          const SizedBox(height: 12),
          if (listening) SoundWave(level: vm.level),
        ] else ...[
          Text(
            context.tr(
              'English or Bahasa Melayu. Say your budget and what you feel '
              'like, for example:',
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
              for (final example in _examples)
                ActionChip(
                  label: Text(context.tr(example)),
                  onPressed: () => vm.ask(context.tr(example)),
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

  /// The answer: what was heard, then combos, orders or deals.
  List<Widget> _answer(AssistantViewModel vm) {
    final theme = Theme.of(context);
    final answer = vm.answer;
    final heardRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AiOrb(size: 36),
        const SizedBox(width: 4),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                context.tr('You said: “{words}”', {'words': vm.heard}),
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ),
        ),
      ],
    );
    if (vm.failure != null || answer == null) {
      return [
        heardRow,
        const SizedBox(height: 12),
        ErrorView(error: vm.failure ?? ''),
      ];
    }
    final body = switch (answer.task) {
      AssistantTask.plan => _planAnswer(answer),
      AssistantTask.orders => _ordersAnswer(answer),
      AssistantTask.deals => _dealsAnswer(answer),
    };
    return [
      heardRow,
      const SizedBox(height: 12),
      for (var i = 0; i < body.length; i++)
        FadeSlideIn(delay: stagger(i, stepMs: 90), child: body[i]),
      const SizedBox(height: 16),
      Center(
        child: TextButton.icon(
          onPressed: vm.startListening,
          icon: const Icon(Icons.mic_none_rounded),
          label: Text(context.tr('Ask something else')),
        ),
      ),
    ];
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
            title: Text(context.tr('No Save Food deals right now.')),
            subtitle: Text(context.tr('They appear when food is near expiry.')),
          ),
        ),
      ];
    }
    return [
      for (final p in answer.deals.take(8))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ProductTile(
            product: p,
            onTap: () => context.push(productPath(p.barcode)),
          ),
        ),
    ];
  }
}

/// Type a question, or tap the mic.
class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.listening,
    required this.onSend,
    required this.onMic,
  });

  final TextEditingController controller;
  final bool listening;
  final VoidCallback onSend;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: context.tr('Or type your question…'),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(28)),
                  ),
                  suffixIcon: IconButton(
                    tooltip: context.tr('Send'),
                    icon: const Icon(Icons.send_rounded),
                    onPressed: onSend,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: context.tr(listening ? 'Stop listening' : 'Speak'),
              iconSize: 26,
              style: IconButton.styleFrom(
                backgroundColor: listening ? AppColors.error : context.brand,
                foregroundColor: context.colors.onPrimary,
                minimumSize: const Size(52, 52),
              ),
              icon: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded),
              onPressed: onMic,
            ),
          ],
        ),
      ),
    );
  }
}
