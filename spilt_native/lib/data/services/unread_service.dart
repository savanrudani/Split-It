import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/chat_id.dart';
import '../models/friend_model.dart';
import 'firestore_service.dart';

class UnreadState {
  final Map<String, bool> unread;
  final Map<String, int> lastMsgSeconds;
  final Map<String, int> lastReadSeconds;
  final bool loaded;

  const UnreadState({
    this.unread = const {},
    this.lastMsgSeconds = const {},
    this.lastReadSeconds = const {},
    this.loaded = false,
  });

  UnreadState copyWith({
    Map<String, bool>? unread,
    Map<String, int>? lastMsgSeconds,
    Map<String, int>? lastReadSeconds,
    bool? loaded,
  }) {
    return UnreadState(
      unread: unread ?? this.unread,
      lastMsgSeconds: lastMsgSeconds ?? this.lastMsgSeconds,
      lastReadSeconds: lastReadSeconds ?? this.lastReadSeconds,
      loaded: loaded ?? this.loaded,
    );
  }
}

class UnreadService {
  static final UnreadService instance = UnreadService._internal();
  UnreadService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  UnreadState _cachedState = const UnreadState();
  UnreadState get cachedState => _cachedState;

  StreamController<UnreadState>? _activeController;
  void Function(String friendUid, int timestamp)? _onNotificationReceived;
  void Function(String friendUid, int timestamp)? _onFriendMarkedRead;
  void Function(Map<String, bool> unread, Map<String, int> lastMsg, Map<String, int> lastRead)? _onBulkStateUpdated;

  /// Load cached unread & last message timestamps from persistent storage on startup or resume
  Future<void> loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final unreadStr = prefs.getString('unread_map_cache');
      final lastMsgStr = prefs.getString('last_msg_map_cache');
      final lastReadStr = prefs.getString('last_read_map_cache');
      final Map<String, bool> unread = {};
      final Map<String, int> lastMsg = {};
      final Map<String, int> lastRead = {};

      if (unreadStr != null) {
        final decoded = jsonDecode(unreadStr) as Map<String, dynamic>;
        decoded.forEach((k, v) => unread[k] = v == true);
      }
      if (lastMsgStr != null) {
        final decoded = jsonDecode(lastMsgStr) as Map<String, dynamic>;
        decoded.forEach((k, v) => lastMsg[k] = (v as num).toInt());
      }
      if (lastReadStr != null) {
        final decoded = jsonDecode(lastReadStr) as Map<String, dynamic>;
        decoded.forEach((k, v) => lastRead[k] = (v as num).toInt());
      }
      if (unread.isNotEmpty || lastMsg.isNotEmpty || lastRead.isNotEmpty) {
        _cachedState = UnreadState(
          unread: Map.unmodifiable(unread),
          lastMsgSeconds: Map.unmodifiable(lastMsg),
          lastReadSeconds: Map.unmodifiable(lastRead),
          loaded: true,
        );
        FirestoreService.instance.reSortHomeFriends();
        if (_onBulkStateUpdated != null) {
          _onBulkStateUpdated!(unread, lastMsg, lastRead);
        } else if (_activeController != null && !_activeController!.isClosed) {
          _activeController!.add(_cachedState);
        }
      }
    } catch (_) {}
  }

  void _saveToPrefs(Map<String, bool> unread, Map<String, int> lastMsg, Map<String, int> lastRead) {
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('unread_map_cache', jsonEncode(unread));
        await prefs.setString('last_msg_map_cache', jsonEncode(lastMsg));
        await prefs.setString('last_read_map_cache', jsonEncode(lastRead));
      } catch (_) {}
    }());
  }

  /// Automatically updates in-memory unread cache and re-sorts Home friends when a notification arrives
  void updateFromNotification(String friendUid) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final updatedUnread = Map<String, bool>.from(_cachedState.unread);
    final updatedLastMsg = Map<String, int>.from(_cachedState.lastMsgSeconds);
    final updatedLastRead = Map<String, int>.from(_cachedState.lastReadSeconds);
    updatedUnread[friendUid] = true;
    updatedLastMsg[friendUid] = now;

    _cachedState = UnreadState(
      unread: Map.unmodifiable(updatedUnread),
      lastMsgSeconds: Map.unmodifiable(updatedLastMsg),
      lastReadSeconds: Map.unmodifiable(updatedLastRead),
      loaded: true,
    );
    _saveToPrefs(updatedUnread, updatedLastMsg, updatedLastRead);
    FirestoreService.instance.reSortHomeFriends();

    if (_onNotificationReceived != null) {
      _onNotificationReceived!(friendUid, now);
    } else if (_activeController != null && !_activeController!.isClosed) {
      _activeController!.add(_cachedState);
    }
  }

  /// Immediately clears the unread dot in-memory and in persistent cache when opening chat
  void markAsRead(String friendUid) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final updatedUnread = Map<String, bool>.from(_cachedState.unread);
    final updatedLastMsg = Map<String, int>.from(_cachedState.lastMsgSeconds);
    final updatedLastRead = Map<String, int>.from(_cachedState.lastReadSeconds);

    updatedUnread[friendUid] = false;
    updatedLastRead[friendUid] = now;

    _cachedState = UnreadState(
      unread: Map.unmodifiable(updatedUnread),
      lastMsgSeconds: Map.unmodifiable(updatedLastMsg),
      lastReadSeconds: Map.unmodifiable(updatedLastRead),
      loaded: true,
    );
    _saveToPrefs(updatedUnread, updatedLastMsg, updatedLastRead);
    FirestoreService.instance.reSortHomeFriends();

    if (_onFriendMarkedRead != null) {
      _onFriendMarkedRead!(friendUid, now);
    } else if (_activeController != null && !_activeController!.isClosed) {
      _activeController!.add(_cachedState);
    }
  }

  /// Stream of unread state & last message timestamps for a list of friends
  Stream<UnreadState> watchUnread(String myUid, List<FriendModel> friends) {
    if (friends.isEmpty) {
      return Stream.value(_cachedState.loaded ? _cachedState : const UnreadState(loaded: true));
    }

    final controller = StreamController<UnreadState>.broadcast();
    _activeController = controller;
    final List<StreamSubscription> subscriptions = [];

    // Pre-populate with in-memory cached state so emissions start with known timestamps
    final Map<String, bool> unreadMap = Map.from(_cachedState.unread);
    final Map<String, int> lastMsgMap = Map.from(_cachedState.lastMsgSeconds);
    final Map<String, int> lastReadMap = Map.from(_cachedState.lastReadSeconds);
    final Map<String, Map<String, dynamic>?> latestMsgDataMap = {};
    final Set<String> loadedFriends = {};

    void emitIfReady() {
      if (controller.isClosed) return;
      final state = UnreadState(
        unread: Map.unmodifiable(unreadMap),
        lastMsgSeconds: Map.unmodifiable(lastMsgMap),
        lastReadSeconds: Map.unmodifiable(lastReadMap),
        loaded: loadedFriends.length >= friends.length,
      );
      _cachedState = state;
      _saveToPrefs(unreadMap, lastMsgMap, lastReadMap);
      FirestoreService.instance.reSortHomeFriends();
      controller.add(state);
    }

    _onNotificationReceived = (friendUid, ts) {
      unreadMap[friendUid] = true;
      lastMsgMap[friendUid] = ts;
      emitIfReady();
    };

    _onFriendMarkedRead = (friendUid, ts) {
      unreadMap[friendUid] = false;
      lastReadMap[friendUid] = ts;
      emitIfReady();
    };

    _onBulkStateUpdated = (u, m, r) {
      unreadMap.addAll(u);
      lastMsgMap.addAll(m);
      lastReadMap.addAll(r);
      emitIfReady();
    };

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
      if (_activeController == controller) {
        _activeController = null;
        _onNotificationReceived = null;
        _onFriendMarkedRead = null;
        _onBulkStateUpdated = null;
      }
      for (final sub in subscriptions) {
        sub.cancel();
      }
    };

    return controller.stream;
  }
}
