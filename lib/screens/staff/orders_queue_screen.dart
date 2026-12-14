import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/order.dart';
import '../../viewmodels/staff/orders_queue_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_dialog.dart';
import '../../widgets/payment_widgets.dart';
import '../../widgets/verify_dialog.dart';
import '../../widgets/product_widgets.dart';
import '../common/scanner_page.dart';
import '../../widgets/floating_nav_bar.dart';

/// Orders queue: Accept & pack -> Ready -> scan pickup QR -> Collected;
/// "Cancel uncollected" after closing time. Data and actions:
/// [OrdersQueueViewModel].
class OrdersQueueScreen extends StatefulWidget {
  const OrdersQueueScreen({super.key});

  @override
  State<OrdersQueueScreen> createState() => _OrdersQueueScreenState();
}

class _OrdersQueueScreenState extends State<OrdersQueueScreen> {
  OrdersQueueViewModel get _vm => context.read<OrdersQueueViewModel>();

  /// Runs a ViewModel action and shows [done] or the error.
  Future<bool> _run(Future<void> Function() action, {String? done}) async {
    try {
      await action();
      if (mounted && done != null) showSnack(context, done);
      return true;
    } catch (e) {
      if (mounted) showError(context, e);
      return false;
    }
  }

  Future<void> _accept(Order o) => _run(
    () => _vm.accept(o),
    done: context.tr('Packed. {name} has been notified.', {
      'name': o.customerName ?? context.tr('The student'),
    }),
  );

  Future<void> _cancel(Order o) async {
    final ok = await confirm(
      context,
      title: context.tr(o.isPending ? 'Reject order?' : 'Cancel order?'),
      message: context.tr(
        o.isReady
            ? 'The packed items go back into stock.'
            : 'The student will see this order as cancelled.',
      ),
      confirmLabel: context.tr(o.isPending ? 'Reject' : 'Cancel order'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(() => _vm.cancel(o), done: context.tr('Order cancelled.'));
  }

  Future<void> _collect(Order o) async {
    if (o.paidInApp) {
      // Paid in the app at checkout: nothing to take at the counter.
      final ok = await confirm(
        context,
        title: context.tr('Paid in the app ✓'),
        message:
            '${o.customerName ?? context.tr('Customer')} · '
            '${o.paymentLabel ?? context.tr(PaymentMethod.label(o.paymentMethod))} · '
            '${formatRM(o.toPaySen)}\n\n'
            '${context.tr('Hand over the items.')}',
        confirmLabel: context.tr('Hand over'),
        cancelLabel: context.tr('Back'),
      );
      if (!ok || !mounted) return;
      if (await _run(() => _vm.collect(o, o.paymentMethod!)) && mounted) {
        await context.push('/receipt/${o.id}');
      }
      return;
    }
    final method = await askPayment(
      context,
      title: context.tr('Collect {total}', {'total': formatRM(o.toPaySen)}),
      message:
          '${o.customerName ?? context.tr('Customer')} · '
          '${context.tr('{count} item(s)', {'count': o.itemCount})}\n'
          '${context.tr('Pickup code {code}', {'code': o.pickupCode ?? '-'})}\n\n'
          '${context.tr('Take payment at the counter, then tap how they paid.')}',
      suggested: o.payWith,
    );
    if (method == null || !mounted) return;
    if (await _run(() => _vm.collect(o, method)) && mounted) {
      await context.push('/receipt/${o.id}');
    }
  }

  /// Staff scan the pickup QR on the student's phone.
  Future<void> _scanPickup() async {
    final code = await scanCode(
      context,
      title: context.tr('Scan pickup QR'),
      hint: context.tr("Scan the QR on the student's phone"),
    );
    if (code == null || !mounted) return;
    try {
      // "Verifying…", then a tick for a READY order or a red cross (TC19).
      final order = await showVerifying<Order?>(
        context,
        work: _vm.findByPickupCode(code),
        verifying: context.tr('Checking pickup code {code}', {'code': code}),
        outcome: (o) => o == null
            ? (
                ok: false,
                title: context.tr('Code not found'),
                subtitle: context.tr('No order with pickup code {code}', {
                  'code': code,
                }),
              )
            : o.isReady
            ? (
                ok: true,
                title: context.tr('Verified'),
                subtitle:
                    '${o.customerName ?? context.tr('Student')} · '
                    '${formatRM(o.toPaySen)}',
              )
            : (
                ok: false,
                title: context.tr('Not ready yet'),
                subtitle: _vm.notReadyMessage(o),
              ),
      );
      if (!mounted) return;
      if (order != null && order.isReady) await _collect(order);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// S6: after closing time, uncollected READY orders are cancelled and
  /// their stock goes back on the shelf.
  Future<void> _cancelUncollected(int count) async {
    if (count == 0) {
      showSnack(
        context,
        context.tr(
          'No uncollected orders. Ready orders can be collected until {time}.',
          {'time': formatTime(DateTime(2000, 1, 1, AppRules.closingHour))},
        ),
      );
      return;
    }
    final ok = await confirm(
      context,
      title: context.tr('Cancel {count} uncollected order(s)?', {
        'count': count,
      }),
      message: context.tr(
        'They were not collected before closing time. The items go back '
        'into stock and the students see "Cancelled: not collected".',
      ),
      confirmLabel: context.tr('Cancel orders'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      final cancelled = await _vm.cancelUncollected();
      if (mounted) {
        showSnack(
          context,
          context.tr(
            'Cancelled {count} uncollected order(s). Stock restored.',
            {'count': cancelled},
          ),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<OrdersQueueViewModel>();
    final pending = vm.pending;
    final ready = vm.ready;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Orders queue')),
          actions: [
            IconButton(
              tooltip: context.tr('Scan pickup QR'),
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _scanPickup,
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                text: context.tr('To pack ({count})', {
                  'count': pending.length,
                }),
              ),
              Tab(text: context.tr('Ready ({count})', {'count': ready.length})),
            ],
          ),
        ),
        // Above the floating bottom bar (the page runs behind it).
        floatingActionButton: Padding(
          padding: EdgeInsets.only(bottom: context.navBarRoom),
          child: FloatingActionButton.extended(
            onPressed: _scanPickup,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(context.tr('Scan pickup QR')),
          ),
        ),
        body: vm.error != null
            ? ErrorView(error: vm.error!)
            : vm.loading
            ? const LoadingView()
            : TabBarView(
                children: [
                  _list(pending, context.tr('No orders to pack')),
                  _list(
                    ready,
                    context.tr('No orders waiting for pickup'),
                    header: _uncollectedBar(vm),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _uncollectedBar(OrdersQueueViewModel vm) {
    final count = vm.uncollectedCount;
    return Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
        onPressed: vm.cancellingUncollected
            ? null
            : () => _cancelUncollected(count),
        icon: const Icon(Icons.event_busy),
        label: Text(
          count == 0
              ? context.tr('Cancel uncollected')
              : context.tr('Cancel uncollected ({count})', {'count': count}),
        ),
      ),
    );
  }

  Widget _list(List<Order> orders, String empty, {Widget? header}) {
    if (orders.isEmpty) {
      return EmptyState(icon: Icons.inbox_outlined, title: empty);
    }
    final offset = header == null ? 0 : 1;
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 96 + context.navBarRoom),
      itemCount: orders.length + offset,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        if (i < offset) return header!;
        final order = orders[i - offset];
        return _QueueCard(
          order: order,
          busy: context.watch<OrdersQueueViewModel>().isBusy(order.id),
          onAccept: () => _accept(order),
          onCollect: () => _collect(order),
          onCancel: () => _cancel(order),
        );
      },
    );
  }
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({
    required this.order,
    required this.busy,
    required this.onAccept,
    required this.onCollect,
    required this.onCancel,
  });

  final Order order;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onCollect;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final waited = DateTime.now().difference(order.sortTime).inMinutes;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.customerName ?? context.tr('Student'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                // What to collect: after any green points (the normal
                // price struck through).
                if (order.pointsDiscountSen > 0) ...[
                  Text(
                    formatRM(order.totalSen),
                    style: theme.textTheme.bodySmall?.copyWith(
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  formatRM(order.toPaySen),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            Text(
              '${receiptNo(order.id)} · ${formatTime(order.sortTime)} '
              '(${waited < 1 ? context.tr('just now') : context.tr('{min} min ago', {'min': waited})})',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final item in order.items)
              Text(
                '${item.qty} × ${item.name}${item.isSaveFood ? '  🏷️' : ''}',
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                OrderStatusPill(order: order),
                if (order.noPlasticBag)
                  Pill(
                    label: context.tr('No plastic bag'),
                    color: context.eco,
                    icon: Icons.eco,
                  ),
                if (order.pickupCode != null)
                  Pill(
                    label: context.tr('Code {code}', {
                      'code': order.pickupCode,
                    }),
                    color: Colors.blueGrey,
                  ),
                if (order.paidInApp)
                  Pill(
                    label: context.tr('Paid · {method}', {
                      'method': order.paymentLabel ?? '',
                    }),
                    icon: Icons.check_circle_rounded,
                    color: AppColors.eco,
                    textColor: Colors.white,
                  )
                // How the student said they will pay.
                else if (order.payWith != null)
                  Pill(
                    label: context.tr(
                      PaymentMethod.choiceLabel(order.payWith!),
                    ),
                    icon: payStyleOf(order.payWith!).icon,
                    color: payStyleOf(order.payWith!).colors.first,
                    textColor: Colors.white,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  onPressed: busy ? null : onCancel,
                  child: Text(
                    context.tr(order.isPending ? 'Reject' : 'Cancel'),
                  ),
                ),
                const SizedBox(width: 8),
                if (order.isPending)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 44),
                    ),
                    onPressed: busy ? null : onAccept,
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.inventory),
                    label: Text(context.tr('Accept & pack')),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: busy ? null : onCollect,
                    icon: const Icon(Icons.check),
                    label: Text(context.tr('Collect')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
