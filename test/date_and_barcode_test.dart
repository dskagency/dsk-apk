import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/core/utils/date_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/models/product.dart';
import 'package:dsk_bill_app/presentation/state/bill_editor_controller.dart';

void main() {
  test('DateFormatter returns exact dd-MM-yyyy date and weekday name', () {
    final dt = DateTime(2026, 12, 26, 14, 30);
    expect(DateFormatter.formatBillDate(dt), '26-12-2026');
    expect(DateFormatter.formatDayName(dt), 'Saturday');
  });

  test('Product barcode auto-fill and duplicate scan QTY increment work', () {
    final editor = BillEditorController();
    final settings = BusinessSettings.defaults();
    editor.initNew(suggestedBillNumber: 'DSK-001', settings: settings);

    final cctv = Product(
      id: 'p1',
      barcode: '8901234567890',
      description: 'CCTV Camera',
      warranty: '1 Year',
      rate: 1500,
      updatedAt: DateTime(2026, 12, 26),
    );

    // First scan fills the bill
    final inc1 = editor.addProduct(cctv, incrementIfDuplicate: true);
    expect(inc1, isFalse);
    expect(editor.items.length, 1);
    expect(editor.items.first.description, 'CCTV Camera');
    expect(editor.items.first.warranty, '1 Year');
    expect(editor.items.first.quantity, 1);
    expect(editor.items.first.rate, 1500);
    expect(editor.items.first.amount, 1500);

    // Second scan increments quantity to 2
    final inc2 = editor.addProduct(cctv, incrementIfDuplicate: true);
    expect(inc2, isTrue);
    expect(editor.items.length, 1);
    expect(editor.items.first.quantity, 2);
    expect(editor.items.first.amount, 3000);

    // Combine with manual entry row
    editor.addItemRow();
    final manualId = editor.items.last.id;
    editor.updateItemDescription(manualId, 'Installation Service');
    editor.updateItemWarranty(manualId, '30 Days');
    editor.updateItemQuantity(manualId, '1');
    editor.updateItemRate(manualId, '500');

    expect(editor.items.length, 2);
    expect(editor.grandTotal, 3500);
  });

  test('Editing an old bill preserves its original date and business snapshot',
      () {
    final oldDate = DateTime(2025, 5, 10);
    final oldBill = Bill(
      id: 'old-1',
      billNumber: 'DSK-005',
      billDate: oldDate,
      customerName: 'Old Customer',
      customerAddress: 'Viruthachalam',
      items: const [
        BillItem(
          id: 'i1',
          description: 'Dish TV Box',
          warranty: '1 Year',
          quantity: 1,
          rate: 1200,
        ),
      ],
      companyName: 'DSK AGENCY IT & SECURITY SOLUTION',
      ownerName: 'Suresh Kumar.D MA,BED...',
      designation: 'Dish TV Distributor',
      businessAddress: 'Original Address',
      businessPhone: '7092660026, 8220031400',
      website: 'https://dskagency.github.io/dskagency/',
      createdAt: oldDate,
      updatedAt: oldDate,
    );

    final newSettings = BusinessSettings.defaults().copyWith(
      businessAddress: 'New Future Address',
    );
    final editor = BillEditorController();
    editor.initFromBill(oldBill, asNew: false);

    final updated = editor.buildBill(
      settings: newSettings,
      isDraft: false,
      originalBill: oldBill,
    );

    expect(updated.billDate, oldDate);
    expect(updated.businessAddress, 'Original Address');
  });
}
