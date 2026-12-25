import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static final DateFormat _billDate = DateFormat('dd/MM/yyyy');
  static final DateFormat _displayDateTime = DateFormat('dd MMM yyyy, hh:mm a');

  static String formatBillDate(DateTime date) => _billDate.format(date);

  static String formatDateTime(DateTime date) => _displayDateTime.format(date);
}
