import 'package:cloud_firestore/cloud_firestore.dart';

class SplitItem {
  final String name;
  final double price;

  SplitItem({required this.name, required this.price});

  factory SplitItem.fromMap(dynamic raw) {
    if (raw == null) return SplitItem(name: '', price: 0.0);
    if (raw is! Map) {
      return SplitItem(name: raw.toString(), price: 0.0);
    }
    final map = raw;
    final name = (map['name'] ?? map['item'] ?? map['title'] ?? map['label'] ?? map['desc'])?.toString() ?? '';

    double price = 0.0;
    final rawPrice = map['price'] ?? map['amount'] ?? map['cost'] ?? map['value'];
    if (rawPrice is num) {
      price = rawPrice.toDouble();
    } else if (rawPrice is String) {
      price = double.tryParse(rawPrice) ?? 0.0;
    }
    return SplitItem(
      name: name,
      price: price,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'price': price,
    };
  }
}

class MessageModel {
  final String id;
  final String type; // text, split, pendingPayment, payment, paymentRequest, moneyRequest, deleteRequest
  final String senderUid;
  final String senderName;
  final String? receiverUid;
  final String? receiverName;
  final String? text;
  final double? amount;
  final String? upi;
  final String? note;
  final String? status; // pending, confirmed, approved, declined
  final bool disputed;
  final String? disputeText;
  final String? confirmedByUid;
  final String? confirmedByName;
  final String? method; // cash or online
  final String? splitName;
  final String? splitDocId;
  final List<SplitItem> items;
  final double? total;
  final String? splitType; // equal, custom+equal, custom
  final List<String> allParticipants;
  final double? myShare;
  final double? friendShare;
  final double? creatorShare;
  final double? newPending;
  final List<String> deletedFor;
  final String? targetMsgId;
  final String? targetType;
  final String? targetLabel;
  final String? reason;
  final bool? approved;
  final DateTime? createdAt;

  MessageModel({
    required this.id,
    required this.type,
    required this.senderUid,
    required this.senderName,
    this.receiverUid,
    this.receiverName,
    this.text,
    this.amount,
    this.upi,
    this.note,
    this.status,
    this.disputed = false,
    this.disputeText,
    this.confirmedByUid,
    this.confirmedByName,
    this.method,
    this.splitName,
    this.splitDocId,
    this.items = const [],
    this.total,
    this.splitType,
    this.allParticipants = const [],
    this.myShare,
    this.friendShare,
    this.creatorShare,
    this.newPending,
    this.deletedFor = const [],
    this.targetMsgId,
    this.targetType,
    this.targetLabel,
    this.reason,
    this.approved,
    this.createdAt,
  });

  factory MessageModel.fromFirestore(DocumentSnapshot doc) {
    try {
      final data = doc.data() as Map<String, dynamic>? ?? {};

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

      final List<String> participantsList = [];
      final rawParticipants = data['allParticipants'] ?? data['participants'];
      if (rawParticipants is List) {
        for (final p in rawParticipants) {
          if (p != null) participantsList.add(p.toString());
        }
      }

      final List<String> deletedForList = [];
      final rawDeletedFor = data['deletedFor'];
      if (rawDeletedFor is List) {
        for (final d in rawDeletedFor) {
          if (d != null) deletedForList.add(d.toString());
        }
      }

      double? parseDouble(dynamic val) {
        if (val == null) return null;
        if (val is num) return val.toDouble();
        if (val is String) return double.tryParse(val);
        return null;
      }

      DateTime? parseDate(dynamic val) {
        if (val == null) return null;
        if (val is Timestamp) return val.toDate();
        if (val is DateTime) return val;
        if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
        if (val is String) return DateTime.tryParse(val);
        return null;
      }

      return MessageModel(
        id: doc.id,
        type: data['type']?.toString() ?? 'text',
        senderUid: data['senderUid']?.toString() ?? '',
        senderName: data['senderName']?.toString() ?? '',
        receiverUid: data['receiverUid']?.toString(),
        receiverName: data['receiverName']?.toString(),
        text: data['text']?.toString(),
        amount: parseDouble(data['amount']),
        upi: data['upi']?.toString(),
        note: data['note']?.toString(),
        status: data['status']?.toString(),
        disputed: data['disputed'] == true || data['disputed'] == 'true',
        disputeText: data['disputeText']?.toString(),
        confirmedByUid: data['confirmedByUid']?.toString(),
        confirmedByName: data['confirmedByName']?.toString(),
        method: data['method']?.toString(),
        splitName: data['splitName']?.toString(),
        splitDocId: data['splitDocId']?.toString(),
        items: itemsList,
        total: parseDouble(data['total']),
        splitType: data['splitType']?.toString(),
        allParticipants: participantsList,
        myShare: parseDouble(data['myShare']),
        friendShare: parseDouble(data['friendShare']),
        creatorShare: parseDouble(data['creatorShare']),
        newPending: parseDouble(data['newPending']),
        deletedFor: deletedForList,
        targetMsgId: data['targetMsgId']?.toString(),
        targetType: data['targetType']?.toString(),
        targetLabel: data['targetLabel']?.toString(),
        reason: data['reason']?.toString(),
        approved: data['approved'] == true || data['approved'] == 'true'
            ? true
            : (data['approved'] == false || data['approved'] == 'false' ? false : null),
        createdAt: parseDate(data['createdAt']),
      );
    } catch (e) {
      return MessageModel(
        id: doc.id,
        type: 'text',
        senderUid: '',
        senderName: '',
        text: '[Error loading message]',
      );
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'senderUid': senderUid,
      'senderName': senderName,
      if (receiverUid != null) 'receiverUid': receiverUid,
      if (receiverName != null) 'receiverName': receiverName,
      if (text != null) 'text': text,
      if (amount != null) 'amount': amount,
      if (upi != null) 'upi': upi,
      if (note != null) 'note': note,
      if (status != null) 'status': status,
      if (disputed) 'disputed': disputed,
      if (disputeText != null) 'disputeText': disputeText,
      if (confirmedByUid != null) 'confirmedByUid': confirmedByUid,
      if (confirmedByName != null) 'confirmedByName': confirmedByName,
      if (method != null) 'method': method,
      if (splitName != null) 'splitName': splitName,
      if (splitDocId != null) 'splitDocId': splitDocId,
      if (items.isNotEmpty) 'items': items.map((i) => i.toMap()).toList(),
      if (total != null) 'total': total,
      if (splitType != null) 'splitType': splitType,
      if (allParticipants.isNotEmpty) 'allParticipants': allParticipants,
      if (myShare != null) 'myShare': myShare,
      if (friendShare != null) 'friendShare': friendShare,
      if (creatorShare != null) 'creatorShare': creatorShare,
      if (newPending != null) 'newPending': newPending,
      if (deletedFor.isNotEmpty) 'deletedFor': deletedFor,
      if (targetMsgId != null) 'targetMsgId': targetMsgId,
      if (targetType != null) 'targetType': targetType,
      if (targetLabel != null) 'targetLabel': targetLabel,
      if (reason != null) 'reason': reason,
      if (approved != null) 'approved': approved,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
