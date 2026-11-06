import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/chat_id.dart';
import '../models/friend_model.dart';
import '../models/friend_request_model.dart';
import '../models/message_model.dart';
import '../models/split_model.dart';
import '../models/expense_model.dart';
import '../models/user_model.dart';
import 'fcm_service.dart';

class FirestoreService {
  static final FirestoreService instance = FirestoreService._();
  FirestoreService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Fetch single user profile
  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    } catch (_) {
      return null;
    }
  }

  // ─── Friends ────────────────────────────────────────────────────────────────

  List<FriendModel>? _cachedFriends;
  List<FriendModel>? get cachedFriends => _cachedFriends;

  /// Clear in-memory caches upon sign-out
  void clearCache() {
    _cachedFriends = null;
  }

  /// Pre-warm and cache friends during startup so Home renders instantly on frame 0
  Future<List<FriendModel>> prewarmFriends(String uid) async {
    try {
      final snap = await _db
          .collection('users')
          .doc(uid)
          .collection('friends')
          .get()
          .timeout(const Duration(seconds: 3));
      final list = snap.docs.map((doc) => FriendModel.fromFirestore(doc)).toList();
      if (list.isEmpty) {
        _cachedFriends = [];
        return [];
      }

      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      // Store cached friends immediately so frame 0 has real data!
      _cachedFriends = list;

      // In the background, enrich any updated UPIs/names/photos without blocking startup
      unawaited(() async {
        try {
          final enriched = await Future.wait(list.map((f) async {
            try {
              final uDoc = await _db.collection('users').doc(f.uid).get();
              if (uDoc.exists && uDoc.data() != null) {
                final data = uDoc.data()!;
                final rawUpiIds = data['upiIds'] as List<dynamic>? ?? [];
                final upiList = rawUpiIds
                    .map((e) => UpiEntry.fromMap(e as Map<String, dynamic>))
                    .toList();
                return f.copyWith(
                  name: data['name'] as String? ?? f.name,
                  phone: data['phone'] as String? ?? f.phone,
                  photo: data['photo'] as String? ?? f.photo,
                  upi: data['upi'] as String? ?? f.upi,
                  upiIds: upiList.isNotEmpty ? upiList : f.upiIds,
                );
              }
            } catch (_) {}
            return f;
          })).timeout(const Duration(seconds: 4));

          enriched.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          _cachedFriends = enriched;
        } catch (_) {}
      }());

      return list;
    } catch (_) {
      return [];
    }
  }

  /// Real-time friends list for a user.
  /// Enriches profiles from users/{friendUid} so name/photo/upi changes update automatically.
  Stream<List<FriendModel>> friendsStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('friends')
        .snapshots()
        .asyncMap((snap) async {
      final list = snap.docs.map((doc) => FriendModel.fromFirestore(doc)).toList();
      if (list.isEmpty) {
        _cachedFriends = [];
        return [];
      }

      final enriched = await Future.wait(list.map((f) async {
        try {
          final uDoc = await _db.collection('users').doc(f.uid).get();
          if (uDoc.exists && uDoc.data() != null) {
            final data = uDoc.data()!;
            final rawUpiIds = data['upiIds'] as List<dynamic>? ?? [];
            final upiList = rawUpiIds
                .map((e) => UpiEntry.fromMap(e as Map<String, dynamic>))
                .toList();
            return f.copyWith(
              name: data['name'] as String? ?? f.name,
              phone: data['phone'] as String? ?? f.phone,
              photo: data['photo'] as String? ?? f.photo,
              upi: data['upi'] as String? ?? f.upi,
              upiIds: upiList.isNotEmpty ? upiList : f.upiIds,
            );
          }
        } catch (_) {}
        return f;
      }));

      enriched.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _cachedFriends = enriched;
      return enriched;
    });
  }

  /// Add a friend to both users' subcollections
  Future<void> addFriend(
    String myUid,
    UserModel myProfile,
    String friendUid,
    UserModel friendProfile,
  ) async {
    final batch = _db.batch();
    final myFriendRef =
        _db.collection('users').doc(myUid).collection('friends').doc(friendUid);
    final theirFriendRef =
        _db.collection('users').doc(friendUid).collection('friends').doc(myUid);

    batch.set(myFriendRef, {
      'uid': friendUid,
      'name': friendProfile.name,
      'phone': friendProfile.phone,
      'photo': friendProfile.photo,
      'upi': friendProfile.upi,
      'addedAt': FieldValue.serverTimestamp(),
    });

    batch.set(theirFriendRef, {
      'uid': myUid,
      'name': myProfile.name,
      'phone': myProfile.phone,
      'photo': myProfile.photo,
      'upi': myProfile.upi,
      'addedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  /// Remove friend from both sides and clear chat messages
  Future<void> removeFriend(String myUid, String friendUid) async {
    final sw = Stopwatch()..start();
    final cid = getChatId(myUid, friendUid);
    debugPrint('[removeFriend] >>> START deleting friend: $friendUid (cid: $cid)');

    // 1. Immediately delete my friend document so the UI updates instantly (< 150ms)
    try {
      await _db
          .collection('users')
          .doc(myUid)
          .collection('friends')
          .doc(friendUid)
          .delete()
          .timeout(const Duration(seconds: 4));
      debugPrint('[removeFriend] Primary friend doc deleted in ${sw.elapsedMilliseconds}ms');
    } catch (e) {
      debugPrint('[removeFriend] Error deleting primary friend doc: $e');
    }

    // 2. Perform secondary cleanup (their friend doc and chat history) asynchronously
    // so the UI is never blocked by cross-user timeouts or message batching
    unawaited(() async {
      final bgSw = Stopwatch()..start();
      try {
        await _db
            .collection('users')
            .doc(friendUid)
            .collection('friends')
            .doc(myUid)
            .delete()
            .timeout(const Duration(seconds: 4));
        debugPrint('[removeFriend-bg] Their friend doc deleted in ${bgSw.elapsedMilliseconds}ms');
      } catch (e) {
        debugPrint('[removeFriend-bg] Their friend doc delete failed/timed out: $e');
      }

      try {
        final msgs = await _db
            .collection('chats')
            .doc(cid)
            .collection('messages')
            .get()
            .timeout(const Duration(seconds: 4));
        debugPrint('[removeFriend-bg] Fetched ${msgs.docs.length} msgs');

        if (msgs.docs.isNotEmpty) {
          final chunks = <List<QueryDocumentSnapshot>>[];
          for (var i = 0; i < msgs.docs.length; i += 400) {
            chunks.add(msgs.docs.sublist(
              i,
              (i + 400 > msgs.docs.length) ? msgs.docs.length : i + 400,
            ));
          }
          await Future.wait(chunks.map((chunk) {
            final batch = _db.batch();
            for (final doc in chunk) {
              batch.delete(doc.reference);
            }
            return batch.commit();
          })).timeout(const Duration(seconds: 5));
          debugPrint('[removeFriend-bg] Batch deleted msgs');
        }

        await _db
            .collection('chats')
            .doc(cid)
            .delete()
            .timeout(const Duration(seconds: 4));
        debugPrint('[removeFriend-bg] Chat doc deleted');
      } catch (e) {
        debugPrint('[removeFriend-bg] Chat cleanup error/timeout: $e');
      }
      debugPrint('[removeFriend-bg] Completed all bg cleanup in ${bgSw.elapsedMilliseconds}ms');
    }());
  }

  // ─── Friend Requests ────────────────────────────────────────────────────────

  /// Stream of incoming friend requests
  Stream<List<FriendRequestModel>> friendRequestsStream(String myUid) {
    return _db
        .collection('friendRequests')
        .where('toUid', isEqualTo: myUid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => FriendRequestModel.fromFirestore(d)).toList());
  }

  /// Send friend request
  Future<void> sendFriendRequest(
    String fromUid,
    UserModel fromProfile,
    String toUid,
  ) async {
    final existing = await _db
        .collection('friendRequests')
        .where('fromUid', isEqualTo: fromUid)
        .where('toUid', isEqualTo: toUid)
        .where('status', isEqualTo: 'pending')
        .get();

    if (existing.docs.isNotEmpty) return;

    await _db.collection('friendRequests').add({
      'fromUid': fromUid,
      'toUid': toUid,
      'fromName': fromProfile.name,
      'fromPhoto': fromProfile.photo,
      'fromPhone': fromProfile.phone,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Check if request exists between two users
  Future<String?> checkPendingRequest(String myUid, String friendUid) async {
    final sentSnap = await _db
        .collection('friendRequests')
        .where('fromUid', isEqualTo: myUid)
        .where('toUid', isEqualTo: friendUid)
        .where('status', isEqualTo: 'pending')
        .get();
    if (sentSnap.docs.isNotEmpty) return 'sent';

    final recSnap = await _db
        .collection('friendRequests')
        .where('fromUid', isEqualTo: friendUid)
        .where('toUid', isEqualTo: myUid)
        .where('status', isEqualTo: 'pending')
        .get();
    if (recSnap.docs.isNotEmpty) return 'received';

    return null;
  }

  /// Accept friend request
  Future<void> acceptFriendRequest(
    String requestId,
    String myUid,
    UserModel myProfile,
    String fromUid,
    UserModel fromProfile,
  ) async {
    await addFriend(myUid, myProfile, fromUid, fromProfile);
    await _db.collection('friendRequests').doc(requestId).delete();
  }

  /// Decline friend request
  Future<void> declineFriendRequest(String requestId) async {
    await _db.collection('friendRequests').doc(requestId).delete();
  }

  // ─── Ledger ─────────────────────────────────────────────────────────────────

  /// Single stream listening to all friends' ledger entries
  Stream<Map<String, double>> ledgerStream(String myUid, List<String> friendUids) {
    if (friendUids.isEmpty) {
      return Stream.value({});
    }

    // Merge multiple ledger doc listeners into a single map stream
    final controllers = <StreamSubscription>[];
    final Map<String, double> currentLedger = {};
    late StreamController<Map<String, double>> controller;

    controller = StreamController<Map<String, double>>(
      onListen: () {
        for (final fid in friendUids) {
          final cid = getChatId(myUid, fid);
          final sub = _db.collection('ledger').doc(cid).snapshots().listen((snap) {
            if (snap.exists) {
              final data = snap.data() ?? {};
              final balance = (data[myUid] as num?)?.toDouble() ?? 0.0;
              currentLedger[fid] = balance;
            } else {
              currentLedger.remove(fid);
            }
            if (!controller.isClosed) {
              controller.add(Map<String, double>.from(currentLedger));
            }
          });
          controllers.add(sub);
        }
      },
      onCancel: () {
        for (final sub in controllers) {
          sub.cancel();
        }
        controllers.clear();
      },
    );

    return controller.stream;
  }

  /// Update ledger after a split
  Future<void> updateLedgerAfterSplit(
    String myUid,
    String friendUid,
    double friendOwesMe,
  ) async {
    final cid = getChatId(myUid, friendUid);
    final ref = _db.collection('ledger').doc(cid);

    final snap = await ref.get();
    final data = snap.exists ? (snap.data() ?? {}) : <String, dynamic>{};
    final currentMine = (data[myUid] as num?)?.toDouble() ?? 0.0;
    final currentFriend = (data[friendUid] as num?)?.toDouble() ?? 0.0;

    await ref.set({
      myUid: currentMine + friendOwesMe,
      friendUid: currentFriend - friendOwesMe,
    }, SetOptions(merge: true));
  }

  /// Settle a payment
  Future<void> settlePayment(
    String payerUid,
    String receiverUid,
    double amount,
  ) async {
    final cid = getChatId(payerUid, receiverUid);
    final ref = _db.collection('ledger').doc(cid);

    final snap = await ref.get();
    final data = snap.exists ? (snap.data() ?? {}) : <String, dynamic>{};
    final receiverBalance = (data[receiverUid] as num?)?.toDouble() ?? 0.0;
    final newReceiverBalance = receiverBalance - amount;

    await ref.set({
      receiverUid: newReceiverBalance,
      payerUid: -newReceiverBalance,
    }, SetOptions(merge: true));
  }

  // ─── Chat Messages ──────────────────────────────────────────────────────────

  /// Stream chat messages
  Stream<List<MessageModel>> messagesStream(String cid, {int limit = 50}) {
    return _db
        .collection('chats')
        .doc(cid)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => MessageModel.fromFirestore(doc)).toList());
  }

  /// Clear existing pending payments for a chat
  Future<void> clearPendingPayments(String cid) async {
    try {
      final snap = await _db
          .collection('chats')
          .doc(cid)
          .collection('messages')
          .where('type', isEqualTo: 'pendingPayment')
          .get();
      for (final doc in snap.docs) {
        await doc.reference.delete();
      }
    } catch (_) {}
  }

  /// Add message to chat
  Future<DocumentReference> addMessage(String cid, Map<String, dynamic> data) async {
    final ref = await _db
        .collection('chats')
        .doc(cid)
        .collection('messages')
        .add(data);

    // Asynchronously dispatch FCM push notification to recipient
    _sendNotificationForMessage(cid, data, ref.id);

    return ref;
  }

  void _sendNotificationForMessage(String cid, Map<String, dynamic> data, String msgId) {
    try {
      final senderUid = data['senderUid'] as String?;
      final senderName = data['senderName'] as String? ?? 'SplitIt';
      final type = data['type'] as String? ?? 'text';
      final text = data['text'] as String?;

      if (senderUid == null || senderUid.isEmpty) return;

      final parts = cid.split('_');
      if (parts.length != 2) return;
      final recipientUid = parts[0] == senderUid ? parts[1] : parts[0];
      if (recipientUid.isEmpty) return;

      String body;
      switch (type) {
        case 'text':
          body = text?.isNotEmpty == true ? text! : 'New message';
          break;
        case 'split':
          body = '🧾 Created a split';
          break;
        case 'pendingPayment':
          body = '💳 Sent a payment';
          break;
        case 'payment':
          body = '✅ Payment confirmed';
          break;
        case 'moneyRequest':
          final amount = data['amount'];
          body = amount != null ? '📩 Requested ₹$amount' : '📩 Requested money';
          break;
        case 'paymentRequest':
          body = '🔔 Payment reminder';
          break;
        default:
          body = text?.isNotEmpty == true ? text! : 'New message';
      }

      FCMService.instance.sendNotificationToUser(
        recipientUid: recipientUid,
        title: senderName,
        body: body,
        data: {
          'friendUid': senderUid,
          'recipientUid': recipientUid,
          'msgId': msgId,
          'type': type,
        },
      );
    } catch (_) {}
  }

  /// Update message in chat
  Future<void> updateMessage(
    String cid,
    String msgId,
    Map<String, dynamic> data,
  ) async {
    await _db
        .collection('chats')
        .doc(cid)
        .collection('messages')
        .doc(msgId)
        .update(data);
  }

  /// Delete message for everyone
  Future<void> deleteMessage(String cid, String msgId) async {
    await _db
        .collection('chats')
        .doc(cid)
        .collection('messages')
        .doc(msgId)
        .delete();
  }

  /// Delete message for me
  Future<void> deleteMessageForMe(String cid, String msgId, String myUid) async {
    await _db
        .collection('chats')
        .doc(cid)
        .collection('messages')
        .doc(msgId)
        .update({
      'deletedFor': FieldValue.arrayUnion([myUid]),
    });
  }

  /// Mark chat as read & delivered
  Future<void> markChatAsRead(String myUid, String friendUid) async {
    final cid = getChatId(myUid, friendUid);
    final now = FieldValue.serverTimestamp();
    await _db.collection('chatReads').doc('${cid}_$myUid').set({
      'lastRead': now,
      'lastDelivered': now,
    }, SetOptions(merge: true));
  }

  /// Mark chat as delivered
  Future<void> markChatAsDelivered(String myUid, String friendUid) async {
    final cid = getChatId(myUid, friendUid);
    await _db.collection('chatReads').doc('${cid}_$myUid').set({
      'lastDelivered': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ─── Splits ─────────────────────────────────────────────────────────────────

  /// Save split record
  Future<String> saveSplit(Map<String, dynamic> splitData) async {
    final ref = await _db.collection('splits').add({
      ...splitData,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Stream splits for a specific month & year (in-memory filtered to avoid composite index requirements)
  Stream<List<SplitModel>> mySplitsStream(String myUid, int month, int year) {
    return _db
        .collection('splits')
        .where('participants', arrayContains: myUid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((doc) => SplitModel.fromFirestore(doc))
          .toList();

      list.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

      return list.where((s) {
        if (s.createdAt == null) return false;
        // month is 0-indexed: 0=Jan, 11=Dec
        return s.createdAt!.month == (month + 1) && s.createdAt!.year == year;
      }).toList();
    });
  }

  /// Delete split document
  Future<void> deleteSplitDoc(String splitId) async {
    await _db.collection('splits').doc(splitId).delete();
  }

  /// Delete split cascade (from My Splits tab or Chat screen):
  /// 1. Reverse ledger for each friend participant
  /// 2. Delete matching split messages from each participant's chat
  /// 3. Delete the splits Firestore document
  Future<void> deleteSplitCascade({
    required SplitModel split,
    required String creatorUid,
  }) async {
    final otherUids = split.participants.where((uid) => uid != creatorUid && uid != 'me').toList();

    for (final friendUid in otherUids) {
      // 1. Reverse ledger
      final friendShare = split.splitDetails[friendUid] ?? 0.0;
      if (friendShare > 0) {
        await updateLedgerAfterSplit(creatorUid, friendUid, -friendShare);
      }

      // 2. Delete matching split message from this friend's chat
      final cid = getChatId(creatorUid, friendUid);
      final chatRef = _db.collection('chats').doc(cid).collection('messages');

      // Query by splitDocId
      final snapById = await chatRef
          .where('type', isEqualTo: 'split')
          .where('splitDocId', isEqualTo: split.id)
          .get();

      for (final doc in snapById.docs) {
        await doc.reference.delete();
      }

      // Also query by senderUid & splitName for legacy splits
      final snapByName = await chatRef
          .where('type', isEqualTo: 'split')
          .where('senderUid', isEqualTo: creatorUid)
          .where('splitName', isEqualTo: split.splitName)
          .get();

      for (final doc in snapByName.docs) {
        await doc.reference.delete();
      }
    }

    // 3. Delete the split document itself
    await _db.collection('splits').doc(split.id).delete();
  }

  /// Edit split cascade from Splits tab:
  /// 1. For each participant, adjust ledger by delta = newShare - oldShare
  /// 2. Update the split message in each friend's chat
  /// 3. Update the splits Firestore document
  Future<void> updateSplitCascade({
    required SplitModel originalSplit,
    required String creatorUid,
    required String splitName,
    required String note,
    required double total,
    required String splitType,
    required List<FriendModel> friends,
    required Map<String, double> splitDetails,
    required List<Map<String, dynamic>> items,
    Map<String, double> extraAmounts = const {},
  }) async {
    final creatorName = originalSplit.createdByName.isNotEmpty ? originalSplit.createdByName : 'You';
    final allNames = [creatorName, ...friends.map((f) => f.name)];
    final newParticipantUids = [creatorUid, ...friends.map((f) => f.uid)];

    for (final f in friends) {
      final newShare = splitDetails[f.uid] ?? 0.0;
      final oldShare = originalSplit.splitDetails[f.uid] ?? 0.0;
      final delta = newShare - oldShare;
      if (delta != 0) {
        await updateLedgerAfterSplit(creatorUid, f.uid, delta);
      }

      final cid = getChatId(creatorUid, f.uid);
      final chatRef = _db.collection('chats').doc(cid).collection('messages');

      var snap = await chatRef
          .where('type', isEqualTo: 'split')
          .where('splitDocId', isEqualTo: originalSplit.id)
          .get();

      if (snap.docs.isEmpty) {
        snap = await chatRef
            .where('type', isEqualTo: 'split')
            .where('senderUid', isEqualTo: creatorUid)
            .where('splitName', isEqualTo: originalSplit.splitName)
            .get();
      }

      for (final doc in snap.docs) {
        await doc.reference.update({
          'splitDocId': originalSplit.id,
          'splitName': splitName,
          'note': note,
          'items': items,
          'total': total,
          'splitType': splitType,
          'allParticipants': allNames,
          'myShare': newShare,
          'friendShare': newShare,
          'creatorShare': splitDetails['me'] ?? 0.0,
        });
      }
    }

    final remappedDetails = <String, double>{
      creatorUid: splitDetails['me'] ?? 0.0,
    };
    for (final f in friends) {
      remappedDetails[f.uid] = splitDetails[f.uid] ?? 0.0;
    }

    final remappedExtra = <String, double>{
      creatorUid: extraAmounts['me'] ?? 0.0,
    };
    for (final f in friends) {
      remappedExtra[f.uid] = extraAmounts[f.uid] ?? 0.0;
    }

    final updatePayload = <String, dynamic>{
      'splitName': splitName,
      'note': note,
      'items': items,
      'total': total,
      'splitType': splitType,
      'participants': newParticipantUids,
      'splitDetails': remappedDetails,
      'extraAmounts': remappedExtra,
    };

    await _db.collection('splits').doc(originalSplit.id).update(updatePayload);
  }

  // ─── Expenses (Splits + Custom) ─────────────────────────────────────────────

  /// Stream combined expenses (both user's split share + manual custom expenses)
  /// filtered by month & year in-memory without requiring any Firestore composite index.
  Stream<List<ExpenseModel>> myExpensesStream(String myUid, int month, int year) {
    final splitsStream = _db
        .collection('splits')
        .where('participants', arrayContains: myUid)
        .snapshots();

    final customStream = _db
        .collection('customExpenses')
        .where('uid', isEqualTo: myUid)
        .snapshots();

    return _combineLatest2(splitsStream, customStream, (splitSnap, customSnap) {
      final List<ExpenseModel> all = [];

      double parseNum(dynamic v) {
        if (v == null) return 0.0;
        if (v is num) return v.toDouble();
        if (v is String) return double.tryParse(v) ?? 0.0;
        return 0.0;
      }

      for (final doc in splitSnap.docs) {
        try {
          final data = doc.data();
          final details = data['splitDetails'];
          double share = 0.0;
          if (details is Map) {
            share = parseNum(details[myUid]);
          }

          final hiddenList = <String>[];
          final rawHidden = data['hiddenForExpenses'];
          if (rawHidden is List) {
            for (final h in rawHidden) {
              if (h != null) hiddenList.add(h.toString());
            }
          }

          if (share > 0 && !hiddenList.contains(myUid)) {
            all.add(ExpenseModel.fromSplit(doc, myUid));
          }
        } catch (_) {}
      }

      for (final doc in customSnap.docs) {
        try {
          all.add(ExpenseModel.fromCustomExpense(doc));
        } catch (_) {}
      }

      all.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

      return all.where((e) {
        if (e.createdAt == null) return false;
        return e.createdAt!.month == (month + 1) && e.createdAt!.year == year;
      }).toList();
    });
  }

  /// Yearly expense total stream
  Stream<double> yearlyExpenseTotalStream(String myUid, int year) {
    final splitsStream = _db
        .collection('splits')
        .where('participants', arrayContains: myUid)
        .snapshots();

    final customStream = _db
        .collection('customExpenses')
        .where('uid', isEqualTo: myUid)
        .snapshots();

    return _combineLatest2(splitsStream, customStream, (splitSnap, customSnap) {
      double total = 0.0;

      double parseNum(dynamic v) {
        if (v == null) return 0.0;
        if (v is num) return v.toDouble();
        if (v is String) return double.tryParse(v) ?? 0.0;
        return 0.0;
      }

      DateTime? parseDate(dynamic v) {
        if (v == null) return null;
        if (v is Timestamp) return v.toDate();
        if (v is DateTime) return v;
        if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
        if (v is String) return DateTime.tryParse(v);
        return null;
      }

      for (final doc in splitSnap.docs) {
        try {
          final data = doc.data();
          final details = data['splitDetails'];
          double share = 0.0;
          if (details is Map) {
            share = parseNum(details[myUid]);
          }

          final hiddenList = <String>[];
          final rawHidden = data['hiddenForExpenses'];
          if (rawHidden is List) {
            for (final h in rawHidden) {
              if (h != null) hiddenList.add(h.toString());
            }
          }

          final date = parseDate(data['createdAt']);

          if (share > 0 && !hiddenList.contains(myUid) && date != null && date.year == year) {
            total += share;
          }
        } catch (_) {}
      }

      for (final doc in customSnap.docs) {
        try {
          final data = doc.data();
          final share = parseNum(data['myShare'] ?? data['amount']);
          final date = parseDate(data['createdAt']);

          if (date != null && date.year == year) {
            total += share;
          }
        } catch (_) {}
      }

      return total;
    });
  }

  /// Stream verified payment transactions for a user across all friend chats
  Stream<List<Map<String, dynamic>>> transactionsStream(
    String myUid,
    List<FriendModel> friends,
  ) {
    if (friends.isEmpty) {
      return Stream.value([]);
    }

    late StreamController<List<Map<String, dynamic>>> controller;
    final Map<int, List<Map<String, dynamic>>> latest = {};
    final List<StreamSubscription> subs = [];

    controller = StreamController<List<Map<String, dynamic>>>.broadcast(
      onListen: () {
        // Create fresh friend chat message queries for each listen session
        final streams = friends.map((friend) {
          final cid = getChatId(myUid, friend.uid);
          return _db
              .collection('chats')
              .doc(cid)
              .collection('messages')
              .where('type', isEqualTo: 'payment')
              .snapshots()
              .map((snap) => snap.docs.map((d) {
                    final data = d.data();
                    return {
                      'id': d.id,
                      'chatId': cid,
                      'friendUid': friend.uid,
                      'friendName': friend.name,
                      ...data,
                    };
                  }).toList());
        }).toList();

        // Emit current cached if any
        if (latest.isNotEmpty) {
          final merged = latest.values.expand((x) => x).toList();
          merged.sort((a, b) {
            final aTs = a['createdAt'];
            final bTs = b['createdAt'];
            final aDate = aTs is Timestamp ? aTs.toDate() : (aTs is DateTime ? aTs : DateTime(0));
            final bDate = bTs is Timestamp ? bTs.toDate() : (bTs is DateTime ? bTs : DateTime(0));
            return bDate.compareTo(aDate);
          });
          controller.add(merged);
        }

        for (int i = 0; i < streams.length; i++) {
          final index = i;
          final sub = streams[i].listen((list) {
            latest[index] = list;
            final merged = latest.values.expand((x) => x).toList();
            merged.sort((a, b) {
              final aTs = a['createdAt'];
              final bTs = b['createdAt'];
              final aDate = aTs is Timestamp ? aTs.toDate() : (aTs is DateTime ? aTs : DateTime(0));
              final bDate = bTs is Timestamp ? bTs.toDate() : (bTs is DateTime ? bTs : DateTime(0));
              return bDate.compareTo(aDate);
            });
            if (!controller.isClosed) {
              controller.add(merged);
            }
          }, onError: (e) {
            if (!controller.isClosed) controller.add([]);
          });
          subs.add(sub);
        }
      },
      onCancel: () {
        for (final s in subs) {
          s.cancel();
        }
        subs.clear();
      },
    );

    return controller.stream;
  }

  /// Stream utility to combine 2 streams without external libraries
  Stream<R> _combineLatest2<A, B, R>(
    Stream<A> streamA,
    Stream<B> streamB,
    R Function(A a, B b) combiner,
  ) {
    late StreamController<R> controller;
    A? latestA;
    B? latestB;
    bool hasA = false;
    bool hasB = false;
    StreamSubscription<A>? subA;
    StreamSubscription<B>? subB;

    controller = StreamController<R>(
      onListen: () {
        subA = streamA.listen(
          (a) {
            latestA = a;
            hasA = true;
            if (hasB) controller.add(combiner(latestA as A, latestB as B));
          },
          onError: controller.addError,
        );
        subB = streamB.listen(
          (b) {
            latestB = b;
            hasB = true;
            if (hasA) controller.add(combiner(latestA as A, latestB as B));
          },
          onError: controller.addError,
        );
      },
      onCancel: () {
        subA?.cancel();
        subB?.cancel();
      },
    );

    return controller.stream;
  }

  /// Save custom manual expense
  Future<void> saveCustomExpense({
    required String uid,
    required String name,
    required double amount,
    String note = '',
    DateTime? date,
  }) async {
    final ts = date != null
        ? Timestamp.fromDate(date)
        : FieldValue.serverTimestamp();

    await _db.collection('customExpenses').add({
      'uid': uid,
      'splitName': name,
      'myShare': amount,
      'note': note,
      'createdAt': ts,
      'isCustom': true,
    });
  }

  /// Delete custom expense
  Future<void> deleteCustomExpense(String expenseId) async {
    await _db.collection('customExpenses').doc(expenseId).delete();
  }

  /// Hide split expense from user's expense view
  Future<void> hideSplitExpense(String splitId, String myUid) async {
    await _db.collection('splits').doc(splitId).update({
      'hiddenForExpenses': FieldValue.arrayUnion([myUid]),
    });
  }

  // ─── Search ─────────────────────────────────────────────────────────────────

  /// Search users by phone number
  Future<List<UserModel>> searchUsersByPhone(String phone) async {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final normPhone = digits.length >= 10 ? digits.substring(digits.length - 10) : digits;

    final snap = await _db
        .collection('users')
        .where('phone', isEqualTo: normPhone)
        .get();

    return snap.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
  }

  /// High-performance parallel batch lookup of contacts by phone numbers
  Future<List<UserModel>> searchUsersByPhonesBatch(List<String> phones) async {
    if (phones.isEmpty) return [];
    final cleanPhones = phones
        .map((p) => p.replaceAll(RegExp(r'\D'), ''))
        .map((d) => d.length >= 10 ? d.substring(d.length - 10) : d)
        .where((d) => d.length == 10)
        .toSet()
        .toList();

    final List<UserModel> results = [];
    const chunkSize = 30; // Firestore limit for whereIn
    final List<Future<void>> futures = [];

    for (int i = 0; i < cleanPhones.length; i += chunkSize) {
      final chunk = cleanPhones.sublist(
        i,
        (i + chunkSize > cleanPhones.length) ? cleanPhones.length : i + chunkSize,
      );
      futures.add(() async {
        try {
          final snap = await _db.collection('users').where('phone', whereIn: chunk).get();
          for (final doc in snap.docs) {
            results.add(UserModel.fromFirestore(doc));
          }
        } catch (_) {}
      }());
    }

    await Future.wait(futures);
    return results;
  }

  /// Search users by name (prefix query)
  Future<List<UserModel>> searchUsersByName(String name) async {
    if (name.isEmpty) return [];
    final snap = await _db.collection('users').get();
    final lower = name.toLowerCase();

    return snap.docs
        .map((doc) => UserModel.fromFirestore(doc))
        .filter((u) => u.name.toLowerCase().contains(lower))
        .toList();
  }
}

extension _IterableExt<T> on Iterable<T> {
  Iterable<T> filter(bool Function(T) test) sync* {
    for (final element in this) {
      if (test(element)) yield element;
    }
  }
}
