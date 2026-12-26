import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/domain/models/product.dart';
import 'package:dsk_bill_app/presentation/widgets/barcode_scanner_dialog.dart';

/// Dialog for registering or editing a product with Barcode, QR Identifier,
/// Description, Warranty, HSN/SAC, Rate, and configurable GST %.
class ProductFormDialog extends StatefulWidget {
  final Product? existingProduct;
  final String? initialBarcode;
  final String? initialQrCode;
  final String? initialDescription;
  final String? initialWarranty;
  final String? initialHsn;
  final double? initialRate;
  final double? initialGstPercent;
  final String title;

  const ProductFormDialog({
    super.key,
    this.existingProduct,
    this.initialBarcode,
    this.initialQrCode,
    this.initialDescription,
    this.initialWarranty,
    this.initialHsn,
    this.initialRate,
    this.initialGstPercent,
    this.title = 'Add Product',
  });

  static Future<Product?> show(
    BuildContext context, {
    Product? existingProduct,
    String? initialBarcode,
    String? initialQrCode,
    String? initialDescription,
    String? initialWarranty,
    String? initialHsn,
    double? initialRate,
    double? initialGstPercent,
    String? title,
  }) {
    return showDialog<Product>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProductFormDialog(
        existingProduct: existingProduct,
        initialBarcode: initialBarcode,
        initialQrCode: initialQrCode,
        initialDescription: initialDescription,
        initialWarranty: initialWarranty,
        initialHsn: initialHsn,
        initialRate: initialRate,
        initialGstPercent: initialGstPercent,
        title: title ??
            (existingProduct == null ? 'Register Product' : 'Edit Product'),
      ),
    );
  }

  @override
  State<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _uuid = const Uuid();
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _qrCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _warrantyCtrl;
  late final TextEditingController _hsnCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _gstCtrl;
  late String _gstClassification;

  @override
  void initState() {
    super.initState();
    final p = widget.existingProduct;
    _barcodeCtrl = TextEditingController(
      text: p?.barcode ?? widget.initialBarcode ?? '',
    );
    _qrCtrl = TextEditingController(
      text: p?.qrCode ?? widget.initialQrCode ?? '',
    );
    _descCtrl = TextEditingController(
      text: p?.description ?? widget.initialDescription ?? '',
    );
    _warrantyCtrl = TextEditingController(
      text: p?.warranty ?? widget.initialWarranty ?? '',
    );
    _hsnCtrl = TextEditingController(
      text: p?.hsnCode ?? widget.initialHsn ?? '',
    );
    final initRate = p?.rate ?? widget.initialRate;
    _rateCtrl = TextEditingController(
      text: initRate == null ? '' : _fmtNum(initRate),
    );
    final initGst = p?.gstPercent ?? widget.initialGstPercent ?? 0.0;
    _gstCtrl = TextEditingController(text: _fmtNum(initGst));
    _gstClassification = p?.gstClassification ?? 'Taxable';
  }

  String _fmtNum(double v) => (v - v.roundToDouble()).abs() < 0.0001
      ? v.round().toString()
      : v.toStringAsFixed(2);

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _qrCtrl.dispose();
    _descCtrl.dispose();
    _warrantyCtrl.dispose();
    _hsnCtrl.dispose();
    _rateCtrl.dispose();
    _gstCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan(ScanMode mode) async {
    final code = await BarcodeScannerDialog.show(context, mode: mode);
    if (code == null || code.trim().isEmpty || !mounted) return;
    setState(() {
      if (mode == ScanMode.qr) {
        _qrCtrl.text = code.trim();
      } else {
        _barcodeCtrl.text = code.trim();
      }
    });
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
    final gst = _gstClassification == 'Taxable'
        ? (double.tryParse(_gstCtrl.text.trim()) ?? 0.0)
        : 0.0;
    final product = Product(
      id: widget.existingProduct?.id ?? _uuid.v4(),
      barcode: _barcodeCtrl.text.trim(),
      qrCode: _qrCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      warranty: _warrantyCtrl.text.trim(),
      hsnCode: _hsnCtrl.text.trim(),
      rate: rate,
      gstPercent: gst.clamp(0.0, 100.0),
      gstClassification: _gstClassification,
      updatedAt: DateTime.now(),
    );
    Navigator.of(context).pop(product);
  }

  @override
  Widget build(BuildContext context) {
    final decimalFilter =
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));

    return Dialog(
      insetPadding: const EdgeInsets.all(14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_rounded,
                      color: AppTheme.primaryPink,
                      size: 26,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.deepPink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _barcodeCtrl,
                  decoration: InputDecoration(
                    labelText: 'Barcode (Optional)',
                    hintText: 'Scan or type barcode',
                    prefixIcon: const Icon(Icons.barcode_reader),
                    suffixIcon: IconButton(
                      tooltip: 'Scan barcode',
                      icon: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppTheme.primaryPink,
                      ),
                      onPressed: () => _scan(ScanMode.barcode),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _qrCtrl,
                  decoration: InputDecoration(
                    labelText: 'QR Identifier (Optional)',
                    hintText: 'Scan or enter QR code ID',
                    prefixIcon: const Icon(Icons.qr_code_2_rounded),
                    suffixIcon: IconButton(
                      tooltip: 'Scan QR code',
                      icon: const Icon(
                        Icons.qr_code_2_rounded,
                        color: AppTheme.primaryPink,
                      ),
                      onPressed: () => _scan(ScanMode.qr),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  minLines: 1,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Product Description *',
                    hintText: 'e.g., CP Plus 2MP Dome CCTV Camera',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Please enter product description'
                      : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _warrantyCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Warranty',
                          hintText: 'e.g., 1 Year',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _hsnCtrl,
                        decoration: const InputDecoration(
                          labelText: 'HSN / SAC',
                          hintText: 'e.g., 8525',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [decimalFilter],
                  decoration: const InputDecoration(
                    labelText: 'Rate (Rs.) *',
                    prefixText: 'Rs. ',
                    hintText: '0.00',
                  ),
                  validator: (v) {
                    final parsed = double.tryParse((v ?? '').trim());
                    if (parsed == null || parsed < 0) {
                      return 'Enter valid rate';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                // GST Classification & Configurable Rate (Never forces 18%)
                DropdownButtonFormField<String>(
                  value: _gstClassification,
                  decoration: const InputDecoration(
                    labelText: 'GST Classification',
                  ),
                  items: AppDefaults.gstClassifications
                      .map(
                        (c) => DropdownMenuItem<String>(
                          value: c,
                          child: Text(c),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _gstClassification = val;
                      if (val != 'Taxable') {
                        _gstCtrl.text = '0';
                      }
                    });
                  },
                ),
                if (_gstClassification == 'Taxable') ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: AppDefaults.standardGstRates.map((rate) {
                      final label = '${rate.round()}%';
                      final current = double.tryParse(_gstCtrl.text.trim());
                      final selected = current != null &&
                          (current - rate).abs() < 0.001;
                      return ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : AppTheme.deepPink,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppTheme.primaryPink,
                        onSelected: (_) =>
                            setState(() => _gstCtrl.text = '${rate.round()}'),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _gstCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [decimalFilter],
                    decoration: const InputDecoration(
                      labelText: 'Applicable GST % (editable)',
                      suffixText: '%',
                      hintText: '0',
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final parsed = double.tryParse((v ?? '').trim());
                      if (parsed == null || parsed < 0 || parsed > 100) {
                        return 'Enter 0 to 100';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Save Product'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
