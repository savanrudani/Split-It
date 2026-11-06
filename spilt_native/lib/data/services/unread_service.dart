import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/chat_id.dart';
import '../models/friend_model.dart';
import 'firestore_service.dart';

class UnreadState {
  final Map<String, bool> unread;
  final Map<String, int> lastMsgSeconds;
  final bool loaded;

  const UnreadState({
    this.unread = const {},
    this.lastMsgSeconds = const {},
    this.loaded = false,
  });

  UnreadState copyWith({
    Map<String, bool>? unread,
    Map<String, int>? lastMsgSeconds,
    bool? loaded,
  }) {
    return UnreadState(
      unread: unread ?? this.unread,
      lastMsgSeconds: lastMsgSeconds ?? this.lastMsgSeconds,
      loaded: loaded ?? this.loaded,
    );
  }
}

class UnreadService {
  static final UnreadService instance = UnreadService._internal();
  UnreadService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Stream of unread state & last message timestamps for a list of friends
  Stream<UnreadState> watchUnread(String myUid, List<FriendModel> friends) {
    if (friends.isEmpty) {
      return Stream.value(const UnreadState(loaded: true));
    }

    final controller = StreamController<UnreadState>.broadcast();
    final List<StreamSubscription> subscriptions = [];

    final Map<String, bool> unreadMap = {};
    final Map<String, int> lastMsgMap = {};
    final Map<String, int> lastReadMap = {};
    final Map<String, Map<String, dynamic>?> latestMsgDataMap = {};
    final Set<String> loadedFriends = {};

    void emitIfReady() {
      if (controller.isClosed) return;
      controller.add(UnreadState(
        unread: Map.unmodifiable(unreadMap),
        lastMsgSeconds: Map.unmodifiable(lastMsgMap),
        loaded: loadedFriends.length >= friends.length,
      ));
    }

    void evaluateFriend(String friendUid) {
      final latest = latestMsgDataMap[friendUid];
      if (latest == null) {
        unreadMap[friendUid] = false;
        return;
      }

      final ts = latest['createdAt'];
      int msgSec = 0;
      if (ts is Timestamp) {
        msgSec = ts.seconds;
      } else if (ts is DateTime) {
        msgSec = ts.millisecondsSinceEpoch ~/ 1000;
      }

      lastMsgMap[friendUid] = msgSec;

      final lastReadSec = lastReadMap[friendUid] ?? 0;
      final senderUid = latest['senderUid'] as String? ?? '';
      final isFromFriend = senderUid == friendUid;
      final isAfterRead = msgSec > lastReadSec;

      unreadMap[friendUid] = isFromFriend && isAfterRead;
    }

    for (final friend in friends) {
      final cid = getChatId(myUid, friend.uid);
      final readDocRef = _db.collection('chatReads').doc('${cid}_$myUid');
      final msgsRef = _db
          .collection('chats')
          .doc(cid)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .limit(1);

      // 1. Listen to read timestamp
      final readSub = readDocRef.snapshots().listen((snap) {
        if (snap.exists) {
          final data = snap.data();
          final lr = data?['lastRead'];
          if (lr is Timestamp) {
            lastReadMap[friend.uid] = lr.seconds;
          } else if (lr is DateTime) {
            lastReadMap[friend.uid] = lr.millisecondsSinceEpoch ~/ 1000;
          } else {
            lastReadMap[friend.uid] = 0;
          }
        } else {
          lastReadMap[friend.uid] = 0;
        }
        evaluateFriend(friend.uid);
        emitIfReady();
      }, onError: (err) {
        // Silently ignore or emit
      });
      subscriptions.add(readSub);

      // 2. Listen to latest message
      final msgSub = msgsRef.snapshots().listen((snap) {
        if (snap.docs.isNotEmpty) {
          final data = snap.docs.first.data();
          latestMsgDataMap[friend.uid] = data;
          final senderUid = data['senderUid'] as String? ?? '';
          if (senderUid == friend.uid) {
            // Recipient client received friend's message -> mark as delivered in chatReads
            FirestoreService.instance.markChatAsDelivered(myUid, friend.uid);
          }
        } else {
          latestMsgDataMap[friend.uid] = null;
        }
        loadedFriends.add(friend.uid);
        evaluateFriend(friend.uid);
        emitIfReady();
      }, onError: (err) {
        loadedFriends.add(friend.uid);
        emitIfReady();
      });
      subscriptions.add(msgSub);
    }

    controller.onCancel = () {
      for (final sub in subscriptions) {
        sub.cancel();
      }
    };

    return controller.stream;
  }
}
