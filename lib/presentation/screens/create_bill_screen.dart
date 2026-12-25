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
import 'package:dsk_bill_app/presentation/widgets/bill_item_row.dart';
import 'package:dsk_bill_app/presentation/widgets/signature_pad_dialog.dart';

/// Easy, large-button Cash Bill Creation & Editing screen.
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
  bool _saving = false;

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
  }

  @override
  void dispose() {
    _billNoCtrl.dispose();
    _custNameCtrl.dispose();
    _custAddrCtrl.dispose();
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
      _editor.setBillDate(picked);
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
            content: Text('Please enter at least one work description or amount.'),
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

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isDraft
                ? 'Draft saved offline (${saved.billNumber}).'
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
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Section 1: Bill Number & Date
                const _SectionHeader(
                  icon: Icons.tag_rounded,
                  title: '1. Bill Information',
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: LayoutBuilder(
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
                              labelText: 'Bill Date',
                              suffixIcon: Icon(
                                Icons.calendar_today_rounded,
                                color: AppTheme.primaryPink,
                              ),
                            ),
                            child: Text(
                              DateFormatter.formatBillDate(_editor.billDate),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ),
                        );

                        if (wide) {
                          return Row(
                            children: [
                              Expanded(child: billNoField),
                              const SizedBox(width: 12),
                              Expanded(child: dateField),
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

                // Section 3: Work Descriptions & Items
                const _SectionHeader(
                  icon: Icons.list_alt_rounded,
                  title: '3. Work Descriptions & Amounts',
                ),
                const SizedBox(height: 10),
                ...List.generate(_editor.items.length, (idx) {
                  final item = _editor.items[idx];
                  return BillItemRow(
                    key: ValueKey(item.id),
                    index: idx,
                    item: item,
                    canRemove: _editor.items.length > 1,
                    onDescriptionChanged: (v) =>
                        _editor.updateItemDescription(item.id, v),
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
                  label: const Text('Add Another Work Row'),
                ),
                const SizedBox(height: 18),

                // Grand Total Box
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

                // Section 4: Owner Digital Signature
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
                          'For ${widget.existingBill?.companyName ?? settings.companyName}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.deepPink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          height: 110,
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
                              : const Center(
                                  child: Text(
                                    'No signature added yet',
                                    style: TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.existingBill?.ownerName ?? settings.ownerName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                        Text(
                          widget.existingBill?.designation ??
                              settings.designation,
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
                                  sigBytes == null ? 'Sign Now' : 'Sign Again',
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

                // Save & Preview Buttons
                ElevatedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _save(isDraft: false, openPreview: true),
                  icon: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_rounded, size: 26),
                  label: const Text('SAVE & PREVIEW PDF'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(60),
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _save(isDraft: false, openPreview: false),
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Save Bill Only'),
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
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppTheme.deepPink,
          ),
        ),
      ],
    );
  }
}
