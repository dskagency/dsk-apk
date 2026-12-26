import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/core/utils/gst_calculator.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';

/// Editable product row with Warranty, HSN/SAC, QTY × Rate (or direct amount),
/// configurable GST % / classification, and live tax breakdown.
class BillItemRow extends StatefulWidget {
  final int index;
  final BillItem item;
  final bool canRemove;
  final bool isTaxInclusive;
  final bool isInterState;
  final ValueChanged<String> onDescriptionChanged;
  final ValueChanged<String> onWarrantyChanged;
  final ValueChanged<String> onHsnChanged;
  final ValueChanged<String> onQuantityChanged;
  final ValueChanged<String> onRateChanged;
  final ValueChanged<double> onGstPercentChanged;
  final ValueChanged<String> onGstClassificationChanged;
  final ValueChanged<bool> onManualToggle;
  final ValueChanged<String> onManualAmountChanged;
  final VoidCallback onRemove;

  const BillItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.canRemove,
    required this.isTaxInclusive,
    required this.isInterState,
    required this.onDescriptionChanged,
    required this.onWarrantyChanged,
    required this.onHsnChanged,
    required this.onQuantityChanged,
    required this.onRateChanged,
    required this.onGstPercentChanged,
    required this.onGstClassificationChanged,
    required this.onManualToggle,
    required this.onManualAmountChanged,
    required this.onRemove,
  });

  @override
  State<BillItemRow> createState() => _BillItemRowState();
}

class _BillItemRowState extends State<BillItemRow> {
  late final TextEditingController _descCtrl;
  late final TextEditingController _warrantyCtrl;
  late final TextEditingController _hsnCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _manualCtrl;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
    _warrantyCtrl = TextEditingController(text: widget.item.warranty);
    _hsnCtrl = TextEditingController(text: widget.item.hsnCode);
    _qtyCtrl = TextEditingController(
      text: widget.item.quantity == null
          ? ''
          : CurrencyFormatter.formatQuantity(widget.item.quantity!),
    );
    _rateCtrl = TextEditingController(
      text: widget.item.rate == null ? '' : _stripZero(widget.item.rate!),
    );
    _manualCtrl = TextEditingController(
      text: widget.item.manualAmount == null
          ? ''
          : _stripZero(widget.item.manualAmount!),
    );
  }

  @override
  void didUpdateWidget(covariant BillItemRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.quantity != widget.item.quantity &&
        widget.item.quantity != null) {
      final formatted =
          CurrencyFormatter.formatQuantity(widget.item.quantity!);
      if (_qtyCtrl.text != formatted &&
          double.tryParse(_qtyCtrl.text.trim()) != widget.item.quantity) {
        _qtyCtrl.text = formatted;
      }
    }
    if (oldWidget.item.isManualAmount != widget.item.isManualAmount &&
        widget.item.isManualAmount &&
        _manualCtrl.text.isEmpty &&
        widget.item.manualAmount != null) {
      _manualCtrl.text = _stripZero(widget.item.manualAmount!);
    }
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _warrantyCtrl.dispose();
    _hsnCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  String _stripZero(double value) {
    if ((value - value.roundToDouble()).abs() < 0.0001) {
      return value.round().toString();
    }
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final decimalFilter =
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));
    final gst = GstCalculator.calculateItem(
      widget.item,
      isTaxInclusive: widget.isTaxInclusive,
      isInterState: widget.isInterState,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row header
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.softPink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Sl. No. ${widget.index + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: AppTheme.deepPink,
                    ),
                  ),
                ),
                if (widget.item.barcode != null &&
                    widget.item.barcode!.trim().isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: _CodeBadge(text: 'BC: ${widget.item.barcode!}'),
                  ),
                ] else if (widget.item.qrCode != null &&
                    widget.item.qrCode!.trim().isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: _CodeBadge(text: 'QR: ${widget.item.qrCode!}'),
                  ),
                ],
                const Spacer(),
                Text(
                  CurrencyFormatter.formatUi(gst.totalAmount),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.deepPink,
                  ),
                ),
                if (widget.canRemove) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Remove row',
                    onPressed: widget.onRemove,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppTheme.dangerRed,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(
                labelText: 'Product Description *',
                hintText: 'e.g., CCTV Camera / Dish TV Installation',
              ),
              onChanged: widget.onDescriptionChanged,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _warrantyCtrl,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(fontSize: 15),
                    decoration: const InputDecoration(
                      labelText: 'Warranty',
                      hintText: '1 Year',
                    ),
                    onChanged: widget.onWarrantyChanged,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _hsnCtrl,
                    style: const TextStyle(fontSize: 15),
                    decoration: const InputDecoration(
                      labelText: 'HSN / SAC',
                      hintText: 'Optional',
                    ),
                    onChanged: widget.onHsnChanged,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // GST classification + rate selector
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: DropdownButtonFormField<String>(
                    value: AppDefaults.gstClassifications
                            .contains(widget.item.gstClassification)
                        ? widget.item.gstClassification
                        : 'Taxable',
                    decoration: const InputDecoration(
                      labelText: 'GST Type',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                    ),
                    items: AppDefaults.gstClassifications
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c,
                            child: Text(c, style: const TextStyle(fontSize: 14)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) widget.onGstClassificationChanged(v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 4,
                  child: DropdownButtonFormField<double>(
                    value: AppDefaults.standardGstRates.any(
                      (r) => (r - widget.item.gstPercent).abs() < 0.001,
                    )
                        ? AppDefaults.standardGstRates.firstWhere(
                            (r) => (r - widget.item.gstPercent).abs() < 0.001,
                          )
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'GST %',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                    ),
                    hint: Text(widget.item.gstLabel),
                    items: AppDefaults.standardGstRates
                        .map(
                          (r) => DropdownMenuItem<double>(
                            value: r,
                            child: Text(
                              '${r.round()}%',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: widget.item.gstClassification == 'Taxable'
                        ? (v) {
                            if (v != null) widget.onGstPercentChanged(v);
                          }
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Direct Amount toggle
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => widget.onManualToggle(!widget.item.isManualAmount),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Switch.adaptive(
                      value: widget.item.isManualAmount,
                      activeTrackColor: AppTheme.primaryPink,
                      onChanged: widget.onManualToggle,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Enter Amount Directly (no Qty / Rate needed)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            if (widget.item.isManualAmount)
              TextField(
                controller: _manualCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [decimalFilter],
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  labelText: widget.isTaxInclusive
                      ? 'Final Amount incl. GST (Rs.)'
                      : 'Taxable Amount excl. GST (Rs.)',
                  prefixText: 'Rs. ',
                  hintText: '0.00',
                ),
                onChanged: widget.onManualAmountChanged,
              )
            else
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [decimalFilter],
                      style: const TextStyle(fontSize: 16),
                      decoration: const InputDecoration(
                        labelText: 'QTY',
                        hintText: '1',
                      ),
                      onChanged: widget.onQuantityChanged,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: TextField(
                      controller: _rateCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [decimalFilter],
                      style: const TextStyle(fontSize: 16),
                      decoration: InputDecoration(
                        labelText: widget.isTaxInclusive
                            ? 'Rate incl. GST (Rs.)'
                            : 'Rate excl. GST (Rs.)',
                        prefixText: 'Rs. ',
                        hintText: '0.00',
                      ),
                      onChanged: widget.onRateChanged,
                    ),
                  ),
                ],
              ),
            if (gst.totalPaise > 0) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.blushBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.borderPink),
                ),
                child: Text(
                  widget.isInterState
                      ? 'Taxable: Rs.${CurrencyFormatter.formatAmountOnly(gst.taxableValue)}  •  IGST (${widget.item.gstLabel}): Rs.${CurrencyFormatter.formatAmountOnly(gst.igst)}'
                      : 'Taxable: Rs.${CurrencyFormatter.formatAmountOnly(gst.taxableValue)}  •  CGST: Rs.${CurrencyFormatter.formatAmountOnly(gst.cgst)}  •  SGST: Rs.${CurrencyFormatter.formatAmountOnly(gst.sgst)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  final String text;
  const _CodeBadge({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.brandBlack,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppTheme.brandGoldLight,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
