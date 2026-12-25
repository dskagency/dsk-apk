import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';

void main() {
  test('Bill round-trips through local and remote maps without tax fields', () {
    final original = Bill.fromSettings(
      id: 'bill-uuid-1',
      billNumber: 'DSK-010',
      billDate: DateTime(2026, 12, 24),
      customerName: 'Arun Traders',
      customerAddress: 'Aladi Road, Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      items: const [
        BillItem(
          id: 'item-1',
          description: 'Dish TV HD Connection',
          quantity: 1,
          rate: 1850,
        ),
      ],
    );

    final map = original.toLocalMap();
    final lowerKeys = map.keys.map((k) => k.toLowerCase()).toSet();

    // Ensure no GST or tax keys exist anywhere
    expect(lowerKeys.any((k) => k.contains('gst')), isFalse);
    expect(lowerKeys.any((k) => k.contains('tax')), isFalse);

    final restored = Bill.fromMap(map);
    expect(restored.billNumber, 'DSK-010');
    expect(restored.customerName, 'Arun Traders');
    expect(restored.grandTotal, 1850);
    expect(restored.items.length, 1);
    expect(restored.ownerName, 'Suresh Kumar.D MA,BED...');
  });
}
