import 'package:cloud_firestore/cloud_firestore.dart';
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

  /// Robust date parser accepting DateTime, Timestamp, int, String, or Map
  static DateTime? parseDate(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    if (v is Timestamp) return v.toDate();
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    if (v is String) return DateTime.tryParse(v);
    if (v is Map && v['_seconds'] != null) {
      return DateTime.fromMillisecondsSinceEpoch((v['_seconds'] as num).toInt() * 1000);
    }
    return null;
  }

  /// Format date to readable string
  static String formatDate(dynamic date) {
    final d = parseDate(date);
    if (d == null) return '';
    return DateFormat('d MMM yyyy').format(d);
  }

  /// Format time to 12-hour string (e.g. 10:45 AM)
  static String formatTime(dynamic date) {
    final d = parseDate(date);
    if (d == null) return '';
    return DateFormat('h:mm a').format(d);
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
