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
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'fcm_service.dart';
import 'unread_service.dart';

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

  // Separate In-Memory Pre-Sorted Caches
  List<FriendModel>? _cachedHomeFriends;
  List<FriendModel>? get cachedHomeFriends => _cachedHomeFriends;

  List<FriendModel>? _cachedSplitFriends;
  List<FriendModel>? get cachedSplitFriends => _cachedSplitFriends;

  Map<String, int> _cachedRecentSplitsCount = {};
  Map<String, int> get cachedRecentSplitsCount => _cachedRecentSplitsCount;

  Map<String, int> _cachedTotalSplitsCount = {};
  Map<String, int> get cachedTotalSplitsCount => _cachedTotalSplitsCount;

  Map<String, double> _cachedLedger = {};
  Map<String, double> get cachedLedger => _cachedLedger;
  StreamController<Map<String, double>>? _activeLedgerController;
  Stream<Map<String, double>>? _activeLedgerStream;
  String? _activeLedgerKey;

  /// Sort Home friends:
  /// Group 1 (Top Group):
  ///   - Any friend with Unread messages (highest priority)
  ///   - Any friend with Pending Balance (|balance| >= 0.009) -> Never expires, always Top Group
  ///   - Any Settled friend (|balance| < 0.009) whose last message/interaction was within the last 2 hours (7200s TTL)
  /// Group 2 (Bottom Group):
  ///   - Settled friends (|balance| < 0.009) whose last message/interaction is older than 2 hours
  ///
  /// Within each group, friends are ordered by latest message timestamp descending, then alphabetically.
  List<FriendModel> sortHomeFriends(
    List<FriendModel> friends, [
    UnreadState? unreadState,
    Map<String, double>? ledgerMap,
  ]) {
    final state = unreadState ?? UnreadService.instance.cachedState;
    final ledger = (ledgerMap != null && ledgerMap.isNotEmpty)
        ? ledgerMap
        : _cachedLedger;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    const ttlSeconds = 2 * 3600; // 2 hours

    final list = List<FriendModel>.from(friends);
    list.sort((a, b) {
      // 1. Unread always takes absolute precedence at the top
      final aUnread = (state.unread[a.uid] ?? false) ? 1 : 0;
      final bUnread = (state.unread[b.uid] ?? false) ? 1 : 0;
      if (bUnread != aUnread) return bUnread - aUnread;

      // 2. Group assignment: Top Group (Pending balance or active within 2h) vs Bottom Group
      final aBal = ledger[a.uid] ?? 0.0;
      final bBal = ledger[b.uid] ?? 0.0;
      final aPending = aBal.abs() >= 0.009;
      final bPending = bBal.abs() >= 0.009;

      final aMsgSec = state.lastMsgSeconds[a.uid] ?? 0;
      final bMsgSec = state.lastMsgSeconds[b.uid] ?? 0;

      final aIsTop = aPending || (aMsgSec > 0 && (nowSec - aMsgSec) < ttlSeconds);
      final bIsTop = bPending || (bMsgSec > 0 && (nowSec - bMsgSec) < ttlSeconds);

      if (aIsTop != bIsTop) {
        return aIsTop ? -1 : 1;
      }

      // 3. Within the same group, sort by latest message timestamp descending
      if (bMsgSec != aMsgSec) return bMsgSec - aMsgSec;

      // 4. Alphabetical tie-breaker
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  /// Sort Split friends: Recent splits count descending -> All-time splits count descending -> Alphabetical
  List<FriendModel> sortSplitFriends(
    List<FriendModel> friends, [
    Map<String, int>? recentCounts,
    Map<String, int>? totalCounts,
  ]) {
    final recent = recentCounts ?? _cachedRecentSplitsCount;
    final total = totalCounts ?? _cachedTotalSplitsCount;
    final list = List<FriendModel>.from(friends);
    list.sort((a, b) {
      final aRecent = recent[a.uid] ?? 0;
      final bRecent = recent[b.uid] ?? 0;
      if (bRecent != aRecent) {
        return bRecent.compareTo(aRecent);
      }
      final aTotal = total[a.uid] ?? 0;
      final bTotal = total[b.uid] ?? 0;
      if (bTotal != aTotal) {
        return bTotal.compareTo(aTotal);
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  /// Re-sorts cached Home friends in memory (called automatically when a notification or message arrives)
  void reSortHomeFriends() {
    if (_cachedFriends != null && _cachedFriends!.isNotEmpty) {
      _cachedHomeFriends = sortHomeFriends(_cachedFriends!);
    }
  }

  /// Re-sorts cached Split friends in memory
  void reSortSplitFriends() {
    if (_cachedFriends != null && _cachedFriends!.isNotEmpty) {
      _cachedSplitFriends = sortSplitFriends(_cachedFriends!);
    }
  }

  /// Load cached split frequencies from persistent storage
  Future<void> loadSplitFrequenciesFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final recentStr = prefs.getString('cached_recent_splits');
      final totalStr = prefs.getString('cached_total_splits');
      if (recentStr != null) {
        final decoded = jsonDecode(recentStr) as Map<String, dynamic>;
        _cachedRecentSplitsCount = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
      if (totalStr != null) {
        final decoded = jsonDecode(totalStr) as Map<String, dynamic>;
        _cachedTotalSplitsCount = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
      if (_cachedFriends != null && _cachedFriends!.isNotEmpty) {
        _cachedSplitFriends = sortSplitFriends(_cachedFriends!);
      }
    } catch (_) {}
  }

  /// Load cached enriched friends from persistent storage on startup
  Future<void> loadFriendsFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final str = prefs.getString('cached_enriched_friends');
      if (str != null) {
        final decoded = jsonDecode(str) as List<dynamic>;
        final friends = decoded
            .map((e) => FriendModel.fromJsonMap(e as Map<String, dynamic>))
            .toList();
        if (friends.isNotEmpty) {
          _cachedFriends = friends;
          _cachedHomeFriends = sortHomeFriends(friends);
          _cachedSplitFriends = sortSplitFriends(friends);
        }
      }
    } catch (_) {}
  }

  void _saveFriendsToPrefs(List<FriendModel> friends) {
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final jsonList = friends.map((f) => f.toJsonMap()).toList();
        await prefs.setString('cached_enriched_friends', jsonEncode(jsonList));
      } catch (_) {}
    }());
  }

  /// Load cached ledger balances from persistent storage on startup
  Future<void> loadLedgerFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final str = prefs.getString('cached_ledger_map');
      if (str != null) {
        final decoded = jsonDecode(str) as Map<String, dynamic>;
        _cachedLedger = decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
        if (_activeLedgerController != null && !_activeLedgerController!.isClosed) {
          _activeLedgerController!.add(Map<String, double>.from(_cachedLedger));
        }
      }
    } catch (_) {}
  }

  void _saveLedgerToPrefs(Map<String, double> ledger) {
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_ledger_map', jsonEncode(ledger));
      } catch (_) {}
    }());
  }

  /// Pre-warms ledger balances during startup so Home renders with up-to-date amounts
  Future<void> prewarmLedger(String myUid, List<FriendModel> friends) async {
    if (friends.isEmpty) return;
    try {
      final Map<String, double> ledger = Map.from(_cachedLedger);
      final futures = friends.map((f) async {
        final cid = getChatId(myUid, f.uid);
        try {
          final snap = await _db
              .collection('ledger')
              .doc(cid)
              .get()
              .timeout(const Duration(milliseconds: 1500));
          if (snap.exists) {
            final data = snap.data() ?? {};
            ledger[f.uid] = (data[myUid] as num?)?.toDouble() ?? 0.0;
          } else {
            ledger.remove(f.uid);
          }
        } catch (_) {}
      });
      await Future.wait(futures);
      _cachedLedger = ledger;
      _saveLedgerToPrefs(ledger);
      reSortHomeFriends();
    } catch (_) {}
  }

  /// Pre-warms split frequencies when the app starts so Create Split displays immediately
  Future<void> prewarmSplitFrequencies(String uid) async {
    await loadSplitFrequenciesFromPrefs();

    try {
      final snap = await _db
          .collection('splits')
          .where('participants', arrayContains: uid)
          .get();

      final now = DateTime.now();
      final Map<String, int> recent = {};
      final Map<String, int> total = {};

      for (final doc in snap.docs) {
        final data = doc.data();
        final participants = List<String>.from(data['participants'] ?? []);
        final ts = data['createdAt'];
        DateTime? dt;
        if (ts is Timestamp) {
          dt = ts.toDate();
        } else if (ts is String) {
          dt = DateTime.tryParse(ts);
        }

        final isRecent = dt != null && now.difference(dt).inDays <= 30;

        for (final p in participants) {
          if (p == uid || p == 'me') continue;
          total[p] = (total[p] ?? 0) + 1;
          if (isRecent) {
            recent[p] = (recent[p] ?? 0) + 1;
          }
        }
      }

      _cachedRecentSplitsCount = recent;
      _cachedTotalSplitsCount = total;
      if (_cachedFriends != null && _cachedFriends!.isNotEmpty) {
        _cachedSplitFriends = sortSplitFriends(_cachedFriends!, recent, total);
      }

      unawaited(() async {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('cached_recent_splits', jsonEncode(recent));
          await prefs.setString('cached_total_splits', jsonEncode(total));
        } catch (_) {}
      }());
    } catch (_) {}
  }

  /// Clear in-memory caches upon sign-out
  void clearCache() {
    _cachedFriends = null;
    _cachedHomeFriends = null;
    _cachedSplitFriends = null;
    _cachedRecentSplitsCount = {};
    _cachedTotalSplitsCount = {};
    _cachedLedger = {};
  }

  /// Pre-warm and cache friends during startup so Home renders instantly on frame 0
  Future<List<FriendModel>> prewarmFriends(String uid) async {
    await loadFriendsFromPrefs();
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
        _cachedHomeFriends = [];
        _cachedSplitFriends = [];
        _saveFriendsToPrefs([]);
        return [];
      }

      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      // Merge with existing cached friends so already-enriched profiles are never downgraded on Frame 0
      final existingMap = {for (final f in (_cachedFriends ?? <FriendModel>[])) f.uid: f};
      final merged = list.map((f) {
        final cached = existingMap[f.uid];
        if (cached != null) {
          return f.copyWith(
            name: cached.name,
            phone: cached.phone,
            photo: cached.photo,
            upi: cached.upi,
            upiIds: cached.upiIds,
          );
        }
        return f;
      }).toList();

      merged.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _cachedFriends = merged;
      _cachedHomeFriends = sortHomeFriends(merged);
      _cachedSplitFriends = sortSplitFriends(merged);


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
                final updatedName = data['name'] as String? ?? f.name;
            final updatedPhone = data['phone'] as String? ?? f.phone;
            final updatedPhoto = data['photo'] as String? ?? f.photo;
            final updatedUpi = data['upi'] as String? ?? f.upi;

            if (updatedName != f.name ||
                updatedPhone != f.phone ||
                updatedPhoto != f.photo ||
                updatedUpi != f.upi) {
              unawaited(_db
                  .collection('users')
                  .doc(uid)
                  .collection('friends')
                  .doc(f.uid)
                  .update({
                'name': updatedName,
                'phone': updatedPhone,
                'photo': updatedPhoto,
                'upi': updatedUpi,
                'upiIds': rawUpiIds,
              }).catchError((_) {}));
            }

            return f.copyWith(
                  name: updatedName,
                  phone: updatedPhone,
                  photo: updatedPhoto,
                  upi: updatedUpi,
                  upiIds: upiList.isNotEmpty ? upiList : f.upiIds,
                );
              }
            } catch (_) {}
            return f;
          })).timeout(const Duration(seconds: 4));

          enriched.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          _cachedFriends = enriched;
          _cachedHomeFriends = sortHomeFriends(enriched);
          _cachedSplitFriends = sortSplitFriends(enriched);
          _saveFriendsToPrefs(_cachedHomeFriends ?? enriched);
        } catch (_) {}
      }());

      return merged;
    } catch (_) {
      return _cachedFriends ?? [];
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
        _cachedHomeFriends = [];
        _cachedSplitFriends = [];
        _saveFriendsToPrefs([]);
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
            final updatedName = data['name'] as String? ?? f.name;
            final updatedPhone = data['phone'] as String? ?? f.phone;
            final updatedPhoto = data['photo'] as String? ?? f.photo;
            final updatedUpi = data['upi'] as String? ?? f.upi;

            if (updatedName != f.name ||
                updatedPhone != f.phone ||
                updatedPhoto != f.photo ||
                updatedUpi != f.upi) {
              unawaited(_db
                  .collection('users')
                  .doc(uid)
                  .collection('friends')
                  .doc(f.uid)
                  .update({
                'name': updatedName,
                'phone': updatedPhone,
                'photo': updatedPhoto,
                'upi': updatedUpi,
                'upiIds': rawUpiIds,
              }).catchError((_) {}));
            }

            return f.copyWith(
              name: updatedName,
              phone: updatedPhone,
              photo: updatedPhoto,
              upi: updatedUpi,
              upiIds: upiList.isNotEmpty ? upiList : f.upiIds,
            );
          }
        } catch (_) {}
        return f;
      }));

      enriched.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _cachedFriends = enriched;
      _cachedHomeFriends = sortHomeFriends(enriched);
      _cachedSplitFriends = sortSplitFriends(enriched);
      _saveFriendsToPrefs(_cachedHomeFriends ?? enriched);
      return _cachedHomeFriends ?? enriched;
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

    final sortedUids = List<String>.from(friendUids)..sort();
    final key = '$myUid:${sortedUids.join(',')}';
    if (_activeLedgerStream != null && _activeLedgerKey == key && _activeLedgerController != null && !_activeLedgerController!.isClosed) {
      return _activeLedgerStream!;
    }

    // Merge multiple ledger doc listeners into a single map stream
    final controllers = <StreamSubscription>[];
    final Map<String, double> currentLedger = Map<String, double>.from(_cachedLedger);

    final controller = StreamController<Map<String, double>>.broadcast();
    _activeLedgerController = controller;
    _activeLedgerStream = controller.stream;
    _activeLedgerKey = key;

    if (friendUids.length == 1) {
      final fid = friendUids.first;
      final cid = getChatId(myUid, fid);
      final sub = _db.collection('ledger').doc(cid).snapshots().listen((snap) {
        double balance = 0.0;
        if (snap.exists) {
          final data = snap.data() ?? {};
          balance = (data[myUid] as num?)?.toDouble() ?? 0.0;
        }
        final oldBalance = currentLedger[fid] ?? 0.0;
        final existenceMatches = snap.exists == currentLedger.containsKey(fid);
        if (existenceMatches && (oldBalance - balance).abs() < 0.001) {
          // Balance already identical to cache: do not emit redundant event
          return;
        }
        if (snap.exists) {
          currentLedger[fid] = balance;
        } else {
          currentLedger.remove(fid);
        }
        _cachedLedger = Map<String, double>.from(currentLedger);
        _saveLedgerToPrefs(_cachedLedger);
        if (!controller.isClosed) {
          controller.add(Map<String, double>.from(currentLedger));
        }
      });
      controllers.add(sub);
    } else {
      // Multiple friends (Home screen / Splash screen)
      // Batch into chunks of 30 using FieldPath.documentId to reduce N listeners by 30x
      const chunkSize = 30;
      for (int i = 0; i < friendUids.length; i += chunkSize) {
        final chunk = friendUids.sublist(
          i,
          (i + chunkSize > friendUids.length) ? friendUids.length : i + chunkSize,
        );
        final chatIds = chunk.map((fid) => getChatId(myUid, fid)).toList();
        final sub = _db
            .collection('ledger')
            .where(FieldPath.documentId, whereIn: chatIds)
            .snapshots()
            .listen((snap) {
          bool changed = false;
          final foundInChunk = <String>{};
          for (final doc in snap.docs) {
            final parts = doc.id.split('_');
            final fid = (parts.length == 2)
                ? (parts[0] == myUid ? parts[1] : parts[0])
                : null;
            if (fid != null && chunk.contains(fid)) {
              foundInChunk.add(fid);
              final balance = (doc.data()[myUid] as num?)?.toDouble() ?? 0.0;
              final oldBalance = currentLedger[fid] ?? 0.0;
              if (!currentLedger.containsKey(fid) || (oldBalance - balance).abs() >= 0.001) {
                currentLedger[fid] = balance;
                changed = true;
              }
            }
          }
          // For any friends in this chunk that have no ledger doc in Firestore
          for (final fid in chunk) {
            if (!foundInChunk.contains(fid)) {
              if (currentLedger.containsKey(fid)) {
                currentLedger.remove(fid);
                changed = true;
              }
            }
          }
          if (changed) {
            _cachedLedger = Map<String, double>.from(currentLedger);
            _saveLedgerToPrefs(_cachedLedger);
            if (!controller.isClosed) {
              controller.add(Map<String, double>.from(currentLedger));
            }
          }
        });
        controllers.add(sub);
      }
    }

    controller.onCancel = () {
      if (_activeLedgerController == controller) {
        _activeLedgerController = null;
        _activeLedgerStream = null;
        _activeLedgerKey = null;
      }
      for (final sub in controllers) {
        sub.cancel();
      }
      controllers.clear();
    };

    return controller.stream;
  }

  /// Manually refresh all ledger balances in batch (e.g. pull-to-refresh on Home)
  Future<void> refreshLedger(String myUid, List<String> friendUids) async {
    if (friendUids.isEmpty) return;
    const chunkSize = 30;
    final Map<String, double> updated = Map.from(_cachedLedger);
    bool changed = false;

    for (int i = 0; i < friendUids.length; i += chunkSize) {
      final chunk = friendUids.sublist(
        i,
        (i + chunkSize > friendUids.length) ? friendUids.length : i + chunkSize,
      );
      final chatIds = chunk.map((fid) => getChatId(myUid, fid)).toList();
      try {
        final snap = await _db
            .collection('ledger')
            .where(FieldPath.documentId, whereIn: chatIds)
            .get();
        final found = <String>{};
        for (final doc in snap.docs) {
          final parts = doc.id.split('_');
          final fid = (parts.length == 2)
              ? (parts[0] == myUid ? parts[1] : parts[0])
              : null;
          if (fid != null && chunk.contains(fid)) {
            found.add(fid);
            final balance = (doc.data()[myUid] as num?)?.toDouble() ?? 0.0;
            final oldBalance = updated[fid] ?? 0.0;
            if (!updated.containsKey(fid) || (oldBalance - balance).abs() >= 0.001) {
              updated[fid] = balance;
              changed = true;
            }
          }
        }
        for (final fid in chunk) {
          if (!found.contains(fid) && updated.containsKey(fid)) {
            updated.remove(fid);
            changed = true;
          }
        }
      } catch (_) {}
    }

    if (changed) {
      _cachedLedger = updated;
      _saveLedgerToPrefs(updated);
      if (_activeLedgerController != null && !_activeLedgerController!.isClosed) {
        _activeLedgerController!.add(Map<String, double>.from(_cachedLedger));
      }
    }
  }

  /// Update ledger after a split (atomic server-side increment — no read-modify-write race)
  Future<void> updateLedgerAfterSplit(
    String myUid,
    String friendUid,
    double friendOwesMe,
  ) async {
    final cid = getChatId(myUid, friendUid);
    final ref = _db.collection('ledger').doc(cid);

    await ref.set({
      myUid: FieldValue.increment(friendOwesMe),
      friendUid: FieldValue.increment(-friendOwesMe),
    }, SetOptions(merge: true));
  }

  /// Settle a payment (atomic server-side increment — no read-modify-write race)
  Future<void> settlePayment(
    String payerUid,
    String receiverUid,
    double amount,
  ) async {
    final cid = getChatId(payerUid, receiverUid);
    final ref = _db.collection('ledger').doc(cid);

    // payer's balance goes up by amount (they paid, so they owe less / are owed more)
    // receiver's balance goes down by amount (they received, so they are owed less)
    await ref.set({
      receiverUid: FieldValue.increment(-amount),
      payerUid: FieldValue.increment(amount),
    }, SetOptions(merge: true));
  }

  /// Rewind a settled payment (restores the previous balance)
  Future<void> rewindPayment(
    String payerUid,
    String receiverUid,
    double amount,
  ) async {
    final cid = getChatId(payerUid, receiverUid);
    final ref = _db.collection('ledger').doc(cid);

    await ref.set({
      receiverUid: FieldValue.increment(amount),
      payerUid: FieldValue.increment(-amount),
    }, SetOptions(merge: true));
  }

  // ─── Chat Messages ──────────────────────────────────────────────────────────

  /// Stream chat messages (paginated with limit, newest first reversed to chronological order)
  Stream<List<MessageModel>> messagesStream(String cid, {int limit = 40}) {
    return _db
        .collection('chats')
        .doc(cid)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) =>
            snap.docs.reversed.map((doc) => MessageModel.fromFirestore(doc)).toList());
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
    final payload = <String, dynamic>{
      'createdAt': FieldValue.serverTimestamp(),
      ...data,
    };
    final ref = await _db
        .collection('chats')
        .doc(cid)
        .collection('messages')
        .add(payload);

    // Asynchronously dispatch FCM push notification to recipient
    _sendNotificationForMessage(cid, payload, ref.id);

    return ref;
  }

  void _sendNotificationForMessage(String cid, Map<String, dynamic> data, String msgId) async {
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

      String formatAmount(dynamic amt) {
        if (amt == null) return '';
        if (amt is num) {
          return amt % 1 == 0 ? '₹${amt.toInt()}' : '₹${amt.toStringAsFixed(2)}';
        }
        return '₹$amt';
      }

      String body;
      switch (type) {
        case 'text':
          body = text?.isNotEmpty == true ? text! : 'New message';
          break;
        case 'split':
          final splitName = data['splitName'] as String?;
          final amt = data['total'] ?? data['amount'];
          final amtStr = amt != null ? ' (${formatAmount(amt)})' : '';
          body = '🧾 Created split${splitName != null && splitName.isNotEmpty ? ': $splitName' : ''}$amtStr';
          break;
        case 'pendingPayment':
          final amt = data['amount'];
          body = '💳 Sent payment of ${formatAmount(amt)} (awaiting confirmation)';
          break;
        case 'payment':
          final amt = data['amount'];
          final method = data['method'] as String?;
          if (method == 'cash') {
            body = '🤝 Settled ${formatAmount(amt)}';
          } else {
            body = '✅ Payment of ${formatAmount(amt)} confirmed';
          }
          break;
        case 'moneyRequest':
          final amt = data['amount'];
          body = '📩 Requested ${formatAmount(amt)}';
          break;
        case 'paymentRequest':
          final amt = data['amount'];
          body = '🔔 Payment reminder for ${formatAmount(amt)}';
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
    final now = DateTime.now();
    final ref = await _db.collection('splits').add({
      ...splitData,
      'month': now.month,
      'year': now.year,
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

      // 2b. Leave a clear audit message in chat so participants see what split & amount were reversed
      final creatorLabel = split.createdByName.isNotEmpty ? split.createdByName : 'Creator';
      await addMessage(cid, {
        'type': 'splitDeleted',
        'senderUid': creatorUid,
        'senderName': creatorLabel,
        'splitName': split.splitName,
        'amount': friendShare,
        'text': '$creatorLabel deleted "${split.splitName}" (₹${friendShare.toStringAsFixed(2)} reversed)',
        'createdAt': FieldValue.serverTimestamp(),
      });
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
    String? identifierColor,
    String? category,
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
      'identifierColor': identifierColor ?? originalSplit.identifierColor,
      'category': category ?? originalSplit.category,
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

    controller = StreamController<R>.broadcast(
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
        subA = null;
        subB = null;
        hasA = false;
        hasB = false;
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
    String category = '',
  }) async {
    final effectiveDate = date ?? DateTime.now();
    final ts = date != null
        ? Timestamp.fromDate(date)
        : FieldValue.serverTimestamp();

    await _db.collection('customExpenses').add({
      'uid': uid,
      'splitName': name,
      'myShare': amount,
      'total': amount,
      'note': note,
      'createdAt': ts,
      'month': effectiveDate.month,
      'year': effectiveDate.year,
      'isCustom': true,
      if (category.trim().isNotEmpty) 'category': category.trim(),
    });
  }

  /// Update an existing custom expense
  Future<void> updateCustomExpense({
    required String expenseId,
    String? name,
    double? amount,
    String? note,
    DateTime? date,
    String? category,
  }) async {
    final data = <String, dynamic>{};
    if (name != null) data['splitName'] = name.trim();
    if (amount != null) {
      data['myShare'] = amount;
      data['total'] = amount;
    }
    if (note != null) data['note'] = note.trim();
    if (date != null) {
      data['createdAt'] = Timestamp.fromDate(date);
      data['month'] = date.month;
      data['year'] = date.year;
    }
    if (category != null) data['category'] = category.trim();

    if (data.isNotEmpty) {
      await _db.collection('customExpenses').doc(expenseId).update(data);
    }
  }

  /// Update personal metadata (category and personal display name) for a group split expense
  Future<void> updateSplitExpenseMeta({
    required String splitId,
    required String myUid,
    String? category,
    String? customName,
  }) async {
    final updates = <String, dynamic>{};
    if (category != null) {
      updates['userExpenseMeta.$myUid.category'] = category.trim();
    }
    if (customName != null) {
      updates['userExpenseMeta.$myUid.name'] = customName.trim();
    }
    if (updates.isNotEmpty) {
      await _db.collection('splits').doc(splitId).update(updates);
    }
  }

  /// Stream user's custom categories
  Stream<List<String>> customCategoriesStream(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snap) {
      final data = snap.data();
      final raw = data?['customCategories'];
      if (raw is List) {
        return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
      }
      return <String>[];
    });
  }

  /// Add a new custom category for the user
  Future<void> addCustomCategory(String uid, String categoryName) async {
    final trimmed = categoryName.trim();
    if (trimmed.isEmpty) return;
    await _db.collection('users').doc(uid).set({
      'customCategories': FieldValue.arrayUnion([trimmed]),
    }, SetOptions(merge: true));
  }

  /// Delete a custom category for the user
  Future<void> deleteCustomCategory(String uid, String categoryName) async {
    final trimmed = categoryName.trim();
    if (trimmed.isEmpty) return;
    await _db.collection('users').doc(uid).set({
      'customCategories': FieldValue.arrayRemove([trimmed]),
    }, SetOptions(merge: true));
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

  /// Search users by name (case-insensitive substring match across all users,
  /// ensuring both legacy docs without `nameLower` and middle/last names are found).
  Future<List<UserModel>> searchUsersByName(String name) async {
    final lower = name.trim().toLowerCase();
    if (lower.isEmpty) return [];

    final allSnap = await _db.collection('users').get();
    return allSnap.docs
        .map((doc) => UserModel.fromFirestore(doc))
        .where((u) => u.name.toLowerCase().contains(lower))
        .take(20)
        .toList();
  }
}
