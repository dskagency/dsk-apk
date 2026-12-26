import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/models/product.dart';

void main() {
  test('Bill round-trips through local map without tax or bank fields', () {
    final original = Bill.fromSettings(
      id: 'bill-uuid-1',
      billNumber: 'DSK-010',
      billDate: DateTime(2026, 12, 26),
      customerName: 'Arun Traders',
      customerAddress: 'Aladi Road, Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      items: const [
        BillItem(
          id: 'item-1',
          description: 'Dish TV HD Connection',
          warranty: '1 Year',
          barcode: '8901112223334',
          quantity: 1,
          rate: 1850,
        ),
      ],
    );

    final map = original.toLocalMap();
    final lowerKeys = map.keys.map((k) => k.toLowerCase()).toSet();

    expect(lowerKeys.any((k) => k.contains('gst')), isFalse);
    expect(lowerKeys.any((k) => k.contains('tax')), isFalse);
    expect(lowerKeys.any((k) => k.contains('bank')), isFalse);

    final restored = Bill.fromMap(map);
    expect(restored.billNumber, 'DSK-010');
    expect(restored.customerName, 'Arun Traders');
    expect(restored.grandTotal, 1850);
    expect(restored.items.length, 1);
    expect(restored.items.first.warranty, '1 Year');
    expect(restored.items.first.barcode, '8901112223334');
    expect(restored.ownerName, 'Suresh Kumar.D MA,BED...');
  });

  test('Legacy v1 BillItem without warranty/barcode loads safely', () {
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
    expect(item.amount, 150);
  });

  test('Product serializes and deserializes cleanly', () {
    final p = Product(
      id: 'prod-1',
      barcode: 'ABC-123',
      description: 'CP Plus 4CH DVR',
      warranty: '2 Years',
      rate: 4500,
      updatedAt: DateTime(2026, 12, 26),
    );
    final restored = Product.fromMap(p.toMap());
    expect(restored.normalizedBarcode, 'ABC-123');
    expect(restored.description, 'CP Plus 4CH DVR');
    expect(restored.warranty, '2 Years');
    expect(restored.rate, 4500);
  });
}
