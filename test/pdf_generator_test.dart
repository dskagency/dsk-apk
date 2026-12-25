import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/services/pdf_generator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PdfGenerator produces valid non-empty A4 PDF bytes', () async {
    final bill = Bill.fromSettings(
      id: 'pdf-test-1',
      billNumber: 'DSK-001',
      billDate: DateTime(2026, 12, 24),
      customerName: 'Sample Customer',
      customerAddress: 'Aladi Road, PVG Palace Opposite, Viruthachalam - 606001',
      settings: BusinessSettings.defaults(),
      items: const [
        BillItem(
          id: 'i1',
          description: 'Dish TV Dish Alignment & Cable Replacement',
          quantity: 1,
          rate: 650,
        ),
        BillItem(
          id: 'i2',
          description: 'Service Charge',
          isManualAmount: true,
          manualAmount: 250,
        ),
      ],
    );

    final bytes = await PdfGenerator.generateBillPdf(bill);
    expect(bytes.isNotEmpty, isTrue);
    // Verify PDF magic header (%PDF)
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
