import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/domain/models/product.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/barcode_scanner_dialog.dart';
import 'package:dsk_bill_app/presentation/widgets/product_form_dialog.dart';
import 'package:dsk_bill_app/services/qr_product_parser.dart';

/// Local inventory product database screen for Barcode, QR ID, HSN/SAC,
/// Warranty, Rate, and configurable GST % management.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _addProduct({
    String? initialBarcode,
    String? initialQrCode,
    String? initialDescription,
    String? initialWarranty,
    String? initialHsn,
    double? initialRate,
    double? initialGst,
  }) async {
    final created = await ProductFormDialog.show(
      context,
      initialBarcode: initialBarcode,
      initialQrCode: initialQrCode,
      initialDescription: initialDescription,
      initialWarranty: initialWarranty,
      initialHsn: initialHsn,
      initialRate: initialRate,
      initialGstPercent: initialGst,
      title: 'Add New Product',
    );
    if (created == null || !mounted) return;
    await context.read<AppState>().saveProduct(created);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved product: ${created.description}')),
    );
  }

  Future<void> _editProduct(Product product) async {
    final updated = await ProductFormDialog.show(
      context,
      existingProduct: product,
      title: 'Edit Product',
    );
    if (updated == null || !mounted) return;
    await context.read<AppState>().saveProduct(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Updated product: ${updated.description}')),
    );
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product?'),
        content: Text(
          'Delete "${product.description}" from your saved product list? '
          'Existing saved bills will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerRed,
              minimumSize: const Size(110, 44),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<AppState>().deleteProduct(product.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted ${product.description}')),
    );
  }

  Future<void> _scanCode(ScanMode mode) async {
    final raw = await BarcodeScannerDialog.show(context, mode: mode);
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    final appState = context.read<AppState>();

    if (mode == ScanMode.qr) {
      final parsed = QrProductParser.parse(raw);
      if (parsed.identifier != null) {
        final found = await appState.findProductByBarcode(parsed.identifier!);
        if (!mounted) return;
        if (found != null) {
          _searchCtrl.text = parsed.identifier!;
          setState(() {});
          await _editProduct(found);
          return;
        }
      }
      if (!mounted) return;
      await _addProduct(
        initialQrCode: parsed.identifier,
        initialDescription: parsed.description,
        initialWarranty: parsed.warranty,
        initialHsn: parsed.hsnCode,
        initialRate: parsed.rate,
        initialGst: parsed.gstPercent,
      );
      return;
    }

    final found = await appState.findProductByBarcode(raw);
    if (!mounted) return;
    if (found != null) {
      _searchCtrl.text = found.barcode;
      setState(() {});
      await _editProduct(found);
    } else {
      await _addProduct(initialBarcode: raw);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<AppState>().products;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = products.where((p) {
      if (query.isEmpty) return true;
      return p.description.toLowerCase().contains(query) ||
          p.barcode.toLowerCase().contains(query) ||
          p.qrCode.toLowerCase().contains(query) ||
          p.hsnCode.toLowerCase().contains(query) ||
          p.warranty.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Products & GST'),
        actions: [
          IconButton(
            tooltip: 'Scan Barcode',
            onPressed: () => _scanCode(ScanMode.barcode),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
          IconButton(
            tooltip: 'Scan QR Code',
            onPressed: () => _scanCode(ScanMode.qr),
            icon: const Icon(Icons.qr_code_2_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addProduct(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Product'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search product, barcode, QR, HSN, warranty...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 60,
                            color: AppTheme.borderPink,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            products.isEmpty
                                ? 'No saved products yet'
                                : 'No products match your search',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Register products once with barcode/QR, warranty, HSN, rate & GST % for instant auto-fill on every bill.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 92),
                    itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final product = filtered[idx];
                      final gstText = product.gstClassification != 'Taxable'
                          ? product.gstClassification
                          : 'GST ${product.gstPercent.toStringAsFixed(product.gstPercent == product.gstPercent.roundToDouble() ? 0 : 2)}%';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          leading: const CircleAvatar(
                            backgroundColor: AppTheme.softPink,
                            child: Icon(
                              Icons.inventory_2_rounded,
                              color: AppTheme.deepPink,
                            ),
                          ),
                          title: Text(
                            product.description,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _Tag(label: gstText, isAccent: true),
                                if (product.hsnCode.isNotEmpty)
                                  _Tag(label: 'HSN: ${product.hsnCode}'),
                                if (product.warranty.isNotEmpty)
                                  _Tag(label: 'Warranty: ${product.warranty}'),
                                if (product.barcode.isNotEmpty)
                                  _Tag(label: 'BC: ${product.barcode}'),
                                if (product.qrCode.isNotEmpty)
                                  _Tag(label: 'QR: ${product.qrCode}'),
                              ],
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                CurrencyFormatter.formatUi(product.rate),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                  color: AppTheme.deepPink,
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (choice) {
                                  if (choice == 'edit') _editProduct(product);
                                  if (choice == 'delete') {
                                    _deleteProduct(product);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: AppTheme.dangerRed,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () => _editProduct(product),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final bool isAccent;

  const _Tag({required this.label, this.isAccent = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isAccent ? AppTheme.primaryPink : AppTheme.softPink,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: isAccent ? Colors.white : AppTheme.deepPink,
        ),
      ),
    );
  }
}
