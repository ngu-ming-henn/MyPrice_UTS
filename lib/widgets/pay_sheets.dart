import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/theme.dart';
import '../core/utils/errors.dart';
import '../core/utils/format.dart';
import '../l10n/strings.dart';
import '../models/payment.dart';
import '../viewmodels/wallet_view_model.dart';
import 'animated_tick.dart';
import 'brand.dart';
import 'payment_widgets.dart';

// The screens a payment company shows while paying: confirm the card (and
// type the bank's code), approve in the e-wallet with a PIN, or scan a
// DuitNow QR. Each returns the receipt, or null when the student goes back.

Future<PaymentReceipt?> _sheet(BuildContext context, Widget child) =>
    showModalBottomSheet<PaymentReceipt>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => child,
    );

/// Pay [amountSen] with a saved [card]; the test bank may ask for a code.
Future<PaymentReceipt?> payWithCard(
  BuildContext context, {
  required WalletViewModel wallet,
  required SavedCard card,
  required int amountSen,
}) =>
    _sheet(context, _CardPay(wallet: wallet, card: card, amountSen: amountSen));

/// Approve [amountSen] in TNG eWallet with the PIN.
Future<PaymentReceipt?> payWithEwallet(
  BuildContext context, {
  required WalletViewModel wallet,
  required int amountSen,
  bool topUp = false,
}) => _sheet(
  context,
  _EwalletPay(wallet: wallet, amountSen: amountSen, topUp: topUp),
);

/// Show a DuitNow QR for [amountSen] and wait for the bank app.
Future<PaymentReceipt?> payByDuitNow(
  BuildContext context, {
  required WalletViewModel wallet,
  required int amountSen,
}) => _sheet(context, _QrPay(wallet: wallet, amountSen: amountSen));

/// Title, amount and the "Test mode" chip at the top of each sheet.
class _Top extends StatelessWidget {
  const _Top({required this.title, required this.amountSen, this.test = true});
  final String title;
  final int amountSen;
  final bool test;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (test)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '🧪 ${context.tr('Test mode')}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          context.tr('UTS Koperasi · SmartShop'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          formatRM(amountSen),
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// "Paid": a tick that draws itself, then the sheet closes.
class _Paid extends StatelessWidget {
  const _Paid({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      label: context.tr('Paid with {method}', {'method': label}),
      child: Column(
        children: [
          const AnimatedTick(size: 88),
          const SizedBox(height: 14),
          Text(
            context.tr('Paid'),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// A short red message under the field (declined, wrong code).
class _Problem extends StatelessWidget {
  const _Problem(this.text);
  final String? text;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 200),
    child: text == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
  );
}

/// Closes the sheet with [receipt] after the tick has played.
void _closeLater(State state, PaymentReceipt receipt) {
  HapticFeedback.mediumImpact();
  Future<void>.delayed(const Duration(milliseconds: 1300), () {
    if (state.mounted) Navigator.of(state.context).pop(receipt);
  });
}

// --------------------------------------------------------------- card

class _CardPay extends StatefulWidget {
  const _CardPay({
    required this.wallet,
    required this.card,
    required this.amountSen,
  });

  final WalletViewModel wallet;
  final SavedCard card;
  final int amountSen;

  @override
  State<_CardPay> createState() => _CardPayState();
}

class _CardPayState extends State<_CardPay> {
  bool _busy = false;
  String? _problem;
  CardCharge? _charge;
  PaymentReceipt? _paid;
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final charge = await widget.wallet.chargeCard(
        widget.card,
        widget.amountSen,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _charge = charge;
        _paid = charge.receipt;
      });
      if (charge.receipt != null) _closeLater(this, charge.receipt!);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = friendlyError(e);
        });
      }
    }
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final receipt = await widget.wallet.confirmCode(_charge!, _code.text);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _paid = receipt;
      });
      _closeLater(this, receipt);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = friendlyError(e);
          _code.clear();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final waitingForCode = _charge?.needsCode ?? false;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _paid != null
              ? Column(
                  key: const ValueKey('paid'),
                  children: [
                    _Top(
                      title: context.tr('Pay with card'),
                      amountSen: widget.amountSen,
                    ),
                    _Paid(label: _paid!.label),
                  ],
                )
              : waitingForCode
              ? Column(
                  key: const ValueKey('code'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Top(
                      title: context.tr('Verify with your bank'),
                      amountSen: widget.amountSen,
                    ),
                    Row(
                      children: [
                        const Icon(Icons.account_balance_rounded),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.tr('SmartShop Test Bank · 3-D Secure'),
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr(
                        'Enter the 6-digit code your bank sent to your phone '
                        'for {card}.',
                        {'card': widget.card.label},
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr('Test code: {code}', {'code': TestCards.code}),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    CodeBoxes(
                      controller: _code,
                      wrong: _problem != null,
                      onDone: (_) => _confirm(),
                    ),
                    const SizedBox(height: 12),
                    _Problem(_problem),
                    GradientButton(
                      label: context.tr('Confirm'),
                      busy: _busy,
                      onPressed: _confirm,
                    ),
                  ],
                )
              : Column(
                  key: const ValueKey('confirm'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Top(
                      title: context.tr('Pay with card'),
                      amountSen: widget.amountSen,
                    ),
                    Center(
                      child: SizedBox(
                        width: 240,
                        child: SavedCardView.of(widget.card),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _Problem(_problem),
                    GradientButton(
                      label: context.tr('Pay {amount}', {
                        'amount': formatRM(widget.amountSen),
                      }),
                      icon: Icons.lock_rounded,
                      busy: _busy,
                      onPressed: _pay,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Paid securely through the payment company. The app '
                        'never sees your full card number.',
                      ),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Six boxes for a code ("Confirmation" in banking apps): typing fills
/// them one by one; they turn red when the code was wrong.
class CodeBoxes extends StatefulWidget {
  const CodeBoxes({
    super.key,
    required this.controller,
    this.length = 6,
    this.wrong = false,
    this.obscure = false,
    this.onDone,
  });

  final TextEditingController controller;
  final int length;
  final bool wrong;
  final bool obscure;
  final ValueChanged<String>? onDone;

  @override
  State<CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<CodeBoxes> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    final text = widget.controller.text;
    if (text.length == widget.length) widget.onDone?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = widget.controller.text;
    return Semantics(
      textField: true,
      label: context.tr('Code'),
      child: Stack(
        children: [
          // The real (invisible) field under the boxes.
          Opacity(
            opacity: 0,
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              maxLength: widget.length,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ),
          GestureDetector(
            onTap: _focus.requestFocus,
            child: Row(
              children: [
                for (var i = 0; i < widget.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          width: i == text.length ? 2 : 1.2,
                          color: widget.wrong
                              ? AppColors.error
                              : i == text.length
                              ? scheme.primary
                              : scheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        i < text.length ? (widget.obscure ? '●' : text[i]) : '',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- e-wallet

class _EwalletPay extends StatefulWidget {
  const _EwalletPay({
    required this.wallet,
    required this.amountSen,
    this.topUp = false,
  });

  /// A wallet top-up, not a pre-order (the words say so).
  final bool topUp;
  final WalletViewModel wallet;
  final int amountSen;

  @override
  State<_EwalletPay> createState() => _EwalletPayState();
}

class _EwalletPayState extends State<_EwalletPay> {
  bool _approve = false;
  bool _busy = false;
  String? _problem;
  PaymentReceipt? _paid;
  final _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final receipt = await widget.wallet.payWithEwallet(
        widget.amountSen,
        _pin.text,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _paid = receipt;
      });
      _closeLater(this, receipt);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = friendlyError(e);
          _pin.clear();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = payStyleOf('ewallet');
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The e-wallet's own blue header.
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: style.colors),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(style.icon, color: Colors.white, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'TNG eWallet',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    context.tr('Test mode'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _Top(
              title: context.tr('Approve payment'),
              amountSen: widget.amountSen,
              test: false,
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _paid != null
                  ? _Paid(key: const ValueKey('paid'), label: _paid!.label)
                  : !_approve
                  ? Column(
                      key: const ValueKey('ask'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.topUp
                              ? context.tr(
                                  'Top up your SmartShop wallet with {amount}.',
                                  {'amount': formatRM(widget.amountSen)},
                                )
                              : context.tr(
                                  'UTS Koperasi asks you to pay {amount} for '
                                  'your pre-order.',
                                  {'amount': formatRM(widget.amountSen)},
                                ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        GradientButton(
                          label: context.tr('Approve'),
                          icon: Icons.verified_user_rounded,
                          onPressed: () => setState(() => _approve = true),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(context.tr('Cancel')),
                        ),
                      ],
                    )
                  : Column(
                      key: const ValueKey('pin'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.tr('Enter your 6-digit TNG eWallet PIN'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          context.tr('Test PIN: {pin}', {'pin': TestCards.pin}),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        CodeBoxes(
                          controller: _pin,
                          obscure: true,
                          wrong: _problem != null,
                          onDone: (_) => _send(),
                        ),
                        const SizedBox(height: 12),
                        _Problem(_problem),
                        GradientButton(
                          label: context.tr('Pay {amount}', {
                            'amount': formatRM(widget.amountSen),
                          }),
                          busy: _busy,
                          onPressed: _send,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- DuitNow QR

class _QrPay extends StatefulWidget {
  const _QrPay({required this.wallet, required this.amountSen});
  final WalletViewModel wallet;
  final int amountSen;

  @override
  State<_QrPay> createState() => _QrPayState();
}

class _QrPayState extends State<_QrPay> {
  static const _validFor = Duration(minutes: 5);
  late final String _qr = widget.wallet.duitNowQr(widget.amountSen);
  late final DateTime _until = DateTime.now().add(_validFor);
  Timer? _tick;
  bool _busy = false;
  PaymentReceipt? _paid;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (DateTime.now().isAfter(_until)) Navigator.pop(context);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _bankAppPaid() async {
    setState(() => _busy = true);
    final receipt = await widget.wallet.qrPaid(widget.amountSen);
    if (!mounted) return;
    _tick?.cancel();
    setState(() {
      _busy = false;
      _paid = receipt;
    });
    _closeLater(this, receipt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final left = _until.difference(DateTime.now());
    final seconds = math.max(0, left.inSeconds);
    final style = payStyleOf('qr');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Top(title: context.tr('Scan to pay'), amountSen: widget.amountSen),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _paid != null
                  ? _Paid(key: const ValueKey('paid'), label: _paid!.label)
                  : Column(
                      key: const ValueKey('qr'),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: style.colors[1],
                              width: 3,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'DuitNow QR',
                                style: TextStyle(
                                  color: style.colors.first,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                              QrImageView(
                                data: _qr,
                                size: 200,
                                backgroundColor: Colors.white,
                                semanticsLabel: context.tr(
                                  'DuitNow QR for {amount}',
                                  {'amount': formatRM(widget.amountSen)},
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.tr(
                            'Scan with your bank or e-wallet app and approve.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          context.tr('Valid for {time}', {
                            'time':
                                '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                          }),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        // Test mode: nothing can really be scanned and paid.
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _busy ? null : _bankAppPaid,
                          icon: const Icon(Icons.phonelink_ring_rounded),
                          label: Text(
                            context.tr('Test mode: pay from a bank app'),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
