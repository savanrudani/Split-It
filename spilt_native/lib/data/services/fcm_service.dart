import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../core/utils/chat_id.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  debugPrint('[FCM] Background message received: data=${message.data}, notif=${message.notification?.title}');

  final friendUid = message.data['friendUid'] as String?;
  final myUid = message.data['recipientUid'] as String? ?? FirebaseAuth.instance.currentUser?.uid;
  if (myUid != null && myUid.isNotEmpty && friendUid != null && friendUid.isNotEmpty) {
    try {
      final cid = getChatId(myUid, friendUid);
      await FirebaseFirestore.instance.collection('chatReads').doc('${cid}_$myUid').set({
        'lastDelivered': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FCM] Error updating lastDelivered in background: $e');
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

  await localNotifs.show(
    message.hashCode,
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
      }

      debugPrint('[FCM] Foreground message received: title=$title, body=$body');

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
      final friendUid = message.data['friendUid'] as String?;
      if (friendUid != null && friendUid.isNotEmpty) {
        _handleNotificationOpen(friendUid);
      }
    });

    // 7. Cold start message tap (app was closed when user tapped notification)
    final initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      final friendUid = initialMessage.data['friendUid'] as String?;
      if (friendUid != null && friendUid.isNotEmpty) {
        _handleNotificationOpen(friendUid);
      }
    }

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

}
