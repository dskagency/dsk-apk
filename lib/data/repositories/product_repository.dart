import 'package:dsk_bill_app/data/local/local_database.dart';
import 'package:dsk_bill_app/domain/models/product.dart';

/// Repository for offline barcode & QR product inventory management.
class ProductRepository {
  final LocalDatabase _local;

  ProductRepository({LocalDatabase? localDatabase})
      : _local = localDatabase ?? LocalDatabase.instance;

  Future<List<Product>> getAllProducts() => _local.getAllProducts();

  Future<Product?> findByBarcode(String barcode) =>
      _local.getProductByCode(barcode);

  Future<Product?> findByCode(String code) => _local.getProductByCode(code);

  Future<void> saveProduct(Product product) => _local.upsertProduct(product);

  Future<void> deleteProduct(String id) => _local.deleteProduct(id);
}
