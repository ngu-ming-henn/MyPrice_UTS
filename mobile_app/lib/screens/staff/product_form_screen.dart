import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/codes.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/campus_calendar.dart';
import '../../models/product_photo.dart';
import '../../viewmodels/staff/product_form_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/cutout_image.dart';
import '../../widgets/motion.dart';
import '../../widgets/product_sides_viewer.dart';
import '../common/scanner_page.dart';

/// Add a product or edit one ([ProductFormViewModel]). Stock is not edited
/// here: use Stock In / Out.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.titleHero, this.name});

  /// What flies into the title: the product's name from the list, or the
  /// "Add product" quick action's label.
  final Object? titleHero;

  /// The product's name, known from the list (shown at once).
  final String? name;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _ingredients = TextEditingController();
  final _tags = TextEditingController();
  final _price = TextEditingController();
  final _cost = TextEditingController();
  final _saveFoodPrice = TextEditingController();
  final _threshold = TextEditingController(
    text: '${AppRules.defaultLowStockThreshold}',
  );
  final _imageUrl = TextEditingController();
  final _openingStock = TextEditingController(text: '0');

  ProductFormViewModel get _vm => context.read<ProductFormViewModel>();

  @override
  void initState() {
    super.initState();
    final vm = _vm;
    _code.text = vm.initialCode;
    if (!vm.isNew) {
      _loadExisting();
    } else if (vm.wantsGeneratedCode) {
      _generateCode();
    }
  }

  @override
  void dispose() {
    for (final c in [
      _code,
      _name,
      _description,
      _ingredients,
      _tags,
      _price,
      _cost,
      _saveFoodPrice,
      _threshold,
      _imageUrl,
      _openingStock,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExisting() async {
    try {
      final p = await _vm.loadExisting();
      if (!mounted) return;
      if (p == null) {
        showSnack(context, context.tr('Product not found.'));
        context.pop();
        return;
      }
      _code.text = p.barcode;
      _name.text = p.name;
      _description.text = p.description ?? '';
      _ingredients.text = p.ingredients ?? '';
      _tags.text = p.tags.join(', ');
      _price.text = senToInput(p.priceSen);
      final cost = _vm.originalCostSen;
      _cost.text = cost == null ? '' : senToInput(cost);
      _saveFoodPrice.text = p.saveFoodPriceSen == null
          ? ''
          : senToInput(p.saveFoodPriceSen!);
      _threshold.text = '${p.lowStockThreshold}';
      _imageUrl.text = p.imageUrl ?? '';
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _generateCode() async {
    try {
      final code = await _vm.generateCode();
      if (mounted) _code.text = code;
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _scanBarcode() async {
    final code = await scanCode(
      context,
      title: context.tr('Scan product barcode'),
    );
    if (code != null && mounted) {
      _code.text = code;
      _vm.usedScannedCode();
    }
  }

  Future<void> _readExpiry() async {
    try {
      final date = await _vm.readExpiryDate();
      if (!mounted) return;
      if (date == null) {
        showSnack(
          context,
          context.tr('Date not found, please pick it manually'),
        );
      } else {
        showSnack(
          context,
          context.tr('Read {date}. Please check it.', {
            'date': formatDate(date),
          }),
        );
      }
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          context.tr(
            'Could not read the photo. Please pick the date manually.',
          ),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _vm.expiryDate ?? now.add(const Duration(days: 7)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
      helpText: context.tr('Expiry date'),
    );
    if (picked != null) _vm.setExpiry(picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final vm = _vm;
    try {
      final product = await vm.save(
        code: _code.text,
        name: _name.text,
        description: _description.text,
        ingredients: _ingredients.text,
        tags: _tags.text,
        priceSen: parseRMToSen(_price.text)!,
        costPriceSen: _cost.text.trim().isEmpty
            ? null
            : parseRMToSen(_cost.text),
        saveFoodPriceSen: _saveFoodPrice.text.trim().isEmpty
            ? null
            : parseRMToSen(_saveFoodPrice.text),
        lowStockThreshold: int.parse(_threshold.text),
        openingStock: vm.isNew ? int.parse(_openingStock.text) : 0,
        imageUrl: _imageUrl.text,
      );
      if (!mounted) return;
      showSnack(
        context,
        context.tr(vm.isNew ? '{name} added' : '{name} saved', {
          'name': product.name,
        }),
        action: product.hasShortCode
            ? SnackBarAction(
                label: context.tr('QR label'),
                onPressed: () => context.push(
                  '/staff/label/${Uri.encodeComponent(product.barcode)}',
                ),
              )
            : null,
      );
      context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete() async {
    final name = _name.text.trim();
    final ok = await confirm(
      context,
      title: context.tr('Delete {name}?', {'name': name}),
      message: context.tr(
        'It is removed for good, with its photos and cost price. Past orders '
        'and receipts keep their copy. To hide it for a while, use Disable '
        'instead.',
      ),
      confirmLabel: context.tr('Delete'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await _vm.delete();
      if (!mounted) return;
      showSnack(context, context.tr('{name} deleted', {'name': name}));
      context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// "Profit RM 0.60 per item (32%)" under the prices.
  String _profitHint(BuildContext context) {
    final price = parseRMToSen(_price.text);
    final cost = parseRMToSen(_cost.text);
    if (price == null || price <= 0 || cost == null) {
      return context.tr(
        'Cost price: what you pay the supplier. Only staff can see it.',
      );
    }
    return context.tr('Profit {profit} per item ({pct}%)', {
      'profit': formatRM(price - cost),
      'pct': ((price - cost) * 100 / price).round(),
    });
  }

  String? _validatePrice(String? v) {
    final sen = parseRMToSen(v ?? '');
    if (sen == null || sen <= 0) return context.tr('Enter a price, e.g. 18.50');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<ProductFormViewModel>();
    final isNew = vm.isNew;
    final titleStyle = theme.appBarTheme.titleTextStyle;
    final name = isNew ? null : widget.name ?? vm.original?.name;
    return Scaffold(
      appBar: AppBar(
        // Editing: "Edit product" small, the product's name under it.
        title: name == null
            ? TitleHero(
                tag: widget.titleHero,
                child: Text(
                  context.tr(isNew ? 'Add product' : 'Edit product'),
                  style: titleStyle,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('Edit product'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: (titleStyle?.color ?? theme.colorScheme.onSurface)
                          .withValues(alpha: 0.7),
                    ),
                  ),
                  TitleHero(
                    tag: widget.titleHero,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                  ),
                ],
              ),
      ),
      body: vm.loading
          ? const LoadingView()
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _code,
                    enabled: isNew,
                    decoration: InputDecoration(
                      labelText: context.tr('Barcode / code'),
                      prefixIcon: const Icon(Icons.qr_code),
                      suffixIcon: isNew
                          ? IconButton(
                              tooltip: context.tr('Scan barcode'),
                              icon: const Icon(Icons.qr_code_scanner),
                              onPressed: _scanBarcode,
                            )
                          : null,
                    ),
                    validator: (v) => isValidProductCode(v?.trim() ?? '')
                        ? null
                        : context.tr('Scan or type a barcode (no "/")'),
                  ),
                  if (isNew)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _generateCode,
                        icon: const Icon(Icons.auto_fix_high),
                        label: Text(
                          context.tr('No barcode? Generate an SK- code'),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: context.tr('Product name'),
                    ),
                    validator: (v) => (v?.trim().isEmpty ?? true)
                        ? context.tr('Enter a name')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _description,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 300,
                    decoration: InputDecoration(
                      labelText: context.tr('Description (optional)'),
                      hintText: context.tr('e.g. flavour, size, how to use it'),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // The AI Budget Planner reads these for "no spicy",
                  // "no peanuts" ...
                  TextFormField(
                    controller: _ingredients,
                    minLines: 2,
                    maxLines: 6,
                    maxLength: 600,
                    decoration: InputDecoration(
                      labelText: context.tr('Ingredients (optional)'),
                      hintText: context.tr(
                        'Copy from the pack, e.g. wheat flour, palm oil, chilli',
                      ),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Teaches the AI Budget Planner and search new words.
                  TextFormField(
                    controller: _tags,
                    decoration: InputDecoration(
                      labelText: context.tr('Tags (optional)'),
                      hintText: context.tr('e.g. energy, exam, sarapan'),
                      helperText: context.tr(
                        'Words students might type, separated by commas. '
                        'The AI Budget Planner and search use them.',
                      ),
                      helperMaxLines: 2,
                      prefixIcon: const Icon(Icons.sell_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: vm.category,
                    decoration: InputDecoration(
                      labelText: context.tr('Category'),
                    ),
                    items: [
                      for (final c in productCategories)
                        DropdownMenuItem(value: c, child: Text(context.tr(c))),
                    ],
                    onChanged: (v) => vm.setCategory(v!),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _price,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: context.tr('Price'),
                            prefixText: 'RM ',
                          ),
                          validator: _validatePrice,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _cost,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: context.tr('Cost price'),
                            prefixText: 'RM ',
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            final sen = parseRMToSen(v);
                            return sen == null || sen <= 0
                                ? context.tr('Enter a price or leave empty')
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  // Live profit per item as the prices are typed.
                  ListenableBuilder(
                    listenable: Listenable.merge([_price, _cost]),
                    builder: (context, _) => Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                      child: Text(
                        _profitHint(context),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _threshold,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: context.tr('Low-stock alert at'),
                    ),
                    validator: (v) => int.tryParse(v ?? '') == null
                        ? context.tr('Enter a number')
                        : null,
                  ),
                  if (isNew) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _openingStock,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: context.tr('Opening stock'),
                        helperText: context.tr('Logged as a stock-in movement'),
                      ),
                      validator: (v) => int.tryParse(v ?? '') == null
                          ? context.tr('Enter a number')
                          : null,
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _saveFoodPrice,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: context.tr('Deal price (optional)'),
                        prefixText: 'RM ',
                        helperText: context.tr('Leave empty for no deal'),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final sen = parseRMToSen(v);
                        final price = parseRMToSen(_price.text);
                        if (sen == null || sen <= 0) {
                          return context.tr('Enter a price or leave empty');
                        }
                        if (price != null && sen >= price) {
                          return context.tr(
                            'Must be lower than the normal price',
                          );
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    // A deal for an occasion turns itself on and off.
                    DropdownButtonFormField<String?>(
                      initialValue: vm.dealOccasion,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('Deal runs'),
                        prefixIcon: const Icon(Icons.event_available_outlined),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(context.tr('Always (until removed)')),
                        ),
                        for (final o in Occasion.values)
                          if (windowOf(o, DateTime.now()) case final w?)
                            DropdownMenuItem(
                              value: o.id,
                              child: Text(
                                '${o.emoji} ${context.tr(o.label)} '
                                '(${formatDayRange(w.start, w.end)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                      ],
                      onChanged: vm.setDealOccasion,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                        'Stock: {count} (change it on the Stock screen)',
                        {'count': vm.original?.stock ?? 0},
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  const _ProductPhotos(),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _imageUrl,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: context.tr('Image URL (optional)'),
                      prefixIcon: Icon(Icons.image_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.event_outlined),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  vm.expiryDate == null
                                      ? context.tr(
                                          'Expiry date: none (non-food)',
                                        )
                                      : context.tr('Expiry date: {date}', {
                                          'date': formatDate(vm.expiryDate!),
                                        }),
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              if (vm.expiryDate != null)
                                IconButton(
                                  tooltip: context.tr('Clear date'),
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => vm.setExpiry(null),
                                ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                icon: const Icon(Icons.document_scanner),
                                label: Text(context.tr('📷 Read expiry date')),
                                onPressed: _readExpiry,
                              ),
                              TextButton.icon(
                                icon: const Icon(Icons.calendar_month),
                                label: Text(context.tr('Pick date')),
                                onPressed: _pickDate,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isNew)
                    SwitchListTile(
                      value: vm.isActive,
                      onChanged: vm.setActive,
                      title: Text(context.tr('Sold in the app')),
                      subtitle: Text(
                        context.tr('Turn off to hide it from students'),
                      ),
                      activeThumbColor: context.brand,
                    ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: vm.busy ? null : _save,
                    icon: const Icon(Icons.save),
                    label: Text(
                      context.tr(isNew ? 'Add product' : 'Save changes'),
                    ),
                  ),
                  if (!isNew) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: vm.busy ? null : _delete,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(context.tr('Delete product')),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

/// ✨ The owner's photos: the front (needed) and, if wanted, the other
/// sides. The AI removes the background; with 2 or more sides students can
/// turn the product on its page.
class _ProductPhotos extends StatelessWidget {
  const _ProductPhotos();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, size: 20, color: context.brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('Product photos (AI cut-out)'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Snap the front, then more sides if you like. The AI removes '
                'the background. With 2 or more sides, students can turn the '
                'product.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final side in productSides)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _PhotoSlot(side: side),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({required this.side});
  final String side;

  Future<void> _choose(BuildContext context) async {
    final vm = context.read<ProductFormViewModel>();
    final hasPhoto = vm.sides.containsKey(side);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // How to get a clean cut-out.
            ListTile(
              leading: Icon(Icons.lightbulb_outline, color: context.brand),
              title: Text(
                context.tr(
                  'Tip: good light, a plain background, and the product '
                  'filling most of the photo.',
                ),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(context.tr('Take a photo')),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(context.tr('Choose from gallery')),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: context.colors.error,
                ),
                title: Text(
                  context.tr(
                    side == 'front' ? 'Remove all photos' : 'Remove this photo',
                  ),
                ),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'remove') {
      vm.removeSide(side);
      return;
    }
    try {
      final cut = await vm.snapSide(side, camera: choice == 'camera');
      if (cut == null || !context.mounted) return;
      showSnack(
        context,
        context.tr(
          !cut.aiReady
              ? 'The AI is getting ready (first time only, needs internet). The whole photo is used for now.'
              : !cut.foundProduct
              ? 'The AI could not find the product, so the whole photo is used. Try a plain background.'
              : 'Background removed ✨',
        ),
      );
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProductFormViewModel>();
    final photo = vm.sides[side];
    final busy = vm.cuttingSide == side;
    final enabled = vm.canSnap(side) && vm.cuttingSide == null;
    final label = productSideLabel(context, side);
    return Semantics(
      button: true,
      enabled: enabled,
      label: context.tr(
        photo == null ? 'Add {side} photo' : 'Change {side} photo',
        {'side': label},
      ),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? () => _choose(context) : null,
        child: Opacity(
          opacity: enabled || photo != null ? 1 : 0.45,
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: context.colors.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: photo == null
                          ? context.colors.outlineVariant
                          : context.brand,
                    ),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: busy
                      ? const Center(child: CircularProgressIndicator())
                      : photo == null
                      ? Icon(Icons.add_a_photo_outlined, color: context.brand)
                      : Image(
                          image: CutoutImage(
                            photo,
                            cacheKey: vm.photoKey(side),
                          ),
                          fit: BoxFit.contain,
                        ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                side == 'front' ? '$label *' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
