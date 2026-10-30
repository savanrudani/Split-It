import 'package:flutter_test/flutter_test.dart';
import 'package:splitit/core/utils/chat_id.dart';
import 'package:splitit/core/utils/formatters.dart';

void main() {
  group('SpiltPay Native Logic Tests', () {
    test('chatId is deterministic regardless of uid order', () {
      expect(getChatId('userA', 'userB'), equals('userA_userB'));
      expect(getChatId('userB', 'userA'), equals('userA_userB'));
      expect(getChatId('xyz999', 'abc111'), equals('abc111_xyz999'));
    });

    test('phone normalization slices last 10 digits', () {
      expect(Formatters.normalizePhone('+91 98765 43210'), equals('9876543210'));
      expect(Formatters.normalizePhone('09876543210'), equals('9876543210'));
      expect(Formatters.normalizePhone('9876543210'), equals('9876543210'));
      expect(Formatters.normalizePhone('12345'), equals('12345'));
    });

    test('currency formatting handles Indian rupee layout', () {
      expect(Formatters.currency(500), equals('₹500.00'));
      expect(Formatters.currency(1234.5), equals('₹1,234.50'));
      expect(Formatters.currency(150, showSign: true), equals('+₹150.00'));
      expect(Formatters.currency(-75.25, showSign: true), equals('-₹75.25'));
    });
  });
}
