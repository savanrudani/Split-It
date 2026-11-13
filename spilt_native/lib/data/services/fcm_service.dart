import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/friend_model.dart';
import 'firestore_service.dart';
import 'unread_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import '../../core/utils/chat_id.dart';

// ─── FCM HTTP v1 Service Account ─────────────────────────────────────────────
const String _kSaEmail = 'firebase-adminsdk-fbsvc@spiltapp-b3f9c.iam.gserviceaccount.com';
const String _kSaProjectId = 'spiltapp-b3f9c';
const String _kSaPrivateKey = '''
-----BEGIN PRIVATE KEY-----
MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDYhX2pDjUfctoW
qMlU6BnLo/lVPAa4drsRqrDHCFa6kI2zdl3sC0wFM+KSIXeRCdMZDA7xZZ/HIVxG
a8GEYEe7oaw+8pyg4p4kQx8s1SUDPmBrJRsmJrMshH4iYWc2XZBGlqI8TIiuqM9C
cWtDslouGdiTnZjBMMo3g9IhCObg/zzgv/q/PG6xuScY582qTIp2AqH1NRtsbJH1
oLmyGcDqGJddweOZdWNPMRWUl91gOZTr9gdO2P7uVJ9UqNyuaYoYiVxryKCQW1qL
2Z+yZ62VZKr+p16r6SVVap8xfWpEPRzCDp8GEQzRa0d2ONU0y7Hh4aBWWk+whaR4
O8IdXECzAgMBAAECggEAPFejqDA59NxE1GjQx1VyDvNRYwQ6GUGZq/hGkQmNZiww
GZJE5apWUuLdY31pPaYfy0y1g2gfidcNyOByC6rrguqxPs/Nf/b4PMHqF8wFJyzE
oUezk8PYTnFUV8+OfLPBqDKF30kzFH4eWPWT/8deY5e3aJhUwI6Q5LzbnHJHKe/k
yk7xKeVDXyHZ60vgZaHS8Lq7cSRnPvu3SJTDuM5J1kELqIi43AMWbK8iQZncPZTf
uu3PdIVyymrEVTybw+6sl8v01VvZ6/cr9kFoIPWUuhdVSyARkkQoVcdRnmLBx6e3
7UJwKoBZR7S54SpPV1gtzutHhXLQlyJD1TDNTObQ5QKBgQD3h8yVS39hn+CCvjBw
PS52mHbrw+ntkeE20TVYreK2bU+U3MAzWmvbfT+1Ym4BVMY3zCYnsqOpnWGTU5BV
npijmYjU7x1ejklaXUuLpzqMWQHE4HgwekEHTbVsh1cERZxRDATrar8IYQuzV+7K
/xoKZ8FCfICrWzcZPMBM6nHI/QKBgQDf7hLSNquwK+Da1WAcay/piuV9jfp2Bmba
m+aAJUWvmvwg2RftP6z7aIv52I5Q+ehd/TD3Ot3jcWc7Lta1CqNKhgfQ3V1UnDhH
twFQiirtOeP9gvond+5YKAxU2PHtHNVK4YSq042scbDX+sT0lJrTmxr/zHW9kC8k
EsNcgaL3bwKBgAFUWWTz4ttDYJFTNC9mJLm+V+UsSDVeczc4KHExfeY88BB8nwun
kKy9H3p57N1U9zuVfR75dqeSkNOZv0y2bVtzl6iNIDtByGMT3TQC0e2vDLNiAUNB
ZNgFMtRCZdVACnbk+aHKEPyaiNWNw1qTxDAKHp+cy5QgCUu5Z88B81qBAoGBAJ3o
3d7dbK78EkFfLLp9n7jaGME0SMXH9+n6/E2revu9mER1sti8CXj0nZjfbGSQBpuY
+1msamKESt7CReg/Cy13XLWeFL2guFNiKwwnkuPc6fiQz2TbvvjtrNx8bAXgSkzW
wV5Rdtt/BM0ZaqBq1s+X1i9CeFjn/0Y58Qgf5tMDAoGBAMVwDKVSJEydyPMLqjDT
LSaiJ1RR3RFpEeoID+M8Qfza3zm1bkIw1AP8vQG5uyzjMSrmMwUPY6KmFhNLnlSu
VOHuWZfciOrMYYLNIA7NKNeWOcqO0lJOn0XTVvqyXKeEfFflxUDJzMhsndCyBsdW
ZeMcdfFBjRsqD2HXcP8D8RQm
-----END PRIVATE KEY-----
''';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  debugPrint('[FCM] Background message received: data=${message.data}, notif=${message.notification?.title}');

  final friendUid = (message.data['friendUid'] ?? message.data['senderUid'] ?? message.data['fromUid']) as String?;
  String? myUid = (message.data['recipientUid'] ?? message.data['toUid']) as String? ?? FirebaseAuth.instance.currentUser?.uid;
  if (myUid == null || myUid.isEmpty) {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final userStr = prefs.getString('cached_user_profile');
      if (userStr != null) {
        final decoded = jsonDecode(userStr) as Map<String, dynamic>;
        myUid = decoded['uid'] as String?;
      }
    } catch (_) {}
  }
  if (myUid != null && myUid.isNotEmpty && friendUid != null && friendUid.isNotEmpty) {
    try {
      final cid = getChatId(myUid, friendUid);
      await FirebaseFirestore.instance.collection('chatReads').doc('${cid}_$myUid').set({
        'lastDelivered': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FCM] Error updating lastDelivered in background: $e');
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();

      // 1. Update last message timestamp & unread indicator
      final lastMsgStr = prefs.getString('last_msg_map_cache');
      final unreadStr = prefs.getString('unread_map_cache');
      Map<String, int> lastMsg = {};
      Map<String, bool> unread = {};
      if (lastMsgStr != null) {
        final decoded = jsonDecode(lastMsgStr) as Map<String, dynamic>;
        lastMsg = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
      if (unreadStr != null) {
        final decoded = jsonDecode(unreadStr) as Map<String, dynamic>;
        unread = decoded.map((k, v) => MapEntry(k, v == true));
      }
      lastMsg[friendUid] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      unread[friendUid] = true;
      await prefs.setString('last_msg_map_cache', jsonEncode(lastMsg));
      await prefs.setString('unread_map_cache', jsonEncode(unread));

      // 2. Sync authoritative ledger balance from Firestore in the background
      final ledgerStr = prefs.getString('cached_ledger_map');
      Map<String, double> ledgerMap = {};
      if (ledgerStr != null) {
        final decoded = jsonDecode(ledgerStr) as Map<String, dynamic>;
        ledgerMap = decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
      }

      try {
        final cid = getChatId(myUid, friendUid);
        final ledgerDoc = await FirebaseFirestore.instance
            .collection('ledger')
            .doc(cid)
            .get()
            .timeout(const Duration(seconds: 4));
        if (ledgerDoc.exists) {
          final data = ledgerDoc.data() ?? {};
          final balance = (data[myUid] as num?)?.toDouble() ?? 0.0;
          ledgerMap[friendUid] = balance;
        } else {
          ledgerMap.remove(friendUid);
        }
        await prefs.setString('cached_ledger_map', jsonEncode(ledgerMap));
      } catch (e) {
        debugPrint('[FCM] Error fetching ledger in background: $e');
      }

      // 3. Pre-sort cached friends so cold launch renders instantly with zero jump
      final friendsStr = prefs.getString('cached_enriched_friends');
      if (friendsStr != null) {
        final decoded = jsonDecode(friendsStr) as List<dynamic>;
        final friends = decoded
            .map((e) => FriendModel.fromJsonMap(e as Map<String, dynamic>))
            .toList();
        if (friends.isNotEmpty) {
          final unreadState = UnreadState(
            unread: Map.unmodifiable(unread),
            lastMsgSeconds: Map.unmodifiable(lastMsg),
            loaded: true,
          );
          final sorted = FirestoreService.instance.sortHomeFriends(friends, unreadState, ledgerMap);
          final jsonList = sorted.map((f) => f.toJsonMap()).toList();
          await prefs.setString('cached_enriched_friends', jsonEncode(jsonList));
        }
      }
    } catch (_) {
    }
  }

  // If the message already has a notification block, Android OS automatically
  // displays it in the notification shade. Skip to avoid showing it twice.
  if (message.notification != null) return;

  // Extract from data payload (supports both old and new sender formats)
  final title = message.data['title'] as String? ?? 'SplitIt';
  final body = message.data['body'] as String? ?? '';

  if (body.isEmpty && title == 'SplitIt') return;

  final localNotifs = FlutterLocalNotificationsPlugin();
  const initSettings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  );
  await localNotifs.initialize(initSettings);

  const androidDetails = AndroidNotificationDetails(
    'messages',
    'Messages & Settlements',
    channelDescription: 'Notifications for messages, splits, and payments',
    importance: Importance.max,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
    playSound: true,
  );

  final notifId = (message.data['msgId'] as String?)?.hashCode ?? message.hashCode;

  await localNotifs.show(
    notifId,
    title,
    body,
    const NotificationDetails(android: androidDetails),
    payload: friendUid,
  );
}

class FCMService {
  static final FCMService instance = FCMService._();
  FCMService._();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifs =
      FlutterLocalNotificationsPlugin();

  String? _currentUid;
  String? _pendingFriendUid;
  void Function(String friendUid)? onNotificationTap;

  /// Currently open chat friend UID (to suppress in-chat notification popups while talking live)
  String? activeChatFriendUid;

  // Cached OAuth2 access token
  String? _accessToken;
  int _tokenExpiry = 0;

  String? consumePendingFriendUid() {
    final uid = _pendingFriendUid;
    _pendingFriendUid = null;
    return uid;
  }

  Future<void> init([void Function(String friendUid)? onNotificationTapCallback]) async {
    if (onNotificationTapCallback != null) {
      onNotificationTap = onNotificationTapCallback;
    }

    // 1. Request FCM permissions
    await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 2. Request Android 13+ runtime POST_NOTIFICATIONS permission
    final androidPlugin = _localNotifs
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    // 3. Register high-importance Android Notification Channels
    const messagesChannel = AndroidNotificationChannel(
      'messages',
      'Messages & Settlements',
      description: 'Notifications for messages, splits, and payments',
      importance: Importance.max,
      playSound: true,
    );
    const legacyChannel = AndroidNotificationChannel(
      'high_importance_channel',
      'High Importance Notifications',
      description: 'High importance alerts',
      importance: Importance.max,
      playSound: true,
    );

    await androidPlugin?.createNotificationChannel(messagesChannel);
    await androidPlugin?.createNotificationChannel(legacyChannel);

    // 4. Initialize local notifications for foreground display
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _localNotifs.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          UnreadService.instance.updateFromNotification(payload);
          _handleNotificationOpen(payload);
        }
      },
    );

    // 5. Foreground message listener (handles both notification and data-only messages)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final title = message.notification?.title ?? message.data['title'] as String? ?? 'SplitIt';
      final body = message.notification?.body ?? message.data['body'] as String? ?? '';
      final friendUid = message.data['friendUid'] as String?;

      final myUid = FirebaseAuth.instance.currentUser?.uid;
      if (myUid != null && friendUid != null && friendUid.isNotEmpty) {
        try {
          final cid = getChatId(myUid, friendUid);
          FirebaseFirestore.instance.collection('chatReads').doc('${cid}_$myUid').set({
            'lastDelivered': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } catch (_) {}
        UnreadService.instance.updateFromNotification(friendUid);
      }

      debugPrint('[FCM] Foreground message received: title=$title, body=$body');

      // If user is actively inside this chat right now, suppress foreground banner
      if (friendUid != null && friendUid == activeChatFriendUid) {
        debugPrint('[FCM] Suppressed foreground notification because chat with $friendUid is active');
        return;
      }

      if (body.isNotEmpty || title != 'SplitIt') {
        _localNotifs.show(
          message.hashCode,
          title,
          body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'messages',
              'Messages & Settlements',
              importance: Importance.max,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher',
              playSound: true,
            ),
          ),
          payload: friendUid,
        );
      }
    });

    // 6. Background message tap (app was backgrounded and resumed)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final friendUid = (message.data['friendUid'] ?? message.data['senderUid'] ?? message.data['fromUid']) as String?;
      if (friendUid != null && friendUid.isNotEmpty) {
        UnreadService.instance.updateFromNotification(friendUid);
        _handleNotificationOpen(friendUid);
      }
    });

    // 7. Cold start message tap (app was closed when user tapped notification)
    final initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      final friendUid = (initialMessage.data['friendUid'] ?? initialMessage.data['senderUid'] ?? initialMessage.data['fromUid']) as String?;
      if (friendUid != null && friendUid.isNotEmpty) {
        UnreadService.instance.updateFromNotification(friendUid);
        _handleNotificationOpen(friendUid);
      }
    }

    // 7b. Cold start from FlutterLocalNotifications tap
    try {
      final localLaunchDetails = await _localNotifs.getNotificationAppLaunchDetails();
      if (localLaunchDetails != null && localLaunchDetails.didNotificationLaunchApp) {
        final payload = localLaunchDetails.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          UnreadService.instance.updateFromNotification(payload);
          _handleNotificationOpen(payload);
        }
      }
    } catch (_) {}

    // 8. Auto-listen for FCM token refresh
    _fcm.onTokenRefresh.listen((newToken) {
      if (_currentUid != null) {
        _saveTokenToFirestore(_currentUid!, newToken);
      }
    });
  }

  void _handleNotificationOpen(String friendUid) {
    if (onNotificationTap != null) {
      onNotificationTap!(friendUid);
    } else {
      _pendingFriendUid = friendUid;
    }
  }

  /// Register FCM token for the currently authenticated user
  Future<void> registerToken(String uid) async {
    _currentUid = uid;
    try {
      final token = await _fcm.getToken();
      if (token != null) {
        await _saveTokenToFirestore(uid, token);
      }
    } catch (e) {
      debugPrint('[FCM] registerToken error: $e');
    }
  }

  Future<void> _saveTokenToFirestore(String uid, String token) async {
    try {
      final firestore = FirebaseFirestore.instance;
      // 1. Subcollection doc expected by Cloud Functions & Web App
      await firestore.collection('users').doc(uid).collection('tokens').doc('fcm').set({
        'token': token,
        'updatedAt': FieldValue.serverTimestamp(),
        'platform': 'android',
      }, SetOptions(merge: true));

      // 2. Also keep fcmTokens array in users/{uid} for backwards compatibility
      await firestore.collection('users').doc(uid).set({
        'fcmTokens': FieldValue.arrayUnion([token]),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FCM] _saveTokenToFirestore error: $e');
    }
  }

  /// Delete token on logout
  Future<void> deleteToken(String uid) async {
    try {
      final token = await _fcm.getToken();
      final firestore = FirebaseFirestore.instance;

      await firestore.collection('users').doc(uid).collection('tokens').doc('fcm').delete();

      if (token != null) {
        await firestore.collection('users').doc(uid).set({
          'fcmTokens': FieldValue.arrayRemove([token]),
        }, SetOptions(merge: true));
      }
      await _fcm.deleteToken();
      _currentUid = null;
    } catch (_) {}
  }

  // ─── Direct FCM HTTP v1 Dispatch ───────────────────────────────────────────

  /// Generates or reuses a valid Google OAuth2 Bearer Access Token for FCM HTTP v1
  Future<String?> _getAccessToken() async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (_accessToken != null && now < _tokenExpiry - 60) return _accessToken;

    try {
      final jwt = JWT(
        {
          'iss': _kSaEmail,
          'scope': 'https://www.googleapis.com/auth/firebase.messaging',
          'aud': 'https://oauth2.googleapis.com/token',
          'iat': now,
          'exp': now + 3600,
        },
      );
      final token = jwt.sign(RSAPrivateKey(_kSaPrivateKey), algorithm: JWTAlgorithm.RS256);

      final res = await http.post(
        Uri.parse('https://oauth2.googleapis.com/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: 'grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=$token',
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _accessToken = data['access_token'] as String?;
        _tokenExpiry = now + ((data['expires_in'] as num?)?.toInt() ?? 3600);
        return _accessToken;
      } else {
        debugPrint('[FCM] Failed to get OAuth2 token: ${res.statusCode} ${res.body}');
        return null;
      }
    } catch (e) {
      debugPrint('[FCM] _getAccessToken exception: $e');
      return null;
    }
  }

  /// Sends a direct FCM HTTP v1 push notification to a recipient UID
  Future<void> sendNotificationToUser({
    required String recipientUid,
    required String title,
    required String body,
    Map<String, String>? data,
  }) async {
    try {
      final firestore = FirebaseFirestore.instance;

      // 1. Look up recipient's FCM token from subcollection first
      String? token;
      final tokenSnap = await firestore
          .collection('users')
          .doc(recipientUid)
          .collection('tokens')
          .doc('fcm')
          .get();

      if (tokenSnap.exists) {
        token = tokenSnap.data()?['token'] as String?;
      }

      // Fallback: check fcmTokens array on user document
      if (token == null || token.isEmpty) {
        final userDoc = await firestore.collection('users').doc(recipientUid).get();
        final rawTokens = userDoc.data()?['fcmTokens'];
        if (rawTokens is List && rawTokens.isNotEmpty) {
          token = rawTokens.last as String?;
        }
      }

      if (token == null || token.isEmpty) {
        debugPrint('[FCM] No push token found for user $recipientUid — skipping');
        return;
      }

      // 2. Obtain Google OAuth2 access token
      final accessToken = await _getAccessToken();
      if (accessToken == null) {
        debugPrint('[FCM] Unable to authenticate with Google FCM v1');
        return;
      }

      // 3. Dispatch both system notification and data payload with high priority.
      final payload = {
        'message': {
          'token': token,
          'notification': {
            'title': title,
            'body': body,
          },
          'data': {
            'title': title,
            'body': body,
            'friendUid': _currentUid ?? '',
            'recipientUid': recipientUid,
            ...?data,
          },
          'android': {
            'priority': 'HIGH',
            'notification': {
              'channel_id': 'messages',
              'sound': 'default',
              'default_sound': true,
              'default_vibrate_timings': true,
              'notification_priority': 'PRIORITY_MAX',
              'visibility': 'PUBLIC',
              'icon': 'ic_launcher',
            },
          },
        },
      };

      final res = await http.post(
        Uri.parse('https://fcm.googleapis.com/v1/projects/$_kSaProjectId/messages:send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(payload),
      );

      debugPrint('[FCM] Dispatched to $recipientUid: status ${res.statusCode}');
    } catch (e) {
      debugPrint('[FCM] sendNotificationToUser error: $e');
    }
  }
}
