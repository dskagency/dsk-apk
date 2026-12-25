import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';

/// Editable work-description row supporting both:
/// - Quantity × Rate auto-calculation
/// - Direct manual amount entry (without requiring qty or rate)
class BillItemRow extends StatefulWidget {
  final int index;
  final BillItem item;
  final bool canRemove;
  final ValueChanged<String> onDescriptionChanged;
  final ValueChanged<String> onQuantityChanged;
  final ValueChanged<String> onRateChanged;
  final ValueChanged<bool> onManualToggle;
  final ValueChanged<String> onManualAmountChanged;
  final VoidCallback onRemove;

  const BillItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.canRemove,
    required this.onDescriptionChanged,
    required this.onQuantityChanged,
    required this.onRateChanged,
    required this.onManualToggle,
    required this.onManualAmountChanged,
    required this.onRemove,
  });

  @override
  State<BillItemRow> createState() => _BillItemRowState();
}

class _BillItemRowState extends State<BillItemRow> {
  late final TextEditingController _descCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _manualCtrl;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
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
    final decimalFilter = FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));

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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.softPink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Item #${widget.index + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppTheme.deepPink,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  CurrencyFormatter.formatUi(widget.item.amount),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.deepPink,
                  ),
                ),
                if (widget.canRemove) ...[
                  const SizedBox(width: 6),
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
            // Description
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(
                labelText: 'Particulars / Description of Work',
                hintText: 'e.g., Dish TV Set Top Box Installation & Wiring',
              ),
              onChanged: widget.onDescriptionChanged,
            ),
            const SizedBox(height: 10),
            // Mode toggle
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => widget.onManualToggle(!widget.item.isManualAmount),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Numeric fields
            if (widget.item.isManualAmount)
              TextField(
                controller: _manualCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [decimalFilter],
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(
                  labelText: 'Direct Amount (Rs.)',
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
                        labelText: 'Qty',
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
                      decoration: const InputDecoration(
                        labelText: 'Rate (Rs.)',
                        prefixText: 'Rs. ',
                        hintText: '0.00',
                      ),
                      onChanged: widget.onRateChanged,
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
