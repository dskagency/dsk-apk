import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/models/product.dart';

void main() {
  test('Bill round-trips with GSTIN, customer phone, GST, and zero bank fields',
      () {
    final original = Bill.fromSettings(
      id: 'bill-uuid-1',
      billNumber: 'DSK-010',
      billDate: DateTime(2026, 12, 26),
      customerName: 'Arun Traders',
      customerPhone: '9876543210',
      customerAddress: 'Aladi Road, Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      items: const [
        BillItem(
          id: 'item-1',
          description: 'Dish TV HD Connection',
          warranty: '1 Year',
          barcode: '8901112223334',
          qrCode: 'QR-DISH-1',
          hsnCode: '8528',
          quantity: 1,
          rate: 1850,
          gstPercent: 18,
        ),
      ],
    );

    final map = original.toLocalMap();
    final lowerKeys = map.keys.map((k) => k.toLowerCase()).toSet();

    expect(lowerKeys.any((k) => k.contains('bank')), isFalse);
    expect(lowerKeys.any((k) => k.contains('ifsc')), isFalse);

    final restored = Bill.fromMap(map);
    expect(restored.billNumber, 'DSK-010');
    expect(restored.customerName, 'Arun Traders');
    expect(restored.customerPhone, '9876543210');
    expect(restored.businessGstin, AppDefaults.gstin);
    expect(restored.businessGstin, '33IPZPS9238Q1A0');
    expect(restored.grandTotal, 1850);
    expect(restored.items.first.warranty, '1 Year');
    expect(restored.items.first.barcode, '8901112223334');
    expect(restored.items.first.qrCode, 'QR-DISH-1');
    expect(restored.items.first.hsnCode, '8528');
    expect(restored.items.first.gstPercent, 18);
    expect(restored.ownerName, 'Suresh Kumar.D MA,BED...');
  });

  test('Legacy v1 BillItem without warranty/barcode/GST loads safely', () {
    final item = BillItem.fromMap(<String, dynamic>{
      'id': 'legacy-1',
      'description': 'CCTV',
      'quantity': 1,
      'rate': 150,
      'isManualAmount': false,
    });
    expect(item.description, 'CCTV');
    expect(item.warranty, isEmpty);
    expect(item.barcode, isNull);
    expect(item.gstPercent, 0.0);
    expect(item.amount, 150);
  });

  test('Product serializes with QR, HSN, and GST classification cleanly', () {
    final p = Product(
      id: 'prod-1',
      barcode: 'ABC-123',
      qrCode: 'QR-ABC-123',
      description: 'CP Plus 4CH DVR',
      warranty: '2 Years',
      hsnCode: '8521',
      rate: 4500,
      gstPercent: 18,
      gstClassification: 'Taxable',
      updatedAt: DateTime(2026, 12, 26),
    );
    final restored = Product.fromMap(p.toMap());
    expect(restored.normalizedBarcode, 'ABC-123');
    expect(restored.normalizedQrCode, 'QR-ABC-123');
    expect(restored.hsnCode, '8521');
    expect(restored.gstPercent, 18);
    expect(restored.gstClassification, 'Taxable');
  });
}
