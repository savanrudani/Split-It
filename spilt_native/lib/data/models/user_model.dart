import 'package:cloud_firestore/cloud_firestore.dart';

class UpiEntry {
  final String id;
  final String label;
  final bool active;

  UpiEntry({
    required this.id,
    required this.label,
    this.active = false,
  });

  factory UpiEntry.fromMap(Map<String, dynamic> map) {
    return UpiEntry(
      id: map['id'] as String? ?? '',
      label: map['label'] as String? ?? 'Primary',
      active: map['active'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'label': label,
      'active': active,
    };
  }

  UpiEntry copyWith({String? id, String? label, bool? active}) {
    return UpiEntry(
      id: id ?? this.id,
      label: label ?? this.label,
      active: active ?? this.active,
    );
  }
}

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String photo;
  final String phone;
  final String upi;
  final List<UpiEntry> upiIds;
  final String? defaultApp;
  final bool askEachTime;
  final DateTime? createdAt;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.photo = '',
    this.phone = '',
    this.upi = '',
    this.upiIds = const [],
    this.defaultApp,
    this.askEachTime = true,
    this.createdAt,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawUpiIds = data['upiIds'] as List<dynamic>? ?? [];
    final List<UpiEntry> upiList = rawUpiIds
        .map((e) => UpiEntry.fromMap(e as Map<String, dynamic>))
        .toList();

    DateTime? created;
    final ts = data['createdAt'];
    if (ts is Timestamp) {
      created = ts.toDate();
    }

    return UserModel(
      uid: doc.id,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      photo: data['photo'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      upi: data['upi'] as String? ?? '',
      upiIds: upiList,
      defaultApp: data['defaultApp'] as String?,
      askEachTime: data['askEachTime'] as bool? ?? true,
      createdAt: created,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'photo': photo,
      'phone': phone,
      'upi': upi,
      'upiIds': upiIds.map((u) => u.toMap()).toList(),
      if (defaultApp != null) 'defaultApp': defaultApp,
      'askEachTime': askEachTime,
    };
  }

  Map<String, dynamic> toJsonMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'photo': photo,
      'phone': phone,
      'upi': upi,
      'upiIds': upiIds.map((u) => u.toMap()).toList(),
      if (defaultApp != null) 'defaultApp': defaultApp,
      'askEachTime': askEachTime,
      if (createdAt != null) 'createdAt': createdAt!.millisecondsSinceEpoch,
    };
  }

  factory UserModel.fromJsonMap(Map<String, dynamic> data) {
    final rawUpiIds = data['upiIds'] as List<dynamic>? ?? [];
    final List<UpiEntry> upiList = rawUpiIds
        .map((e) => UpiEntry.fromMap(e as Map<String, dynamic>))
        .toList();

    DateTime? created;
    final ts = data['createdAt'];
    if (ts is int) {
      created = DateTime.fromMillisecondsSinceEpoch(ts);
    }

    return UserModel(
      uid: data['uid'] as String? ?? '',
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      photo: data['photo'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      upi: data['upi'] as String? ?? '',
      upiIds: upiList,
      defaultApp: data['defaultApp'] as String?,
      askEachTime: data['askEachTime'] as bool? ?? true,
      createdAt: created,
    );
  }

  UserModel copyWith({
    String? name,
    String? email,
    String? photo,
    String? phone,
    String? upi,
    List<UpiEntry>? upiIds,
    String? defaultApp,
    bool? askEachTime,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      photo: photo ?? this.photo,
      phone: phone ?? this.phone,
      upi: upi ?? this.upi,
      upiIds: upiIds ?? this.upiIds,
      defaultApp: defaultApp ?? this.defaultApp,
      askEachTime: askEachTime ?? this.askEachTime,
      createdAt: createdAt,
    );
  }
}
