import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/services/pdf_generator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PdfGenerator produces valid A4 GST bill PDF with summary & payment',
      () async {
    final bill = Bill.fromSettings(
      id: 'pdf-gst-1',
      billNumber: 'DSK-001',
      billDate: DateTime(2026, 12, 26),
      customerName: 'Sample Customer',
      customerPhone: '9876543210',
      customerAddress: 'Aladi Road, Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      isTaxInclusive: true,
      isInterState: false,
      paymentMethod: 'Cash',
      amountReceived: 250.00,
      items: const [
        BillItem(
          id: 'i1',
          description: 'Connector Pin',
          warranty: '30 Days',
          quantity: 1,
          rate: 45.00,
          gstPercent: 0,
        ),
        BillItem(
          id: 'i2',
          description: 'Coaxial Cable Roll',
          warranty: '1 Year',
          hsnCode: '8544',
          quantity: 1,
          rate: 204.90,
          gstPercent: 5,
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
            'Product #${i + 1}: HD CCTV Camera with Night Vision, Weatherproof Metal Body and Power Supply Adapter',
        warranty: i.isEven ? '1 Year' : '30 Days',
        hsnCode: '8525',
        quantity: (i % 3) + 1,
        rate: 750 + (i * 50),
        gstPercent: i.isEven ? 18 : 5,
      ),
    );

    final bill = Bill.fromSettings(
      id: 'pdf-multi-1',
      billNumber: 'DSK-002',
      billDate: DateTime(2026, 12, 26),
      customerName: 'Large Order Customer',
      customerPhone: '9876543210',
      customerAddress: 'Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      isTaxInclusive: false,
      isInterState: true,
      items: manyItems,
    );

    final bytes = await PdfGenerator.generateBillPdf(bill);
    expect(bytes.length, greaterThan(5000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
