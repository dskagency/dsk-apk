import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:dsk_bill_app/services/qr_product_parser.dart';

/// Complete GST Cash Bill Editor with:
/// - Mandatory Customer Name & Phone Number (optional Address)
/// - Separate Barcode Scanner & QR Code Scanner + external USB/BT input
/// - Configurable GST % per product, Tax Inclusive/Exclusive, Intra/Inter-State
/// - Live 7-column Product Table & GST SUMMARY table
/// - Payment details (Cash/UPI/Card/Other, Round-off, Amount Received, Change/Balance)
/// - Owner signature defaulting to Suresh Kumar.D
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
  late final TextEditingController _custPhoneCtrl;
  late final TextEditingController _custAddrCtrl;
  late final TextEditingController _barcodeInputCtrl;
  late final TextEditingController _receivedCtrl;
  late final TextEditingController _roundOffCtrl;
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
    _custPhoneCtrl = TextEditingController(text: _editor.customerPhone);
    _custAddrCtrl = TextEditingController(text: _editor.customerAddress);
    _barcodeInputCtrl = TextEditingController();
    _receivedCtrl = TextEditingController(
      text: _editor.amountReceived == null
          ? ''
          : _editor.amountReceived!.toStringAsFixed(2),
    );
    _roundOffCtrl = TextEditingController(
      text: _editor.roundOff == 0.0 ? '' : _editor.roundOff.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _billNoCtrl.dispose();
    _custNameCtrl.dispose();
    _custPhoneCtrl.dispose();
    _custAddrCtrl.dispose();
    _barcodeInputCtrl.dispose();
    _receivedCtrl.dispose();
    _roundOffCtrl.dispose();
    _editor.dispose();
    super.dispose();
  }

  String? _validatePhone(String? raw) {
    final val = (raw ?? '').trim();
    if (val.isEmpty) return 'Please enter customer phone number';
    final digits = val.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 15) {
      return 'Enter a valid 10-digit mobile / phone number';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _editor.billDate,
      firstDate: DateTime(2015),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      _editor.setBillDate(
        DateTime(
          picked.year,
          picked.month,
          picked.day,
          _editor.billDate.hour,
          _editor.billDate.minute,
        ),
      );
    }
  }

  Future<void> _openScanner(ScanMode mode) async {
    final raw = await BarcodeScannerDialog.show(context, mode: mode);
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    if (mode == ScanMode.qr) {
      await _handleQrScanned(raw.trim());
    } else {
      await _handleBarcodeScanned(raw.trim());
    }
  }

  Future<void> _handleBarcodeScanned(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    final appState = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final found = await appState.findProductByCode(code);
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
                : 'Added "${found.description}" (Rs.${CurrencyFormatter.formatAmountOnly(found.rate)})',
          ),
        ),
      );
      return;
    }

    final register = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Barcode Not Registered'),
        content: Text(
          'Barcode "$code" is not in your product database yet.\n\n'
          'Register it once now so every future scan auto-fills all product details, warranty, rate & GST %?',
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
      SnackBar(content: Text('Registered & added "${created.description}"')),
    );
  }

  Future<void> _handleQrScanned(String raw) async {
    final appState = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final parsed = QrProductParser.parse(raw);

    // 1. Check local database first if QR contains any identifier.
    if (parsed.identifier != null && parsed.identifier!.isNotEmpty) {
      final found = await appState.findProductByCode(parsed.identifier!);
      if (!mounted) return;
      if (found != null) {
        final incremented = _editor.addProduct(
          found,
          incrementIfDuplicate: _incrementDuplicate,
        );
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              incremented
                  ? 'QR matched: increased QTY for "${found.description}"'
                  : 'QR matched & added "${found.description}"',
            ),
          ),
        );
        return;
      }
    }

    // 2. If QR itself carried structured product data, pre-fill ProductFormDialog
    //    so owner verifies & saves permanently without fake details.
    if (parsed.hasStructuredProductData) {
      final created = await ProductFormDialog.show(
        context,
        initialQrCode: parsed.identifier,
        initialDescription: parsed.description,
        initialWarranty: parsed.warranty,
        initialHsn: parsed.hsnCode,
        initialRate: parsed.rate,
        initialGstPercent: parsed.gstPercent,
        title: 'Save QR Product (${parsed.formatLabel})',
      );
      if (created == null || !mounted) return;
      await appState.saveProduct(created);
      if (!mounted) return;
      _editor.addProduct(created, incrementIfDuplicate: _incrementDuplicate);
      messenger.showSnackBar(
        SnackBar(content: Text('Saved QR product "${created.description}"')),
      );
      return;
    }

    // 3. Unrelated or unknown QR content — show decoded text cleanly and do NOT
    //    stuff random text into the Barcode field with empty fields!
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('QR Decoded (${parsed.formatLabel})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'No saved product matched this QR code, and it does not include structured product details:',
              style: TextStyle(fontSize: 14, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.blushBackground,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderPink),
              ),
              child: SelectableText(
                parsed.rawValue,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('close'),
            child: const Text('Close'),
          ),
          if (parsed.identifier != null)
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(140, 44)),
              onPressed: () => Navigator.of(ctx).pop('register'),
              child: const Text('Link to Product'),
            ),
        ],
      ),
    );

    if (action == 'register' && parsed.identifier != null && mounted) {
      final created = await ProductFormDialog.show(
        context,
        initialQrCode: parsed.identifier,
        title: 'Register Product for QR ID',
      );
      if (created == null || !mounted) return;
      await appState.saveProduct(created);
      if (!mounted) return;
      _editor.addProduct(created, incrementIfDuplicate: _incrementDuplicate);
      messenger.showSnackBar(
        SnackBar(content: Text('Linked & added "${created.description}"')),
      );
    }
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

  void _syncControllersToEditor() {
    _editor.setBillNumber(_billNoCtrl.text);
    _editor.setCustomerName(_custNameCtrl.text);
    _editor.setCustomerPhone(_custPhoneCtrl.text);
    _editor.setCustomerAddress(_custAddrCtrl.text);
  }

  Future<void> _previewAsDraft() async {
    _syncControllersToEditor();
    final hasAnyItem = _editor.items.any((e) => e.hasContent);
    if (!hasAnyItem) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter or scan at least one product to preview.'),
        ),
      );
      return;
    }
    await _save(isDraft: true, openPreview: true);
  }

  Future<void> _save({
    required bool isDraft,
    required bool openPreview,
  }) async {
    _syncControllersToEditor();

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
      _editor.isNewBill = false;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isDraft
                ? 'Draft saved (${saved.billNumber}). Verify PDF before printing.'
                : 'Bill ${saved.billNumber} saved!',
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
    final moneyFilter =
        FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'));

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
          final summary = _editor.gstSummary;

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1. Bill Info & GST Mode
                const _SectionHeader(
                  icon: Icons.tag_rounded,
                  title: '1. Bill Information & GST Mode',
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 520;
                            final billNoField = TextFormField(
                              controller: _billNoCtrl,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.deepPink,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Bill Number',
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
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            );
                            if (wide) {
                              return Row(
                                children: [
                                  Expanded(flex: 4, child: billNoField),
                                  const SizedBox(width: 10),
                                  Expanded(flex: 6, child: dateField),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                billNoField,
                                const SizedBox(height: 10),
                                dateField,
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(
                                'Tax Inclusive (incl. GST)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _editor.isTaxInclusive
                                      ? Colors.white
                                      : AppTheme.deepPink,
                                ),
                              ),
                              selected: _editor.isTaxInclusive,
                              selectedColor: AppTheme.primaryPink,
                              onSelected: (_) => _editor.setTaxInclusive(true),
                            ),
                            ChoiceChip(
                              label: Text(
                                'Tax Exclusive (+ GST)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: !_editor.isTaxInclusive
                                      ? Colors.white
                                      : AppTheme.deepPink,
                                ),
                              ),
                              selected: !_editor.isTaxInclusive,
                              selectedColor: AppTheme.primaryPink,
                              onSelected: (_) => _editor.setTaxInclusive(false),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(
                                'Intra-State (CGST + SGST)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: !_editor.isInterState
                                      ? Colors.white
                                      : AppTheme.deepPink,
                                ),
                              ),
                              selected: !_editor.isInterState,
                              selectedColor: AppTheme.deepPink,
                              onSelected: (_) => _editor.setInterState(false),
                            ),
                            ChoiceChip(
                              label: Text(
                                'Inter-State (IGST)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _editor.isInterState
                                      ? Colors.white
                                      : AppTheme.deepPink,
                                ),
                              ),
                              selected: _editor.isInterState,
                              selectedColor: AppTheme.deepPink,
                              onSelected: (_) => _editor.setInterState(true),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // 2. Customer Details (Name & Phone MANDATORY, Address Optional)
                const _SectionHeader(
                  icon: Icons.person_outline_rounded,
                  title: '2. Customer Details',
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _custNameCtrl,
                          textCapitalization: TextCapitalization.words,
                          style: const TextStyle(fontSize: 16.5),
                          decoration: const InputDecoration(
                            labelText: 'Customer Name *',
                            hintText: 'Required',
                            prefixIcon: Icon(Icons.person_rounded),
                          ),
                          validator: (val) =>
                              (val == null || val.trim().isEmpty)
                                  ? 'Customer name is required'
                                  : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _custPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(fontSize: 16.5),
                          decoration: const InputDecoration(
                            labelText: 'Customer Phone Number *',
                            hintText: '10-digit mobile number (required)',
                            prefixIcon: Icon(Icons.phone_rounded),
                          ),
                          validator: _validatePhone,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _custAddrCtrl,
                          maxLines: 2,
                          minLines: 1,
                          textCapitalization: TextCapitalization.sentences,
                          style: const TextStyle(fontSize: 15.5),
                          decoration: const InputDecoration(
                            labelText: 'Customer Address (Optional)',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // 3. Barcode & QR Scanner Bar
                const _SectionHeader(
                  icon: Icons.qr_code_scanner_rounded,
                  title: '3. Scan Barcode / QR or Add Products',
                ),
                const SizedBox(height: 8),
                Card(
                  color: AppTheme.blushBackground,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _openScanner(ScanMode.barcode),
                                icon: const Icon(Icons.qr_code_scanner_rounded),
                                label: const Text('Scan Barcode'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.brandBlack,
                                  foregroundColor: AppTheme.brandGoldLight,
                                  side: const BorderSide(
                                    color: AppTheme.brandGold,
                                    width: 1.5,
                                  ),
                                  minimumSize: const Size.fromHeight(50),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _openScanner(ScanMode.qr),
                                icon: const Icon(Icons.qr_code_2_rounded),
                                label: const Text('Scan QR Code'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryPink,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(50),
                                ),
                              ),
                            ),
                          ],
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
                                  hintText: 'Scan code & press Enter',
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
                                  backgroundColor: AppTheme.deepPink,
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
                                  'Increase QTY if same barcode/QR is scanned again',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Product rows
                ...List.generate(_editor.items.length, (idx) {
                  final item = _editor.items[idx];
                  return BillItemRow(
                    key: ValueKey(item.id),
                    index: idx,
                    item: item,
                    canRemove: _editor.items.length > 1,
                    isTaxInclusive: _editor.isTaxInclusive,
                    isInterState: _editor.isInterState,
                    onDescriptionChanged: (v) =>
                        _editor.updateItemDescription(item.id, v),
                    onWarrantyChanged: (v) =>
                        _editor.updateItemWarranty(item.id, v),
                    onHsnChanged: (v) => _editor.updateItemHsn(item.id, v),
                    onQuantityChanged: (v) =>
                        _editor.updateItemQuantity(item.id, v),
                    onRateChanged: (v) => _editor.updateItemRate(item.id, v),
                    onGstPercentChanged: (v) =>
                        _editor.updateItemGstPercent(item.id, v),
                    onGstClassificationChanged: (v) =>
                        _editor.updateItemGstClassification(item.id, v),
                    onManualToggle: (v) =>
                        _editor.toggleManualAmount(item.id, v),
                    onManualAmountChanged: (v) =>
                        _editor.updateManualAmount(item.id, v),
                    onRemove: () => _editor.removeItemRow(item.id),
                  );
                }),
                OutlinedButton.icon(
                  onPressed: _editor.addItemRow,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
                  label: const Text('Add Manual Product Row'),
                ),

                // Live GST Summary Table
                if (filledItems.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const _SectionHeader(
                    icon: Icons.receipt_rounded,
                    title: 'GST Summary',
                  ),
                  const SizedBox(height: 8),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor:
                            WidgetStateProperty.all(AppTheme.softPink),
                        columnSpacing: 14,
                        headingTextStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.deepPink,
                          fontSize: 12.5,
                        ),
                        columns: const [
                          DataColumn(label: Text('TAX %')),
                          DataColumn(label: Text('Taxable')),
                          DataColumn(label: Text('CGST')),
                          DataColumn(label: Text('SGST')),
                          DataColumn(label: Text('IGST')),
                          DataColumn(label: Text('Total')),
                        ],
                        rows: [
                          ...summary.rows.map(
                            (r) => DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    r.rateLabel,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    CurrencyFormatter.formatAmountOnly(
                                      r.taxableValue,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    CurrencyFormatter.formatAmountOnly(r.cgst),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    CurrencyFormatter.formatAmountOnly(r.sgst),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    CurrencyFormatter.formatAmountOnly(r.igst),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    CurrencyFormatter.formatAmountOnly(
                                      r.totalAmount,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataRow(
                            color: WidgetStateProperty.all(
                              AppTheme.blushBackground,
                            ),
                            cells: [
                              const DataCell(
                                Text(
                                  'TOTAL',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.deepPink,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  CurrencyFormatter.formatAmountOnly(
                                    summary.total.taxableValue,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  CurrencyFormatter.formatAmountOnly(
                                    summary.total.cgst,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  CurrencyFormatter.formatAmountOnly(
                                    summary.total.sgst,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  CurrencyFormatter.formatAmountOnly(
                                    summary.total.igst,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  CurrencyFormatter.formatAmountOnly(
                                    summary.total.totalAmount,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.deepPink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // Grand Total & Words
                Container(
                  padding: const EdgeInsets.all(16),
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
                              fontSize: 17.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.deepPink,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            CurrencyFormatter.formatUi(_editor.payableTotal),
                            style: const TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.deepPink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AmountInWords.convert(_editor.payableTotal),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 4. Payment Details
                const _SectionHeader(
                  icon: Icons.payments_outlined,
                  title: '4. Payment Details',
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: ['Cash', 'UPI', 'Card', 'Other']
                              .map(
                                (m) => ChoiceChip(
                                  label: Text(
                                    m,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _editor.paymentMethod == m
                                          ? Colors.white
                                          : AppTheme.deepPink,
                                    ),
                                  ),
                                  selected: _editor.paymentMethod == m,
                                  selectedColor: AppTheme.primaryPink,
                                  onSelected: (_) =>
                                      _editor.setPaymentMethod(m),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: TextField(
                                controller: _receivedCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^\d*\.?\d{0,2}'),
                                  ),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Amount Received (Rs.)',
                                  prefixText: 'Rs. ',
                                ),
                                onChanged: _editor.setAmountReceived,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 4,
                              child: TextField(
                                controller: _roundOffCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                inputFormatters: [moneyFilter],
                                decoration: const InputDecoration(
                                  labelText: 'Round-off',
                                  hintText: '0.00',
                                ),
                                onChanged: _editor.setRoundOff,
                              ),
                            ),
                          ],
                        ),
                        if (_editor.amountReceived != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _editor.changeToReturn > 0
                                ? 'Change to Return: ${CurrencyFormatter.formatUi(_editor.changeToReturn)}'
                                : (_editor.balanceDue > 0
                                    ? 'Balance Due: ${CurrencyFormatter.formatUi(_editor.balanceDue)}'
                                    : 'Paid in Full'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _editor.balanceDue > 0
                                  ? AppTheme.dangerRed
                                  : AppTheme.successGreen,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // 5. Owner Signature (defaults to Suresh Kumar.D)
                const _SectionHeader(
                  icon: Icons.draw_rounded,
                  title: '5. Owner Signature',
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Text(
                          displayCompany,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.deepPink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 100,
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
                                      fontSize: 25,
                                      fontWeight: FontWeight.w700,
                                      fontStyle: FontStyle.italic,
                                      color: Color(0xFF1A237E),
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          displayOwner,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          displayDesignation,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryPink,
                          ),
                        ),
                        const Text(
                          AppDefaults.signatureLabel,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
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
                              const SizedBox(width: 8),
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
                const SizedBox(height: 20),

                ElevatedButton.icon(
                  onPressed: _saving ? null : _previewAsDraft,
                  icon: const Icon(Icons.preview_rounded, size: 24),
                  label: const Text('PREVIEW BILL (SAVE DRAFT)'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    textStyle: const TextStyle(
                      fontSize: 17,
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
        Icon(icon, color: AppTheme.primaryPink, size: 23),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.deepPink,
            ),
          ),
        ),
      ],
    );
  }
}
