import 'package:cloud_firestore/cloud_firestore.dart';
import 'message_model.dart';

class SplitModel {
  final String id;
  final String splitName;
  final String createdBy;
  final String createdByName;
  final String note;
  final List<String> participants;
  final Map<String, double> splitDetails;
  final double total;
  final List<SplitItem> items;
  final String splitType;
  final List<String> hiddenForExpenses;
  final Map<String, double> extraAmounts;
  final DateTime? createdAt;
  final String identifierColor;
  final String category;

  SplitModel({
    required this.id,
    required this.splitName,
    required this.createdBy,
    required this.createdByName,
    this.note = '',
    this.participants = const [],
    this.splitDetails = const {},
    required this.total,
    this.items = const [],
    required this.splitType,
    this.hiddenForExpenses = const [],
    this.extraAmounts = const {},
    this.createdAt,
    this.identifierColor = '',
    this.category = '',
  });

  factory SplitModel.fromFirestore(DocumentSnapshot doc) {
    try {
      final data = doc.data() as Map<String, dynamic>? ?? {};

      double parseDouble(dynamic val) {
        if (val == null) return 0.0;
        if (val is num) return val.toDouble();
        if (val is String) return double.tryParse(val) ?? 0.0;
        return 0.0;
      }

      DateTime? parseDate(dynamic val) {
        if (val == null) {
          final y = (data['year'] as num?)?.toInt();
          final m = (data['month'] as num?)?.toInt();
          if (y != null && m != null) {
            return DateTime(y, m);
          }
          return null;
        }
        if (val is Timestamp) return val.toDate();
        if (val is DateTime) return val;
        if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
        if (val is String) return DateTime.tryParse(val);
        return null;
      }

      final List<String> participantsList = [];
      final rawParticipants = data['participants'] ?? data['allParticipants'];
      if (rawParticipants is List) {
        for (final p in rawParticipants) {
          if (p != null) participantsList.add(p.toString());
        }
      }

      final detailsMap = <String, double>{};
      final rawDetails = data['splitDetails'];
      if (rawDetails is Map) {
        rawDetails.forEach((k, v) {
          if (k != null) detailsMap[k.toString()] = parseDouble(v);
        });
      }

      final List<SplitItem> itemsList = [];
      final rawItems = data['items'];
      if (rawItems is List) {
        for (final i in rawItems) {
          try {
            itemsList.add(SplitItem.fromMap(i));
          } catch (_) {}
        }
      } else if (rawItems is Map) {
        rawItems.forEach((k, v) {
          try {
            if (v is Map) {
              itemsList.add(SplitItem.fromMap(v));
            } else {
              final p = v is num ? v.toDouble() : (double.tryParse(v.toString()) ?? 0.0);
              itemsList.add(SplitItem(name: k.toString(), price: p));
            }
          } catch (_) {}
        });
      }

      final List<String> hiddenList = [];
      final rawHidden = data['hiddenForExpenses'];
      if (rawHidden is List) {
        for (final h in rawHidden) {
          if (h != null) hiddenList.add(h.toString());
        }
      }

      final extraMap = <String, double>{};
      final rawExtra = data['extraAmounts'];
      if (rawExtra is Map) {
        rawExtra.forEach((k, v) {
          if (k != null) extraMap[k.toString()] = parseDouble(v);
        });
      }

      return SplitModel(
        id: doc.id,
        splitName: data['splitName'] as String? ?? '',
        createdBy: data['createdBy'] as String? ?? '',
        createdByName: data['createdByName'] as String? ?? '',
        note: data['note'] as String? ?? '',
        participants: participantsList,
        splitDetails: detailsMap,
        total: parseDouble(data['total']),
        items: itemsList,
        splitType: data['splitType'] as String? ?? 'equal',
        hiddenForExpenses: hiddenList,
        extraAmounts: extraMap,
        createdAt: parseDate(data['createdAt']),
        identifierColor: data['identifierColor'] as String? ?? '',
        category: data['category'] as String? ?? '',
      );
    } catch (_) {
      return SplitModel(
        id: doc.id,
        splitName: '',
        createdBy: '',
        createdByName: '',
        total: 0.0,
        splitType: 'equal',
        identifierColor: '',
        category: '',
      );
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'splitName': splitName,
      'createdBy': createdBy,
      'createdByName': createdByName,
      'note': note,
      'participants': participants,
      'splitDetails': splitDetails,
      'extraAmounts': extraAmounts,
      'total': total,
      'items': items.map((i) => i.toMap()).toList(),
      'splitType': splitType,
      'hiddenForExpenses': hiddenForExpenses,
      'identifierColor': identifierColor,
      'category': category,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
