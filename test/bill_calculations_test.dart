import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/services/bill_number_service.dart';

void main() {
  group('BillItem & Bill calculations', () {
    test('calculates qty * rate automatically', () {
      const item = BillItem(
        id: '1',
        description: 'CCTV Camera Installation',
        quantity: 4,
        rate: 2500,
      );
      expect(item.amount, 10000);
    });

    test('supports direct manual amount without qty or rate', () {
      const item = BillItem(
        id: '2',
        description: 'Dish TV Service & Alignment Charges',
        isManualAmount: true,
        manualAmount: 750.50,
      );
      expect(item.quantity, isNull);
      expect(item.rate, isNull);
      expect(item.amount, 750.50);
    });

    test('computes grand total combining calculated and manual rows', () {
      final bill = Bill.fromSettings(
        id: 'b1',
        billNumber: 'DSK-001',
        billDate: DateTime(2026, 12, 24),
        customerName: 'Test Customer',
        customerAddress: 'Viruthachalam',
        settings: BusinessSettings.defaults(),
        items: const [
          BillItem(id: '1', description: 'Work A', quantity: 2, rate: 500),
          BillItem(
            id: '2',
            description: 'Manual Service Charge',
            isManualAmount: true,
            manualAmount: 350,
          ),
        ],
      );
      expect(bill.grandTotal, 1350);
      expect(bill.companyName, AppDefaults.companyName);
      expect(bill.ownerName, 'Suresh Kumar.D MA,BED...');
      expect(bill.designation, 'Dish TV Distributor');
      expect(bill.website, 'https://dskagency.github.io/dskagency/');
      expect(bill.businessPhone, '7092660026, 8220031400');
      expect(bill.businessAddress, contains('Viruthachalam'));
      expect(bill.businessAddress, contains('606001'));
    });

    test('suggests next unused bill number avoiding duplicates', () {
      final service = BillNumberService();
      final settings = BusinessSettings.defaults();
      final existing = [
        Bill.fromSettings(
          id: '1',
          billNumber: 'DSK-001',
          billDate: DateTime(2026, 1, 1),
          customerName: 'A',
          customerAddress: '',
          items: const [],
          settings: settings,
        ),
        Bill.fromSettings(
          id: '2',
          billNumber: 'DSK-002',
          billDate: DateTime(2026, 1, 2),
          customerName: 'B',
          customerAddress: '',
          items: const [],
          settings: settings,
        ),
      ];
      expect(
        service.suggestNextBillNumber(
          settings: settings,
          existingBills: existing,
        ),
        'DSK-003',
      );
    });
  });
}
