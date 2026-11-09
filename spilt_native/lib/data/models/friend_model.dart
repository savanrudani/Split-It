import 'package:cloud_firestore/cloud_firestore.dart';
import 'user_model.dart';

class FriendModel {
  final String uid;
  final String name;
  final String phone;
  final String photo;
  final String upi;
  final List<UpiEntry> upiIds;
  final DateTime? addedAt;

  FriendModel({
    required this.uid,
    required this.name,
    this.phone = '',
    this.photo = '',
    this.upi = '',
    this.upiIds = const [],
    this.addedAt,
  });

  factory FriendModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawUpiIds = data['upiIds'] as List<dynamic>? ?? [];
    final upiList = rawUpiIds
        .map((e) => UpiEntry.fromMap(e as Map<String, dynamic>))
        .toList();

    DateTime? added;
    final ts = data['addedAt'];
    if (ts is Timestamp) {
      added = ts.toDate();
    }

    return FriendModel(
      uid: data['uid'] as String? ?? doc.id,
      name: data['name'] as String? ?? 'Friend',
      phone: data['phone'] as String? ?? '',
      photo: data['photo'] as String? ?? '',
      upi: data['upi'] as String? ?? '',
      upiIds: upiList,
      addedAt: added,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'phone': phone,
      'photo': photo,
      'upi': upi,
      'upiIds': upiIds.map((u) => u.toMap()).toList(),
      'addedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toJsonMap() {
    return {
      'uid': uid,
      'name': name,
      'phone': phone,
      'photo': photo,
      'upi': upi,
      'upiIds': upiIds.map((u) => u.toMap()).toList(),
      if (addedAt != null) 'addedAt': addedAt!.millisecondsSinceEpoch,
    };
  }

  factory FriendModel.fromJsonMap(Map<String, dynamic> data) {
    final rawUpiIds = data['upiIds'] as List<dynamic>? ?? [];
    final upiList = rawUpiIds
        .map((e) => UpiEntry.fromMap(e as Map<String, dynamic>))
        .toList();

    DateTime? added;
    final ms = data['addedAt'];
    if (ms is int) {
      added = DateTime.fromMillisecondsSinceEpoch(ms);
    }

    return FriendModel(
      uid: data['uid'] as String? ?? '',
      name: data['name'] as String? ?? 'Friend',
      phone: data['phone'] as String? ?? '',
      photo: data['photo'] as String? ?? '',
      upi: data['upi'] as String? ?? '',
      upiIds: upiList,
      addedAt: added,
    );
  }

  FriendModel copyWith({
    String? name,
    String? phone,
    String? photo,
    String? upi,
    List<UpiEntry>? upiIds,
  }) {
    return FriendModel(
      uid: uid,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      photo: photo ?? this.photo,
      upi: upi ?? this.upi,
      upiIds: upiIds ?? this.upiIds,
      addedAt: addedAt,
    );
  }
}
