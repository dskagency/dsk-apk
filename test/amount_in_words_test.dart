import 'package:flutter_test/flutter_test.dart';

import 'package:dsk_bill_app/core/utils/amount_in_words.dart';

void main() {
  group('AmountInWords', () {
    test('handles zero', () {
      expect(AmountInWords.convert(0), 'Rupees Zero Only');
    });

    test('handles whole rupees in Indian numbering system', () {
      expect(
        AmountInWords.convert(1250),
        'Rupees One Thousand Two Hundred Fifty Only',
      );
      expect(
        AmountInWords.convert(150000),
        'Rupees One Lakh Fifty Thousand Only',
      );
    });

    test('handles paise correctly', () {
      expect(
        AmountInWords.convert(500.75),
        'Rupees Five Hundred and Seventy Five Paise Only',
      );
    });
  });
}
