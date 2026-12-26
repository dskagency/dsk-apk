import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/domain/models/product.dart';
import 'package:dsk_bill_app/presentation/widgets/barcode_scanner_dialog.dart';

/// Dialog for registering a new product or editing an existing product in the
/// local SQLite barcode inventory database.
class ProductFormDialog extends StatefulWidget {
  final Product? existingProduct;
  final String? initialBarcode;
  final String title;

  const ProductFormDialog({
    super.key,
    this.existingProduct,
    this.initialBarcode,
    this.title = 'Add Product',
  });

  static Future<Product?> show(
    BuildContext context, {
    Product? existingProduct,
    String? initialBarcode,
    String? title,
  }) {
    return showDialog<Product>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProductFormDialog(
        existingProduct: existingProduct,
        initialBarcode: initialBarcode,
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
  late final TextEditingController _descCtrl;
  late final TextEditingController _warrantyCtrl;
  late final TextEditingController _rateCtrl;

  @override
  void initState() {
    super.initState();
    final p = widget.existingProduct;
    _barcodeCtrl = TextEditingController(
      text: p?.barcode ?? widget.initialBarcode ?? '',
    );
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _warrantyCtrl = TextEditingController(text: p?.warranty ?? '');
    _rateCtrl = TextEditingController(
      text: p == null
          ? ''
          : ((p.rate - p.rate.roundToDouble()).abs() < 0.0001
              ? p.rate.round().toString()
              : p.rate.toStringAsFixed(2)),
    );
  }

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _descCtrl.dispose();
    _warrantyCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final code = await BarcodeScannerDialog.show(context);
    if (code != null && code.trim().isNotEmpty && mounted) {
      setState(() => _barcodeCtrl.text = code.trim());
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
    final product = Product(
      id: widget.existingProduct?.id ?? _uuid.v4(),
      barcode: _barcodeCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      warranty: _warrantyCtrl.text.trim(),
      rate: rate,
      updatedAt: DateTime.now(),
    );
    Navigator.of(context).pop(product);
  }

  @override
  Widget build(BuildContext context) {
    final decimalFilter =
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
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
                          fontSize: 19,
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
                const SizedBox(height: 12),
                TextFormField(
                  controller: _barcodeCtrl,
                  decoration: InputDecoration(
                    labelText: 'Barcode (Optional)',
                    hintText: 'Scan or type barcode number',
                    prefixIcon: const Icon(Icons.qr_code_rounded),
                    suffixIcon: IconButton(
                      tooltip: 'Scan barcode',
                      icon: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppTheme.primaryPink,
                      ),
                      onPressed: _scanBarcode,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 12),
                TextFormField(
                  controller: _warrantyCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Warranty (Optional)',
                    hintText: 'e.g., 1 Year, 2 Years, 30 Days',
                    prefixIcon: Icon(Icons.verified_user_outlined),
                  ),
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 18),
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
