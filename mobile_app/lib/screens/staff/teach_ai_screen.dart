import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../viewmodels/staff/teach_ai_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';

/// "Teach the AI": words students typed in the AI Budget Planner that no
/// product matched. Staff add them as tags on the right products, so the
/// AI understands them from then on, or see what students want that the
/// koperasi does not sell. Data and actions: [TeachAiViewModel].
class TeachAiScreen extends StatelessWidget {
  const TeachAiScreen({super.key});

  Future<void> _dismiss(BuildContext context, String word) async {
    try {
      await context.read<TeachAiViewModel>().dismiss(word);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<TeachAiViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Teach the AI'))),
      body: Builder(
        builder: (context) {
          if (vm.error != null) return ErrorView(error: vm.error!);
          if (vm.loading) return const LoadingView();
          final words = vm.words!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FadeSlideIn(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('Words students typed'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${context.tr('These were typed in the AI Budget Planner, but no product matched them.')}\n\n'
                          '1. ${context.tr('Teach the AI: add the word as a tag on the right products (Products → edit → Tags).')}\n'
                          '2. ${context.tr('Or stock it: if many students want something you do not sell, think about adding it.')}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (words.isEmpty)
                EmptyState(
                  icon: Icons.psychology_outlined,
                  title: context.tr('No new words yet'),
                  message: context.tr(
                    'When students type a word no product matches, it shows '
                    'up here.',
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (final w in words)
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: context.brand.withValues(
                              alpha: 0.12,
                            ),
                            child: Text(
                              '${w.count}',
                              style: TextStyle(
                                color: context.brand,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(w.word),
                          subtitle: Text(
                            w.lastAt == null
                                ? context.tr('Typed {count} times', {
                                    'count': w.count,
                                  })
                                : context.tr(
                                    'Typed {count} times · last {date}',
                                    {
                                      'count': w.count,
                                      'date': formatDate(w.lastAt!),
                                    },
                                  ),
                          ),
                          trailing: IconButton(
                            tooltip: context.tr('Dismiss'),
                            icon: const Icon(Icons.close),
                            onPressed: () => _dismiss(context, w.word),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
