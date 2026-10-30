import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  /// Normalize phone to last 10 digits
  static String normalizePhone(String? phone) {
    if (phone == null) return '';
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
  }

  /// Format money as ₹123.45
  static String currency(num? amount, {bool showSign = false, bool absolute = false}) {
    if (amount == null) return '₹0.00';
    final num absVal = amount.abs();
    final formatted = NumberFormat('#,##,##0.00', 'en_IN').format(absVal);
    if (showSign && amount > 0.009) {
      return '+₹$formatted';
    } else if (showSign && amount < -0.009) {
      return '-₹$formatted';
    }
    return absolute || amount >= 0 ? '₹$formatted' : '-₹$formatted';
  }

  /// Format date to readable string
  static String formatDate(DateTime? date) {
    if (date == null) return '';
    return DateFormat('d MMM yyyy').format(date);
  }

  /// Format time to 12-hour string (e.g. 10:45 AM)
  static String formatTime(DateTime? date) {
    if (date == null) return '';
    return DateFormat('h:mm a').format(date);
  }

  /// Title case converter
  static String toTitleCase(String str) {
    if (str.isEmpty) return str;
    return str.split(' ').map((word) {
      if (word.isEmpty) return word;
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }
}
