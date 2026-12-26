import 'package:intl/intl.dart';

/// Consistent formatting for currency ("Rs 66,795") and dates across the app.
class AppFormatters {
  AppFormatters._();

  static final NumberFormat _numberFormat = NumberFormat('#,##0');
  static final DateFormat _fullDate = DateFormat('MMM d, yyyy');
  static final DateFormat _shortDate = DateFormat('MMM d');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy');
  static final DateFormat _shortMonth = DateFormat('MMM');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  static String formatRupees(int amount) => 'Rs ${_numberFormat.format(amount)}';

  static String formatNumber(int value) => _numberFormat.format(value);

  static String formatCompactAmount(int amount) {
    if (amount >= 100000) {
      return '${(amount / 1000).toStringAsFixed(0)}k';
    }
    if (amount >= 1000) {
      final k = amount / 1000;
      return k == k.roundToDouble()
          ? '${k.toInt()}k'
          : '${k.toStringAsFixed(1)}k';
    }
    return '$amount';
  }

  static String formatDate(DateTime date) => _fullDate.format(date);

  static String formatShortDate(DateTime date) => _shortDate.format(date);

  static String formatMonthYear(DateTime date) => _monthYear.format(date);

  static String formatShortMonth(DateTime date) => _shortMonth.format(date);

  static String formatTime(DateTime date) => _timeFormat.format(date);
}
