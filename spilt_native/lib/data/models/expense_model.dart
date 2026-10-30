import 'package:cloud_firestore/cloud_firestore.dart';
import 'message_model.dart';

class ExpenseModel {
  final String id;
  final String splitName;
  final double myShare;
  final double total;
  final String splitType;
  final String note;
  final bool isCustom;
  final String createdByName;
  final List<String> allParticipants;
  final List<SplitItem> items;
  final DateTime? createdAt;

  ExpenseModel({
    required this.id,
    required this.splitName,
    required this.myShare,
    this.total = 0.0,
    this.splitType = '',
    this.note = '',
    this.isCustom = false,
    this.createdByName = '',
    this.allParticipants = const [],
    this.items = const [],
    this.createdAt,
  });

  factory ExpenseModel.fromCustomExpense(DocumentSnapshot doc) {
    try {
      final data = doc.data() as Map<String, dynamic>? ?? {};

      DateTime? parseDate(dynamic val) {
        if (val == null) return null;
        if (val is Timestamp) return val.toDate();
        if (val is DateTime) return val;
        if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
        if (val is String) return DateTime.tryParse(val);
        return null;
      }

      double parseDouble(dynamic val) {
        if (val == null) return 0.0;
        if (val is num) return val.toDouble();
        if (val is String) return double.tryParse(val) ?? 0.0;
        return 0.0;
      }

      final share = parseDouble(data['myShare'] ?? data['amount']);

      return ExpenseModel(
        id: doc.id,
        splitName: data['splitName'] as String? ?? 'Expense',
        myShare: share,
        total: share,
        splitType: '',
        note: data['note'] as String? ?? '',
        isCustom: true,
        createdAt: parseDate(data['createdAt']),
      );
    } catch (_) {
      return ExpenseModel(
        id: doc.id,
        splitName: 'Expense',
        myShare: 0.0,
        isCustom: true,
      );
    }
  }

  factory ExpenseModel.fromSplit(DocumentSnapshot doc, String myUid) {
    try {
      final data = doc.data() as Map<String, dynamic>? ?? {};

      double parseDouble(dynamic val) {
        if (val == null) return 0.0;
        if (val is num) return val.toDouble();
        if (val is String) return double.tryParse(val) ?? 0.0;
        return 0.0;
      }

      DateTime? parseDate(dynamic val) {
        if (val == null) return null;
        if (val is Timestamp) return val.toDate();
        if (val is DateTime) return val;
        if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
        if (val is String) return DateTime.tryParse(val);
        return null;
      }

      final rawDetails = data['splitDetails'];
      double share = 0.0;
      if (rawDetails is Map) {
        share = parseDouble(rawDetails[myUid]);
      }

      final total = parseDouble(data['total']);
      final splitType = data['splitType'] as String? ?? 'equal';

      final List<SplitItem> itemsList = [];
      final rawItems = data['items'];
      if (rawItems is List) {
        for (final i in rawItems) {
          if (i is Map) {
            itemsList.add(SplitItem.fromMap(Map<String, dynamic>.from(i)));
          }
        }
      }

      final List<String> participantsList = [];
      final rawParticipants = data['participants'] ?? data['allParticipants'];
      if (rawParticipants is List) {
        for (final p in rawParticipants) {
          if (p != null) participantsList.add(p.toString());
        }
      }

      return ExpenseModel(
        id: doc.id,
        splitName: data['splitName'] as String? ?? 'Split',
        myShare: share,
        total: total,
        splitType: splitType,
        note: data['note'] as String? ?? '',
        isCustom: false,
        createdByName: data['createdByName'] as String? ?? '',
        allParticipants: participantsList,
        items: itemsList,
        createdAt: parseDate(data['createdAt']),
      );
    } catch (_) {
      return ExpenseModel(
        id: doc.id,
        splitName: 'Split',
        myShare: 0.0,
        isCustom: false,
      );
    }
  }
}
