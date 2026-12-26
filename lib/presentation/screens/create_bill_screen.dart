import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/amount_in_words.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/core/utils/date_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/repositories/bill_repository.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/state/bill_editor_controller.dart';
import 'package:dsk_bill_app/presentation/widgets/barcode_scanner_dialog.dart';
import 'package:dsk_bill_app/presentation/widgets/bill_item_row.dart';
import 'package:dsk_bill_app/presentation/widgets/product_form_dialog.dart';
import 'package:dsk_bill_app/presentation/widgets/signature_pad_dialog.dart';

/// Complete Cash Bill Creation & Editing screen supporting:
/// - Camera + USB/Bluetooth barcode scanning with automatic product lookup
/// - Manual product entry (Product Description, Warranty, QTY, Rate, Amount)
/// - Live tabular bill verification before PDF preview
/// - Auto Date & Day (preserved on editing old bills)
/// - Owner signature defaulting to Suresh Kumar.D
/// - Draft -> Preview -> Edit -> Save Final Bill -> Print workflow
class CreateBillScreen extends StatefulWidget {
  final Bill? existingBill;
  final bool treatAsNew;
  final ValueChanged<Bill> onBillSavedAndPreview;
  final ValueChanged<Bill> onBillSavedOnly;

  const CreateBillScreen({
    super.key,
    this.existingBill,
    this.treatAsNew = true,
    required this.onBillSavedAndPreview,
    required this.onBillSavedOnly,
  });

  @override
  State<CreateBillScreen> createState() => _CreateBillScreenState();
}

class _CreateBillScreenState extends State<CreateBillScreen> {
  final _formKey = GlobalKey<FormState>();
  late final BillEditorController _editor;
  late final TextEditingController _billNoCtrl;
  late final TextEditingController _custNameCtrl;
  late final TextEditingController _custAddrCtrl;
  late final TextEditingController _barcodeInputCtrl;
  bool _saving = false;
  bool _incrementDuplicate = true;

  @override
  void initState() {
    super.initState();
    _editor = BillEditorController();
    final appState = context.read<AppState>();

    if (widget.existingBill != null) {
      _editor.initFromBill(widget.existingBill!, asNew: widget.treatAsNew);
    } else {
      _editor.initNew(
        suggestedBillNumber: appState.suggestNextBillNumber(),
        settings: appState.settings,
      );
    }

    _billNoCtrl = TextEditingController(text: _editor.billNumber);
    _custNameCtrl = TextEditingController(text: _editor.customerName);
    _custAddrCtrl = TextEditingController(text: _editor.customerAddress);
    _barcodeInputCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _billNoCtrl.dispose();
    _custNameCtrl.dispose();
    _custAddrCtrl.dispose();
    _barcodeInputCtrl.dispose();
    _editor.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _editor.billDate,
      firstDate: DateTime(2015),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      final preservedTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _editor.billDate.hour,
        _editor.billDate.minute,
      );
      _editor.setBillDate(preservedTime);
    }
  }

  Future<void> _openCameraBarcodeScanner() async {
    final code = await BarcodeScannerDialog.show(context);
    if (code == null || code.trim().isEmpty || !mounted) return;
    await _handleBarcodeScanned(code.trim());
  }

  /// Handles any barcode coming from camera, USB scanner, or Bluetooth scanner.
  Future<void> _handleBarcodeScanned(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    final appState = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final found = await appState.findProductByBarcode(code);
    if (!mounted) return;

    if (found != null) {
      final incremented = _editor.addProduct(
        found,
        incrementIfDuplicate: _incrementDuplicate,
      );
      _barcodeInputCtrl.clear();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            incremented
                ? 'Increased QTY for "${found.description}"'
                : 'Added "${found.description}" (Rs. ${CurrencyFormatter.formatAmountOnly(found.rate)})',
          ),
        ),
      );
      return;
    }

    // New barcode — offer immediate registration & auto-add to bill.
    final register = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Barcode Detected'),
        content: Text(
          'Barcode "$code" is not saved in your product list yet.\n\n'
          'Would you like to register this product now so future scans auto-fill it?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(minimumSize: const Size(140, 44)),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.add_box_rounded),
            label: const Text('Register Product'),
          ),
        ],
      ),
    );

    if (register != true || !mounted) return;
    final created = await ProductFormDialog.show(
      context,
      initialBarcode: code,
      title: 'Register New Barcode Product',
    );
    if (created == null || !mounted) return;
    await appState.saveProduct(created);
    if (!mounted) return;
    _editor.addProduct(created, incrementIfDuplicate: _incrementDuplicate);
    _barcodeInputCtrl.clear();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Registered & added "${created.description}"'),
      ),
    );
  }

  Future<void> _captureSignature() async {
    final settings = context.read<AppState>().settings;
    final bytes = await SignaturePadDialog.show(
      context,
      ownerName: widget.existingBill?.ownerName ?? settings.ownerName,
      designation: widget.existingBill?.designation ?? settings.designation,
      companyName: widget.existingBill?.companyName ?? settings.companyName,
    );
    if (bytes != null) {
      _editor.setSignature(bytes);
    }
  }

  Future<void> _previewWithoutFinalizing() async {
    _editor.setBillNumber(_billNoCtrl.text);
    _editor.setCustomerName(_custNameCtrl.text);
    _editor.setCustomerAddress(_custAddrCtrl.text);

    final hasAnyItem = _editor.items.any((e) => e.hasContent);
    if (!hasAnyItem) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter or scan at least one product to preview.'),
        ),
      );
      return;
    }

    // Auto-save as draft first so nothing is lost before printing.
    await _save(isDraft: true, openPreview: true);
  }

  Future<void> _save({
    required bool isDraft,
    required bool openPreview,
  }) async {
    _editor.setBillNumber(_billNoCtrl.text);
    _editor.setCustomerName(_custNameCtrl.text);
    _editor.setCustomerAddress(_custAddrCtrl.text);

    if (!isDraft) {
      if (!(_formKey.currentState?.validate() ?? false)) return;
      final hasAnyItem = _editor.items.any((e) => e.hasContent);
      if (!hasAnyItem) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter or scan at least one product.'),
          ),
        );
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final appState = context.read<AppState>();
      final bill = _editor.buildBill(
        settings: appState.settings,
        isDraft: isDraft,
        originalBill: widget.treatAsNew ? null : widget.existingBill,
      );
      final saved = await appState.saveBill(
        bill,
        isNewBill: _editor.isNewBill,
      );

      // Update local editor state if user returned from preview after saving draft
      _editor.isNewBill = false;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isDraft
                ? 'Draft saved (${saved.billNumber}). Verify PDF before printing.'
                : 'Cash bill ${saved.billNumber} saved!',
          ),
        ),
      );

      if (openPreview) {
        widget.onBillSavedAndPreview(saved);
      } else {
        widget.onBillSavedOnly(saved);
      }
    } on DuplicateBillNumberException catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Duplicate Bill Number'),
          content: Text(e.toString()),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save bill: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppState>().settings;
    final isEditing = widget.existingBill != null && !widget.treatAsNew;
    final displayCompany =
        widget.existingBill?.companyName ?? settings.companyName;
    final displayOwner = widget.existingBill?.ownerName ?? settings.ownerName;
    final displayDesignation =
        widget.existingBill?.designation ?? settings.designation;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Cash Bill' : 'Create New Cash Bill'),
        actions: [
          TextButton.icon(
            onPressed: _saving
                ? null
                : () => _save(isDraft: true, openPreview: false),
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save Draft'),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _editor,
        builder: (context, _) {
          final sigBytes = _editor.signatureBytes;
          final filledItems = _editor.items.where((e) => e.hasContent).toList();
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Section 1: Bill Number, Date & Day
                const _SectionHeader(
                  icon: Icons.tag_rounded,
                  title: '1. Bill Information',
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 520;
                            final billNoField = TextFormField(
                              controller: _billNoCtrl,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.deepPink,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Bill Number',
                                hintText: 'DSK-001',
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty)
                                      ? 'Enter bill number'
                                      : null,
                            );

                            final dateField = InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _pickDate,
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Date & Day',
                                  suffixIcon: Icon(
                                    Icons.calendar_today_rounded,
                                    color: AppTheme.primaryPink,
                                  ),
                                ),
                                child: Text(
                                  '${DateFormatter.formatBillDate(_editor.billDate)} (${DateFormatter.formatDayName(_editor.billDate)})',
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textDark,
                                  ),
                                ),
                              ),
                            );

                            if (wide) {
                              return Row(
                                children: [
                                  Expanded(flex: 4, child: billNoField),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 6, child: dateField),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                billNoField,
                                const SizedBox(height: 12),
                                dateField,
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Section 2: Customer Details
                const _SectionHeader(
                  icon: Icons.person_outline_rounded,
                  title: '2. Customer Details',
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _custNameCtrl,
                          textCapitalization: TextCapitalization.words,
                          style: const TextStyle(fontSize: 17),
                          decoration: const InputDecoration(
                            labelText: 'Customer / Company Name *',
                            hintText: 'Enter customer name',
                            prefixIcon: Icon(Icons.person_rounded),
                          ),
                          validator: (val) =>
                              (val == null || val.trim().isEmpty)
                                  ? 'Please enter customer name'
                                  : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _custAddrCtrl,
                          maxLines: 3,
                          minLines: 2,
                          textCapitalization: TextCapitalization.sentences,
                          style: const TextStyle(fontSize: 16),
                          decoration: const InputDecoration(
                            labelText: 'Customer Address (Optional)',
                            hintText: 'Street, village / city, district',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Section 3: Barcode Scanner & Product Entry
                const _SectionHeader(
                  icon: Icons.qr_code_scanner_rounded,
                  title: '3. Scan Barcode or Add Products',
                ),
                const SizedBox(height: 10),
                Card(
                  color: AppTheme.blushBackground,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _openCameraBarcodeScanner,
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 26,
                          ),
                          label: const Text('SCAN PRODUCT BARCODE'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.brandBlack,
                            foregroundColor: AppTheme.brandGoldLight,
                            side: const BorderSide(
                              color: AppTheme.brandGold,
                              width: 1.6,
                            ),
                            minimumSize: const Size.fromHeight(54),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _barcodeInputCtrl,
                                textInputAction: TextInputAction.search,
                                decoration: const InputDecoration(
                                  labelText: 'USB / Bluetooth Scanner Input',
                                  hintText: 'Scan barcode & press Enter',
                                  prefixIcon: Icon(Icons.barcode_reader),
                                ),
                                onSubmitted: _handleBarcodeScanned,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 54,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.primaryPink,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () => _handleBarcodeScanned(
                                  _barcodeInputCtrl.text,
                                ),
                                child: const Text('Add'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => setState(
                            () => _incrementDuplicate = !_incrementDuplicate,
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: _incrementDuplicate,
                                activeColor: AppTheme.primaryPink,
                                onChanged: (v) => setState(
                                  () => _incrementDuplicate = v ?? true,
                                ),
                              ),
                              const Expanded(
                                child: Text(
                                  'Increase QTY if same barcode is scanned again',
                                  style: TextStyle(fontSize: 13.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Product Item Rows (Manual + Scanned together!)
                ...List.generate(_editor.items.length, (idx) {
                  final item = _editor.items[idx];
                  return BillItemRow(
                    key: ValueKey(item.id),
                    index: idx,
                    item: item,
                    canRemove: _editor.items.length > 1,
                    onDescriptionChanged: (v) =>
                        _editor.updateItemDescription(item.id, v),
                    onWarrantyChanged: (v) =>
                        _editor.updateItemWarranty(item.id, v),
                    onQuantityChanged: (v) =>
                        _editor.updateItemQuantity(item.id, v),
                    onRateChanged: (v) => _editor.updateItemRate(item.id, v),
                    onManualToggle: (v) =>
                        _editor.toggleManualAmount(item.id, v),
                    onManualAmountChanged: (v) =>
                        _editor.updateManualAmount(item.id, v),
                    onRemove: () => _editor.removeItemRow(item.id),
                  );
                }),
                OutlinedButton.icon(
                  onPressed: _editor.addItemRow,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 24),
                  label: const Text('Add Manual Product Row'),
                ),

                // Live Tabular Preview inside the Editor
                if (filledItems.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const _SectionHeader(
                    icon: Icons.table_chart_rounded,
                    title: 'Check Product Table',
                  ),
                  const SizedBox(height: 8),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor:
                            WidgetStateProperty.all(AppTheme.softPink),
                        columnSpacing: 16,
                        headingTextStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.deepPink,
                          fontSize: 13.5,
                        ),
                        columns: const [
                          DataColumn(label: Text('Sl. No.')),
                          DataColumn(label: Text('Product Description')),
                          DataColumn(label: Text('Warranty')),
                          DataColumn(label: Text('QTY')),
                          DataColumn(label: Text('Rate')),
                          DataColumn(label: Text('Amount')),
                        ],
                        rows: List.generate(filledItems.length, (i) {
                          final it = filledItems[i];
                          return DataRow(
                            cells: [
                              DataCell(Text('${i + 1}')),
                              DataCell(
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 200),
                                  child: Text(
                                    it.description.trim().isEmpty
                                        ? '-'
                                        : it.description.trim(),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  it.warranty.trim().isEmpty
                                      ? '-'
                                      : it.warranty.trim(),
                                ),
                              ),
                              DataCell(
                                Text(
                                  it.isManualAmount || it.quantity == null
                                      ? '-'
                                      : CurrencyFormatter.formatQuantity(
                                          it.quantity!,
                                        ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  it.isManualAmount || it.rate == null
                                      ? '-'
                                      : CurrencyFormatter.formatAmountOnly(
                                          it.rate!,
                                        ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  CurrencyFormatter.formatAmountOnly(it.amount),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.deepPink,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),

                // Grand Total & Words Box
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.softPink,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.primaryPink, width: 2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'GRAND TOTAL',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.deepPink,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            CurrencyFormatter.formatUi(_editor.grandTotal),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.deepPink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AmountInWords.convert(_editor.grandTotal),
                        style: const TextStyle(
                          fontSize: 14,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Section 4: Owner Digital Signature (Always shows Suresh Kumar.D by default!)
                const _SectionHeader(
                  icon: Icons.draw_rounded,
                  title: '4. Owner Signature',
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          displayCompany,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.deepPink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          height: 108,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.borderPink,
                              width: 1.4,
                            ),
                          ),
                          child: sigBytes != null
                              ? Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Image.memory(
                                    sigBytes,
                                    fit: BoxFit.contain,
                                  ),
                                )
                              : Center(
                                  child: Text(
                                    displayOwner.split(' ').take(2).join(' '),
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      fontStyle: FontStyle.italic,
                                      color: Color(0xFF1A237E),
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          displayOwner,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                        Text(
                          displayDesignation,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryPink,
                          ),
                        ),
                        const Text(
                          AppDefaults.signatureLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _captureSignature,
                                icon: const Icon(Icons.draw_rounded),
                                label: Text(
                                  sigBytes == null
                                      ? 'Add Signature'
                                      : 'Edit Signature',
                                ),
                              ),
                            ),
                            if (sigBytes != null) ...[
                              const SizedBox(width: 10),
                              OutlinedButton.icon(
                                onPressed: () => _editor.setSignature(null),
                                icon: const Icon(
                                  Icons.clear_rounded,
                                  color: AppTheme.dangerRed,
                                ),
                                label: const Text(
                                  'Clear',
                                  style: TextStyle(color: AppTheme.dangerRed),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: AppTheme.dangerRed,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Preview-before-Printing Actions
                ElevatedButton.icon(
                  onPressed: _saving ? null : _previewWithoutFinalizing,
                  icon: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.preview_rounded, size: 26),
                  label: const Text('PREVIEW BILL (SAVE DRAFT)'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(58),
                    textStyle: const TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _save(isDraft: false, openPreview: true),
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        label: const Text('Save & PDF'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _save(isDraft: false, openPreview: false),
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Save Bill'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primaryPink, size: 24),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.deepPink,
          ),
        ),
      ],
    );
  }
}
