import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static final DateFormat _billDate = DateFormat('dd-MM-yyyy');
  static final DateFormat _dayName = DateFormat('EEEE');
  static final DateFormat _timeOnly = DateFormat('hh:mm a');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy');
  static final DateFormat _displayDateTime = DateFormat('dd MMM yyyy, hh:mm a');

  /// Standard bill date format (e.g., `26-12-2026`).
  static String formatBillDate(DateTime date) => _billDate.format(date);

  /// Weekday name (e.g., `Saturday`).
  static String formatDayName(DateTime date) => _dayName.format(date);

  /// Local time (e.g., `12:30 PM`).
  static String formatTime(DateTime date) => _timeOnly.format(date);

  /// Month label for reports (e.g., `December 2026`).
  static String formatMonthYear(DateTime date) => _monthYear.format(date);

  static String formatDateTime(DateTime date) => _displayDateTime.format(date);
}
