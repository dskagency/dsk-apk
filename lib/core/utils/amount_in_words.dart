/// Converts a non-negative rupee amount into Indian English words.
///
/// Example: `1250.50` -> `Rupees One Thousand Two Hundred Fifty and Fifty Paise Only`
class AmountInWords {
  AmountInWords._();

  static const List<String> _ones = <String>[
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];

  static const List<String> _tens = <String>[
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];

  static String convert(double amount) {
    if (!amount.isFinite || amount < 0) {
      return 'Rupees Zero Only';
    }
    final totalPaise = (amount * 100).round();
    final rupees = totalPaise ~/ 100;
    final paise = totalPaise % 100;

    if (rupees == 0 && paise == 0) {
      return 'Rupees Zero Only';
    }

    final rupeeWords = rupees == 0 ? 'Zero' : _convertInteger(rupees);
    if (paise == 0) {
      return 'Rupees $rupeeWords Only';
    }
    final paiseWords = _convertTwoDigits(paise);
    return 'Rupees $rupeeWords and $paiseWords Paise Only';
  }

  static String _convertInteger(int number) {
    final parts = <String>[];
    var remaining = number;

    final crore = remaining ~/ 10000000;
    if (crore > 0) {
      parts.add('${_convertInteger(crore)} Crore');
      remaining %= 10000000;
    }

    final lakh = remaining ~/ 100000;
    if (lakh > 0) {
      parts.add('${_convertTwoDigits(lakh)} Lakh');
      remaining %= 100000;
    }

    final thousand = remaining ~/ 1000;
    if (thousand > 0) {
      parts.add('${_convertTwoDigits(thousand)} Thousand');
      remaining %= 1000;
    }

    final hundred = remaining ~/ 100;
    if (hundred > 0) {
      parts.add('${_ones[hundred]} Hundred');
      remaining %= 100;
    }

    if (remaining > 0) {
      parts.add(_convertTwoDigits(remaining));
    }

    return parts.join(' ').trim();
  }

  static String _convertTwoDigits(int number) {
    if (number < 20) {
      return _ones[number];
    }
    final ten = number ~/ 10;
    final one = number % 10;
    if (one == 0) {
      return _tens[ten];
    }
    return '${_tens[ten]} ${_ones[one]}';
  }
}
