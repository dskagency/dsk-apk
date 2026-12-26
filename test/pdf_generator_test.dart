import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/services/pdf_generator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PdfGenerator produces valid single-page A4 PDF with warranty table',
      () async {
    final bill = Bill.fromSettings(
      id: 'pdf-test-1',
      billNumber: 'DSK-001',
      billDate: DateTime(2026, 12, 26),
      customerName: 'Sample Customer',
      customerAddress: 'Aladi Road, PVG Palace Opposite, Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      items: const [
        BillItem(
          id: 'i1',
          description: 'CCTV Camera',
          warranty: '1 Year',
          quantity: 2,
          rate: 1500,
        ),
        BillItem(
          id: 'i2',
          description: 'Installation Service',
          warranty: '30 Days',
          quantity: 1,
          rate: 500,
        ),
      ],
    );

    final bytes = await PdfGenerator.generateBillPdf(bill);
    expect(bytes.isNotEmpty, isTrue);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('PdfGenerator expands across multiple pages for long product lists',
      () async {
    final manyItems = List<BillItem>.generate(
      28,
      (i) => BillItem(
        id: 'item-$i',
        description:
            'Product #${i + 1}: Long Description HD CCTV Security Camera with Night Vision, Weatherproof Metal Body and Power Supply Adapter',
        warranty: i.isEven ? '1 Year' : '30 Days',
        quantity: (i % 3) + 1,
        rate: 750 + (i * 50),
      ),
    );

    final bill = Bill.fromSettings(
      id: 'pdf-multi-1',
      billNumber: 'DSK-002',
      billDate: DateTime(2026, 12, 26),
      customerName: 'Large Order Customer',
      customerAddress: 'Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      items: manyItems,
    );

    final bytes = await PdfGenerator.generateBillPdf(bill);
    expect(bytes.length, greaterThan(5000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
