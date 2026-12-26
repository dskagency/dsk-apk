import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/domain/models/product.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/barcode_scanner_dialog.dart';
import 'package:dsk_bill_app/presentation/widgets/product_form_dialog.dart';

/// Local inventory product database screen for barcode registration, search,
/// editing, and deletion.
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

  Future<void> _addProduct({String? initialBarcode}) async {
    final created = await ProductFormDialog.show(
      context,
      initialBarcode: initialBarcode,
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

  Future<void> _scanToFindOrAdd() async {
    final code = await BarcodeScannerDialog.show(context);
    if (code == null || code.trim().isEmpty || !mounted) return;
    final found = await context.read<AppState>().findProductByBarcode(code);
    if (!mounted) return;
    if (found != null) {
      _searchCtrl.text = found.barcode;
      setState(() {});
      await _editProduct(found);
    } else {
      await _addProduct(initialBarcode: code);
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
          p.warranty.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Products & Barcodes'),
        actions: [
          IconButton(
            tooltip: 'Scan barcode',
            onPressed: _scanToFindOrAdd,
            icon: const Icon(Icons.qr_code_scanner_rounded),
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
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search product, barcode, or warranty...',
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
                const SizedBox(width: 10),
                SizedBox(
                  height: 54,
                  width: 54,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.brandBlack,
                      foregroundColor: AppTheme.brandGoldLight,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(
                          color: AppTheme.brandGold,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onPressed: _scanToFindOrAdd,
                    child: const Icon(Icons.qr_code_scanner_rounded, size: 26),
                  ),
                ),
              ],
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
                            'Add products with barcode, warranty, and rate for instant auto-fill while billing.',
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
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.softPink,
                            child: const Icon(
                              Icons.qr_code_2_rounded,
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
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                if (product.barcode.isNotEmpty)
                                  Text(
                                    'Barcode: ${product.barcode}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                if (product.warranty.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.softPink,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Warranty: ${product.warranty}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.deepPink,
                                      ),
                                    ),
                                  ),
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
                                      style: TextStyle(color: AppTheme.dangerRed),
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
