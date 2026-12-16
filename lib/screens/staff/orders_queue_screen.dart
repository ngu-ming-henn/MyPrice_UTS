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

/// Orders queue: cash pre-orders are paid at the counter first ("To pay"),
/// paid ones are packed ("To pack" -> "Ready"), then the pickup QR is
/// scanned and the items handed over; "Remind" tells the student again and
/// "Cancel uncollected" runs after closing time. Data and actions:
/// [OrdersQueueViewModel].
class OrdersQueueScreen extends StatefulWidget {
  const OrdersQueueScreen({super.key, this.scanOnOpen = false});

  /// Opens the pickup QR camera as soon as the page is shown.
  final bool scanOnOpen;

  @override
  State<OrdersQueueScreen> createState() => _OrdersQueueScreenState();
}

class _OrdersQueueScreenState extends State<OrdersQueueScreen> {
  OrdersQueueViewModel get _vm => context.read<OrdersQueueViewModel>();

  @override
  void initState() {
    super.initState();
    if (widget.scanOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scanPickup());
    }
  }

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

  String _name(Order o) => o.customerName ?? context.tr('The student');

  /// A cash pre-order: the student pays at the counter, then it is packed.
  Future<void> _takePayment(Order o) async {
    final method = await askPayment(
      context,
      title: context.tr('Take {total}', {'total': formatRM(o.toPaySen)}),
      message:
          '${o.customerName ?? context.tr('Customer')} · '
          '${context.tr('{count} item(s)', {'count': o.itemCount})}\n'
          '${context.tr('Pickup code {code}', {'code': o.pickupCode ?? '-'})}\n\n'
          '${context.tr('Take the payment now, then tap how they paid. The order is packed after that.')}',
      suggested: PaymentMethod.cash,
    );
    if (method == null || !mounted) return;
    try {
      final changed = await _vm.takePayment(o, method);
      if (!mounted) return;
      if (changed != null) {
        // Prices changed since the order: nothing was marked paid.
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(context.tr('The price has changed')),
            content: Text(
              context.tr(
                'The total is now {total}. Take that amount, then tap "Take '
                'payment" again.',
                {'total': formatRM(changed)},
              ),
            ),
            actions: [
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(48, 44)),
                onPressed: () => Navigator.pop(ctx),
                child: Text(context.tr('OK')),
              ),
            ],
          ),
        );
        return;
      }
      showSnack(
        context,
        context.tr('Paid. {name} is now in To pack.', {'name': _name(o)}),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _accept(Order o) => _run(
    () => _vm.accept(o),
    done: context.tr('Packed. {name} has been notified.', {'name': _name(o)}),
  );

  Future<void> _remind(Order o) => _run(
    () => _vm.remind(o),
    done: context.tr('Reminder sent to {name}.', {'name': _name(o)}),
  );

  Future<void> _cancel(Order o) async {
    final ok = await confirm(
      context,
      title: context.tr(o.isPending ? 'Reject order?' : 'Cancel order?'),
      message: [
        context.tr(
          o.isReady
              ? 'The packed items go back into stock.'
              : 'The student will see this order as cancelled.',
        ),
        // Money taken at the counter goes back by hand.
        if (o.paidAtCounter)
          context.tr('Give {amount} back to the student.', {
            'amount': formatRM(o.paidSen ?? o.toPaySen),
          }),
      ].join('\n\n'),
      confirmLabel: context.tr(o.isPending ? 'Reject' : 'Cancel order'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(() => _vm.cancel(o), done: context.tr('Order cancelled.'));
  }

  Future<void> _collect(Order o) async {
    if (o.isPaid) {
      // Paid already (in the app, or at the counter before packing):
      // nothing to take now.
      final method = o.paidInApp
          ? o.paymentLabel ?? context.tr(PaymentMethod.label(o.paymentMethod))
          : context.tr(PaymentMethod.label(o.paymentMethod));
      final ok = await confirm(
        context,
        title: context.tr(
          o.paidInApp ? 'Paid in the app ✓' : 'Paid at the counter ✓',
        ),
        message:
            '${o.customerName ?? context.tr('Customer')} · $method · '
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
    // Only orders placed before pre-orders were paid first.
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

  /// Staff scan the QR on the student's phone: a READY order is handed
  /// over, a cash order not paid yet is paid first.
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
            : o.needsCounterPayment
            ? (
                ok: true,
                title: context.tr('Pay first'),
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
      if (!mounted || order == null) return;
      if (order.isReady) {
        await _collect(order);
      } else if (order.needsCounterPayment) {
        await _takePayment(order);
      }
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
    final paidAtCounter = _vm.uncollectedPaidAtCounter;
    final ok = await confirm(
      context,
      title: context.tr('Cancel {count} uncollected order(s)?', {
        'count': count,
      }),
      message: [
        context.tr(
          'They were not collected before closing time. The items go back '
          'into stock and the students see "Cancelled: not collected".',
        ),
        if (paidAtCounter > 0)
          context.tr(
            '{count} of them were paid at the counter: keep that money '
            'aside to give back.',
            {'count': paidAtCounter},
          ),
      ].join('\n\n'),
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
    final toPay = vm.toPay;
    final pending = vm.pending;
    final ready = vm.ready;
    return DefaultTabController(
      // Made again once the orders have loaded, so it can open on the
      // first list with something to do.
      key: ValueKey(vm.loading),
      length: 3,
      initialIndex: toPay.isEmpty && pending.isEmpty && ready.isNotEmpty
          ? 2
          : toPay.isEmpty && pending.isNotEmpty
          ? 1
          : 0,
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
                text: context.tr('To pay ({count})', {'count': toPay.length}),
              ),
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
                  _list(
                    toPay,
                    context.tr('No cash orders waiting for payment'),
                  ),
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
          onPay: () => _takePayment(order),
          onAccept: () => _accept(order),
          onRemind: () => _remind(order),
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
    required this.onPay,
    required this.onAccept,
    required this.onRemind,
    required this.onCollect,
    required this.onCancel,
  });

  final Order order;
  final bool busy;
  final VoidCallback onPay;
  final VoidCallback onAccept;
  final VoidCallback onRemind;
  final VoidCallback onCollect;
  final VoidCallback onCancel;

  static const _buttonSize = Size(48, 44);
  static const _buttonPadding = EdgeInsets.symmetric(horizontal: 8);

  /// A button label on one line, a little smaller if it does not fit.
  static Widget _fit(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final waited = DateTime.now().difference(order.sortTime).inMinutes;
    // Orange "Remind", like Collect in another colour (dark enough for
    // readable text on the white card: contrast above 4.5).
    final remindColor = context.isDark
        ? const Color(0xFFFFB74D)
        : const Color(0xFFC2410C);
    final spinner = const SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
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
                if (order.isPaid)
                  Pill(
                    label: context.tr('Paid · {method}', {
                      'method': order.paidInApp
                          ? order.paymentLabel ?? ''
                          : context.tr(
                              PaymentMethod.label(order.paymentMethod),
                            ),
                    }),
                    icon: Icons.check_circle_rounded,
                    color: AppColors.eco,
                    textColor: Colors.white,
                  )
                // How the student pays: cash at the counter (the status
                // says "Pay at the counter"), or older orders.
                else if (order.payWith != null)
                  Pill(
                    label: context.tr(
                      PaymentMethod.choiceLabel(order.payWith!),
                    ),
                    icon: payStyleOf(order.payWith!).icon,
                    color: payStyleOf(order.payWith!).colors.first,
                    textColor: Colors.white,
                  ),
                if (order.isReady && order.remindedAt != null)
                  Pill(
                    label: context.tr('Reminded {time}', {
                      'time': formatTime(order.remindedAt!),
                    }),
                    icon: Icons.notifications_active_outlined,
                    color: remindColor,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // One row: Cancel, then the main button(s) sharing the rest, the
            // same height (and Remind / Collect the same width). A label
            // that does not fit shrinks a little instead of wrapping.
            Row(
              children: [
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    minimumSize: const Size(48, 44),
                  ),
                  onPressed: busy ? null : onCancel,
                  child: Text(
                    context.tr(order.isPending ? 'Reject' : 'Cancel'),
                  ),
                ),
                const SizedBox(width: 8),
                if (order.needsCounterPayment)
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: _buttonSize),
                      onPressed: busy ? null : onPay,
                      icon: busy
                          ? spinner
                          : const Icon(Icons.payments_outlined),
                      label: _fit(context.tr('Take payment')),
                    ),
                  )
                else if (order.isPending)
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: _buttonSize),
                      onPressed: busy ? null : onAccept,
                      icon: busy ? spinner : const Icon(Icons.inventory),
                      label: _fit(context.tr('Accept & pack')),
                    ),
                  )
                else ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: remindColor,
                        side: BorderSide(color: remindColor),
                        minimumSize: _buttonSize,
                        padding: _buttonPadding,
                      ),
                      onPressed: busy ? null : onRemind,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: _fit(context.tr('Remind')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: _buttonSize,
                        padding: _buttonPadding,
                      ),
                      onPressed: busy ? null : onCollect,
                      icon: const Icon(Icons.check),
                      label: _fit(context.tr('Collect')),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
