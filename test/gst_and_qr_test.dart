import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/utils/amount_in_words.dart';
import 'package:dsk_bill_app/core/utils/gst_calculator.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/models/product.dart';
import 'package:dsk_bill_app/presentation/state/bill_editor_controller.dart';
import 'package:dsk_bill_app/services/qr_product_parser.dart';

void main() {
  group('GST Calculator (integer-paise exact math)', () {
    test('0% GST keeps taxable equal to total with zero tax', () {
      final res = GstCalculator.calculateForPaise(
        enteredAmountPaise: 4500,
        gstPercent: 0,
        isTaxInclusive: true,
        isInterState: false,
      );
      expect(res.taxableValue, 45.00);
      expect(res.cgst, 0.00);
      expect(res.sgst, 0.00);
      expect(res.igst, 0.00);
      expect(res.totalAmount, 45.00);
    });

    test('5% tax-inclusive matches exact receipt Rs.204.90 example', () {
      final res = GstCalculator.calculateForPaise(
        enteredAmountPaise: 20490,
        gstPercent: 5,
        isTaxInclusive: true,
        isInterState: false,
      );
      expect(res.taxableValue, 195.14);
      expect(res.cgst, 4.88);
      expect(res.sgst, 4.88);
      expect(res.igst, 0.00);
      expect(res.totalAmount, 204.90);
    });

    test('18% tax-exclusive matches Rs.1,000 -> Rs.1,180 example', () {
      final res = GstCalculator.calculateForPaise(
        enteredAmountPaise: 100000,
        gstPercent: 18,
        isTaxInclusive: false,
        isInterState: false,
      );
      expect(res.taxableValue, 1000.00);
      expect(res.cgst, 90.00);
      expect(res.sgst, 90.00);
      expect(res.igst, 0.00);
      expect(res.totalAmount, 1180.00);
    });

    test('12% and 28% intra-state split evenly without floating errors', () {
      final r12 = GstCalculator.calculateForPaise(
        enteredAmountPaise: 10000,
        gstPercent: 12,
        isTaxInclusive: false,
        isInterState: false,
      );
      expect(r12.cgst, 6.00);
      expect(r12.sgst, 6.00);
      expect(r12.totalAmount, 112.00);

      final r28 = GstCalculator.calculateForPaise(
        enteredAmountPaise: 10000,
        gstPercent: 28,
        isTaxInclusive: false,
        isInterState: false,
      );
      expect(r28.cgst, 14.00);
      expect(r28.sgst, 14.00);
      expect(r28.totalAmount, 128.00);
    });

    test('inter-state supply charges IGST only (zero CGST/SGST)', () {
      final res = GstCalculator.calculateForPaise(
        enteredAmountPaise: 100000,
        gstPercent: 18,
        isTaxInclusive: false,
        isInterState: true,
      );
      expect(res.cgst, 0.00);
      expect(res.sgst, 0.00);
      expect(res.igst, 180.00);
      expect(res.totalAmount, 1180.00);
    });

    test('reconciles exact physical receipt GST summary (0% + 5% = 249.90)', () {
      final items = const [
        BillItem(
          id: '1',
          description: 'Item A',
          quantity: 1,
          rate: 45.00,
          gstPercent: 0,
        ),
        BillItem(
          id: '2',
          description: 'Item B',
          quantity: 1,
          rate: 204.90,
          gstPercent: 5,
        ),
      ];
      final summary = GstCalculator.summarize(
        items,
        isTaxInclusive: true,
        isInterState: false,
      );
      expect(summary.rows.length, 2);
      expect(summary.total.taxableValue, 240.14);
      expect(summary.total.cgst, 4.88);
      expect(summary.total.sgst, 4.88);
      expect(summary.total.igst, 0.00);
      expect(summary.total.totalAmount, 249.90);
      expect(
        AmountInWords.convert(summary.total.totalAmount),
        'Rupees Two Hundred Forty Nine and Ninety Paise Only',
      );
    });

    test('Exempt classification forces 0% GST', () {
      const item = BillItem(
        id: 'e1',
        description: 'Exempt service',
        quantity: 1,
        rate: 500,
        gstPercent: 18,
        gstClassification: 'Exempt',
      );
      final res = GstCalculator.calculateItem(
        item,
        isTaxInclusive: false,
        isInterState: false,
      );
      expect(res.taxableValue, 500.00);
      expect(res.totalTax, 0.00);
      expect(res.totalAmount, 500.00);
    });
  });

  group('QR Product Parser', () {
    test('parses structured JSON QR payload', () {
      final parsed = QrProductParser.parse(
        '{"barcode":"890999","name":"CP Plus Dome","warranty":"2 Years","rate":1800,"gst":18,"hsn":"8525"}',
      );
      expect(parsed.formatLabel, 'JSON');
      expect(parsed.identifier, '890999');
      expect(parsed.description, 'CP Plus Dome');
      expect(parsed.warranty, '2 Years');
      expect(parsed.rate, 1800);
      expect(parsed.gstPercent, 18);
      expect(parsed.hsnCode, '8525');
      expect(parsed.hasStructuredProductData, isTrue);
    });

    test('parses structured key-value QR payload', () {
      final parsed = QrProductParser.parse(
        'CODE:DSK-99; NAME:Dish TV HD Box; WARRANTY:1 Year; RATE:1250; GST:5',
      );
      expect(parsed.formatLabel, 'Key-Value');
      expect(parsed.identifier, 'DSK-99');
      expect(parsed.description, 'Dish TV HD Box');
      expect(parsed.rate, 1250);
      expect(parsed.gstPercent, 5);
    });

    test('does not fabricate details for unrelated plain text QR', () {
      final parsed = QrProductParser.parse(
        'Welcome to Viruthachalam shop offer valid today only',
      );
      expect(parsed.formatLabel, 'Text');
      expect(parsed.identifier, isNull);
      expect(parsed.description, isNull);
      expect(parsed.rate, isNull);
      expect(parsed.hasStructuredProductData, isFalse);
    });
  });

  group('Payment, GSTIN & Auto-Fill', () {
    test('calculates change to return (250 received on 249.90 bill = 0.10)', () {
      final bill = Bill.fromSettings(
        id: 'pay-1',
        billNumber: 'DSK-050',
        billDate: DateTime(2026, 12, 26),
        customerName: 'Ramesh',
        customerPhone: '9876543210',
        customerAddress: '',
        settings: BusinessSettings.defaults(),
        isTaxInclusive: true,
        isInterState: false,
        amountReceived: 250.00,
        items: const [
          BillItem(id: '1', description: 'Item A', quantity: 1, rate: 45.00),
          BillItem(
            id: '2',
            description: 'Item B',
            quantity: 1,
            rate: 204.90,
            gstPercent: 5,
          ),
        ],
      );
      expect(bill.businessGstin, AppDefaults.gstin);
      expect(bill.businessGstin, '33IPZPS9238Q1A0');
      expect(bill.payableTotal, 249.90);
      expect(bill.changeToReturn, 0.10);
      expect(bill.balanceDue, 0.00);
    });

    test('auto-fill populates GST %, HSN, warranty, QR and barcode', () {
      final editor = BillEditorController();
      editor.initNew(
        suggestedBillNumber: 'DSK-001',
        settings: BusinessSettings.defaults(),
      );
      editor.addProduct(
        Product(
          id: 'p1',
          barcode: 'BC-101',
          qrCode: 'QR-101',
          description: 'Hikvision 2MP Bullet',
          warranty: '2 Years',
          hsnCode: '8525',
          rate: 2200,
          gstPercent: 18,
          updatedAt: DateTime(2026, 12, 26),
        ),
      );
      final item = editor.items.first;
      expect(item.barcode, 'BC-101');
      expect(item.qrCode, 'QR-101');
      expect(item.description, 'Hikvision 2MP Bullet');
      expect(item.warranty, '2 Years');
      expect(item.hsnCode, '8525');
      expect(item.gstPercent, 18);
      expect(item.quantity, 1);
    });
  });
}
