import 'package:cloud_firestore/cloud_firestore.dart';

class FriendRequestModel {
  final String id;
  final String fromUid;
  final String toUid;
  final String fromName;
  final String fromPhoto;
  final String fromPhone;
  final String status;
  final DateTime? createdAt;

  FriendRequestModel({
    required this.id,
    required this.fromUid,
    required this.toUid,
    required this.fromName,
    this.fromPhoto = '',
    this.fromPhone = '',
    this.status = 'pending',
    this.createdAt,
  });

  factory FriendRequestModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    DateTime? created;
    final ts = data['createdAt'];
    if (ts is Timestamp) {
      created = ts.toDate();
    }

    return FriendRequestModel(
      id: doc.id,
      fromUid: data['fromUid'] as String? ?? '',
      toUid: data['toUid'] as String? ?? '',
      fromName: data['fromName'] as String? ?? 'User',
      fromPhoto: data['fromPhoto'] as String? ?? '',
      fromPhone: data['fromPhone'] as String? ?? '',
      status: data['status'] as String? ?? 'pending',
      createdAt: created,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fromUid': fromUid,
      'toUid': toUid,
      'fromName': fromName,
      'fromPhoto': fromPhoto,
      'fromPhone': fromPhone,
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
