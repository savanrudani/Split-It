import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:http/http.dart' as http;
import 'dart:typed_data';
import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'package:path_provider/path_provider.dart';
import 'splash_screen.dart';

// ─── Service Account for FCM HTTP v1 API ─────────────────────────────────────
const _kSaEmail     = 'firebase-adminsdk-fbsvc@spiltapp-b3f9c.iam.gserviceaccount.com';
const _kSaProjectId = 'spiltapp-b3f9c';
const _kSaPrivateKey = '''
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

// ─── FCM: top-level background/terminated message handler ────────────────────
// Must be a top-level function (not a class method).
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialized by the time this runs.
  debugPrint('FCM background message: ${message.messageId}');
  
  // Need to initialize flutter_local_notifications in this background isolate
  const initSettings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  );
  await _localNotif.initialize(initSettings);

  // Show a styled notification with action buttons even in background.
  final title = message.notification?.title ?? message.data['title'] ?? 'SpiltPay';
  final body  = message.notification?.body  ?? message.data['body']  ?? '';
  _showStyledNotification(title: title, body: body, data: message.data);
}

// ─── Local-notification channels (Android 8+) ────────────────────────────────
const _kChannelId      = 'high_importance_channel';
const _kChannelName    = 'Spilt Notifications';
const _kChannelDesc    = 'Important alerts from Spilt';
const _kPaymentChannel = 'payment_channel';
const _kPayChannelName = 'Payment Alerts';
const _kPayChannelDesc = 'Payment confirmation and receipt alerts';

final FlutterLocalNotificationsPlugin _localNotif =
    FlutterLocalNotificationsPlugin();

String _chatId(String uid1, String uid2) {
  final list = [uid1, uid2];
  list.sort();
  return list.join('_');
}

Future<void> _handleNotificationActionInFirestore(String actionId, Map<String, dynamic> data) async {
  try {
    await Firebase.initializeApp();
    final db = FirebaseFirestore.instance;
    final friendUid = data['friendUid'] ?? '';
    final msgId = data['msgId'] ?? '';
    final chatId = data['chatId'] ?? '';
    final senderUid = data['senderUid'] ?? '';
    final toUid = data['toUid'] ?? '';
    final requestId = data['requestId'] ?? '';
    final amount = double.tryParse(data['amount'] ?? '0') ?? 0.0;

    if (actionId == 'action_received') {
      if (chatId.isEmpty || msgId.isEmpty || toUid.isEmpty || senderUid.isEmpty) return;
      await db.runTransaction((tx) async {
        final ledgerRef = db.collection('ledger').doc(chatId);
        final ledgerSnap = await tx.get(ledgerRef);
        final lData = ledgerSnap.exists ? ledgerSnap.data()! : <String, dynamic>{};
        final receiverBalance = (lData[toUid] as num?)?.toDouble() ?? 0.0;
        final newReceiverBalance = receiverBalance - amount;
        tx.set(ledgerRef, {
          toUid: newReceiverBalance,
          senderUid: -newReceiverBalance,
        }, SetOptions(merge: true));

        final msgRef = db.collection('chats').doc(chatId).collection('messages').doc(msgId);
        tx.update(msgRef, {
          'type': 'payment',
          'confirmedByUid': toUid,
          'text': 'Confirmed receipt of ₹${amount.toStringAsFixed(2)}',
        });
      });
    } else if (actionId == 'action_not_received') {
      if (chatId.isEmpty || msgId.isEmpty) return;
      await db.collection('chats').doc(chatId).collection('messages').doc(msgId).update({
        'type': 'pendingPayment',
        'disputed': true,
      });
    } else if (actionId == 'action_accept') {
      final fromUid = data['fromUid'] ?? '';
      if (requestId.isEmpty || toUid.isEmpty || fromUid.isEmpty) return;
      await db.runTransaction((tx) async {
        final reqRef = db.collection('friendRequests').doc(requestId);
        tx.delete(reqRef);
        final myFriendRef = db.collection('users').doc(toUid).collection('friends').doc(fromUid);
        final theirFriendRef = db.collection('users').doc(fromUid).collection('friends').doc(toUid);
        tx.set(myFriendRef, {'uid': fromUid, 'addedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
        tx.set(theirFriendRef, {'uid': toUid, 'addedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      });
    } else if (actionId == 'action_decline') {
      if (requestId.isEmpty) return;
      await db.collection('friendRequests').doc(requestId).delete();
    }
  } catch (e) {
    debugPrint('Firestore action error: $e');
  }
}

// Must be top-level. Called when user taps an action button on a notification
// while app is in background or terminated.
@pragma('vm:entry-point')
void _onBackgroundNotificationResponse(NotificationResponse response) async {
  final payload = response.payload ?? '';
  final actionId = response.actionId ?? '';
  debugPrint('[Notif] Background action: $actionId payload: $payload');
  
  Map<String, dynamic> data = {};
  try { data = jsonDecode(payload) as Map<String, dynamic>; } catch (_) {}
  
  // Directly write to Firestore without waking the WebView
  await _handleNotificationActionInFirestore(actionId, data);
  
  // Pipes the action into the stream so the widget can handle it when alive
  _notifActionStream.add(response);
}

// Top-level stream — bridges top-level callbacks -> widget state
final _notifActionStream = StreamController<NotificationResponse>.broadcast();

// Top-level foreground handler — called when user taps a notification or action button
// while the app is in the foreground.
@pragma('vm:entry-point')
void _onForegroundNotificationResponse(NotificationResponse response) {
  debugPrint('[Notif] Foreground action: ${response.actionId} payload: ${response.payload}');
  _notifActionStream.add(response);
}

// ─── Top-level styled notification display ────────────────────────────────────
// Top-level so it can be called from both the background isolate and the widget.
void _showStyledNotification({
  required String title,
  required String body,
  required Map<String, dynamic> data,
}) {
  final notifType = data['notifType'] ?? 'message';
  final payload   = jsonEncode(data);
  final id        = DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF;

  final androidDetails = AndroidNotificationDetails(
    _kPaymentChannel,
    _kPayChannelName,
    channelDescription: _kPayChannelDesc,
    importance: Importance.max,
    priority: Priority.high,
    showWhen: true,
    styleInformation: BigTextStyleInformation(
      body,
      contentTitle: title,
      summaryText: 'SpiltPay',
    ),
  );

  _localNotif.show(
    id,
    title,
    body,
    NotificationDetails(android: androidDetails),
    payload: payload,
  );
}

// Switch to kLocalUrl during local development (run: adb reverse tcp:3000 tcp:3000)
const String kLocalUrl = 'http://192.168.1.5:3000'; // ← replace with your PC's WiFi IP
const String kProdUrl = 'https://nimble-caramel-905230.netlify.app';
const String kWebAppUrl = kProdUrl;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation to portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Firebase must be awaited before FCM setup.
  await Firebase.initializeApp();

  // Register background handler BEFORE any other FCM calls.
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Initialise flutter_local_notifications (foreground display on Android).
  const initSettings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  );
  await _localNotif.initialize(
    initSettings,
    onDidReceiveNotificationResponse: _onForegroundNotificationResponse,
    onDidReceiveBackgroundNotificationResponse: _onBackgroundNotificationResponse,
  );

  // Create notification channels.
  final androidPlugin = _localNotif
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  await androidPlugin?.createNotificationChannel(
    const AndroidNotificationChannel(
      _kChannelId,
      _kChannelName,
      description: _kChannelDesc,
      importance: Importance.max,
    ),
  );
  await androidPlugin?.createNotificationChannel(
    const AndroidNotificationChannel(
      _kPaymentChannel,
      _kPayChannelName,
      description: _kPayChannelDesc,
      importance: Importance.max,
    ),
  );

  runApp(const SpiltApp());
}

class SpiltApp extends StatelessWidget {
  const SpiltApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpiltPay',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF667EEA)),
        useMaterial3: true,
      ),
      home: const _KeepAliveShell(),
    );
  }
}

// Keeps the WebView alive in memory — never reloads when app resumes
class _KeepAliveShell extends StatefulWidget {
  const _KeepAliveShell();
  @override
  State<_KeepAliveShell> createState() => _KeepAliveShellState();
}

class _KeepAliveShellState extends State<_KeepAliveShell> {
  bool _showSplash = true;
  final ValueNotifier<bool> _isReady = ValueNotifier(false);

  @override
  void dispose() {
    _isReady.dispose();
    super.dispose();
  }

  void _onSplashDone() {
    if (mounted) setState(() => _showSplash = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // WebView always loads in background while splash plays
        IndexedStack(index: 0, children: [WebViewPage(onAppReady: () => _isReady.value = true)]),
        if (_showSplash)
          SplashScreen(onComplete: _onSplashDone, isReady: _isReady),
      ],
    );
  }
}

class WebViewPage extends StatefulWidget {
  final VoidCallback? onAppReady;
  const WebViewPage({super.key, this.onAppReady});
  @override
  State<WebViewPage> createState() => _WebViewPageState();
}

class _WebViewPageState extends State<WebViewPage> with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  late final WebViewController _controller;
  bool _darkMode = false;

  // FCM v1 OAuth2 token cache
  String? _accessToken;
  int _tokenExpiry = 0;

  // Subscription to notification action stream
  StreamSubscription<NotificationResponse>? _notifSubscription;

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
    serverClientId: '1067266274012-ovg3jsidf452u2jn35gupq5g0043tfc6.apps.googleusercontent.com',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateSystemUI(false);
    _initWebView();

    // Listen to notification action button taps (foreground + background)
    _notifSubscription = _notifActionStream.stream.listen((response) {
      _handlePayloadAction(
        actionId: response.actionId ?? '',
        payload: response.payload ?? '',
      );
    });

    // FCM setup — runs after the first frame so context is valid.
    WidgetsBinding.instance.addPostFrameCallback((_) => _initFCM());
  }

  // ─── FCM setup ─────────────────────────────────────────────────────────────
  Future<void> _initFCM() async {
    final messaging = FirebaseMessaging.instance;

    // 1. Request permission (Android 13+ / iOS).
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 2. Get token and forward it to the WebApp so the server can store it.
    final token = await messaging.getToken();
    if (token != null) {
      debugPrint('FCM token: $token');
      // Reduced delay — local assets load fast so WebView is ready in ~1s
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) _sendToWeb('onFCMToken', token);
      });
    }

    // Refresh token whenever it rotates.
    messaging.onTokenRefresh.listen((newToken) {
      if (mounted) _sendToWeb('onFCMToken', newToken);
    });

    // 3. Foreground messages — show a styled local notification with action buttons.
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        _showStyledNotification(
          title: notification.title ?? 'Spilt',
          body: notification.body ?? '',
          data: message.data,
        );
      }
      // Also forward data payload to the WebApp.
      if (message.data.isNotEmpty) {
        _sendToWeb('onFCMData', jsonEncode(message.data));
      }
    });

    // 4. Background tap — app was in background when user tapped notification.
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationTap(message.data);
    });

    // 5. Terminated tap — app was closed when user tapped notification.
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage.data);
    }

    // 6. Handle app-launch from notification tap (app was terminated).
    _localNotif.getNotificationAppLaunchDetails().then((details) {
      if (details?.didNotificationLaunchApp == true) {
        final payload = details!.notificationResponse?.payload ?? '';
        _handlePayloadAction(
          actionId: details.notificationResponse?.actionId ?? '',
          payload: payload,
        );
      }
    });
  }


  // ─── Handle a notification action button tap ───────────────────────────────
  void _handlePayloadAction({required String actionId, required String payload}) async {
    Map<String, dynamic> data = {};
    try { data = jsonDecode(payload) as Map<String, dynamic>; } catch (_) {}
    // First apply to Firestore natively
    await _handleNotificationActionInFirestore(actionId, data);

    final friendUid = data['friendUid'] ?? '';

    switch (actionId) {
      case 'action_received':
        _sendToWeb('onNotificationAction', jsonEncode({'action': 'received', 'friendUid': friendUid}));
        break;
      case 'action_not_received':
        _sendToWeb('onNotificationAction', jsonEncode({'action': 'notReceived', 'friendUid': friendUid}));
        break;
      case 'action_accept':
        _sendToWeb('onNotificationAction', jsonEncode({'action': 'acceptFriendRequest', 'friendUid': friendUid}));
        break;
      case 'action_decline':
        _sendToWeb('onNotificationAction', jsonEncode({'action': 'declineFriendRequest', 'friendUid': friendUid}));
        break;
      case 'action_paid':
        // Payer confirmed payment from notification — send to WebApp
        _sendToWeb('onUPIResponse', 'PAYER_CONFIRMED');
        break;
      case 'action_not_paid':
        // Payer says payment failed — cancel pending
        _sendToWeb('onUPIResponse', 'PAYER_CANCELLED');
        break;
      case 'action_open_chat':
      default:
        if (friendUid.isNotEmpty) _sendToWeb('onFCMOpen', friendUid);
        break;
    }
  }



  void _handleNotificationTap(Map<String, dynamic> data) {
    debugPrint('Notification tapped: $data');
    final friendUid = data['friendUid'] ?? '';
    if (friendUid.isNotEmpty) {
      _sendToWeb('onFCMOpen', friendUid);
    }
  }

  @override
  void dispose() {
    _notifSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // App came back to foreground — cancel any pending payer reminder.
      _localNotif.cancel(77771);
      // Tell JS to re-enable Firestore network.
      try {
        _controller.runJavaScript(
          "if (window.onAppResumed) { window.onAppResumed(); }"
        );
      } catch (_) {}
    } else if (state == AppLifecycleState.paused) {
      // App going to background — check if payer has an unanswered payment confirmation.
      // If yes, schedule a local notification reminder so they don't forget.
      _schedulePendingPayerReminder();
    }
  }

  /// Reads localStorage from the WebView to check if there is a pending payer
  /// confirmation (the "Did you pay?" dialog was shown but not answered).
  /// If found, shows a local notification with [Yes, I Paid] / [Not Paid] buttons.
  Future<void> _schedulePendingPayerReminder() async {
    try {
      final result = await _controller.runJavaScriptReturningResult(
        "localStorage.getItem('pendingPayConfirm') || ''"
      );
      final raw = result.toString().replaceAll('"', '').replaceAll("'", '');
      if (raw.isEmpty || raw == 'null') return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final friendName = data['friendName'] ?? 'your friend';
      final amount     = data['amount']     ?? '';
      final friendUid  = data['friendUid']  ?? '';
      _showStyledNotification(
        title: 'Payment Pending 💸',
        body:  'Did your payment of ₹$amount to $friendName go through? Please confirm.',
        data:  {'notifType': 'payerConfirm', 'friendUid': friendUid, 'amount': '$amount'},
      );
    } catch (e) {
      debugPrint('[Reminder] Error reading pendingPayConfirm: $e');
    }
  }

  void _updateSystemUI(bool dark) {
    final bgColor = dark ? const Color(0xFF0F0F1A) : const Color(0xFFF7F8FC);
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: bgColor,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: bgColor,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ));
  }

  void _initWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFF7F8FC))
      ..enableZoom(false)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (req) {
          if (req.url.contains('accounts.google.com')) {
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..addJavaScriptChannel('Android', onMessageReceived: _handleJSMessage)
      ..loadFlutterAsset('assets/web/index.html');
  }

  void _handleJSMessage(JavaScriptMessage message) {
    final parts = message.message.split('|');
    debugPrint('JS->Flutter: ${message.message}');
    switch (parts[0]) {
      case 'googleSignIn':
        _handleGoogleSignIn();
        break;
      case 'darkMode':
        setState(() => _darkMode = parts.length > 1 && parts[1] == 'true');
        _updateSystemUI(parts.length > 1 && parts[1] == 'true');
        break;
      case 'shareImage':
        if (parts.length >= 3) {
          _shareImage(parts[1], parts.sublist(2).join('|'));
        }
        break;
      case 'appReady':
        widget.onAppReady?.call();
        _controller.runJavaScript(
          "try { var dm = localStorage.getItem('darkMode') === 'true'; window.Android.postMessage('darkMode|' + dm); } catch(e) {}"
        );
        break;
      case 'closeApp':
        // React says we're on home — allow the app to close
        SystemNavigator.pop();
        break;
      case 'getContacts':
        _handleGetContacts();
        break;
      case 'sendNotification':
        // Format: sendNotification|<fcmToken>|<title>|<body>|<friendUid>|<notifType>|<amount>|<chatId>|<splitId>|<msgId>|<senderUid>|<toUid>|<requestId>
        if (parts.length >= 4) {
          _sendFlutterNotification(
            token:      parts[1],
            title:      parts[2],
            body:       parts.length > 3 ? parts[3] : '',
            friendUid:  parts.length > 4 ? parts[4] : '',
            notifType:  parts.length > 5 ? parts[5] : 'message',
            amount:     parts.length > 6 ? parts[6] : '',
            chatId:     parts.length > 7 ? parts[7] : '',
            splitId:    parts.length > 8 ? parts[8] : '',
            msgId:      parts.length > 9 ? parts[9] : '',
            senderUid:  parts.length > 10 ? parts[10] : '',
            toUid:      parts.length > 11 ? parts[11] : '',
            requestId:  parts.length > 12 ? parts[12] : '',
          );
        }
        break;
      case 'requestFCMToken':
        // Re-send the current FCM token to JS — called after logout + re-login
        _resendFCMToken();
        break;
      case 'getInstalledUPIApps':
        _getInstalledUPIApps();
        break;
      case 'shareQRToApp':
        // Format: shareQRToApp|<packageName>|<base64png>|<text>
        if (parts.length >= 4) {
          _shareQRToApp(parts[1], parts[2], parts.sublist(3).join('|'));
        }
        break;
    }
  }

  Future<void> _resendFCMToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && mounted) {
        _sendToWeb('onFCMToken', token);
        debugPrint('[FCM] Re-sent token after re-login');
      }
    } catch (e) {
      debugPrint('[FCM] Error re-sending token: $e');
    }
  }

  // ─── FCM HTTP v1 via Dart (no CORS) ────────────────────────────────────────
  Future<String> _getAccessToken() async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (_accessToken != null && now < _tokenExpiry - 60) return _accessToken!;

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
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    _accessToken = data['access_token'] as String?;
    _tokenExpiry = now + ((data['expires_in'] as num?)?.toInt() ?? 3600);
    debugPrint('[FCM] Got access token');
    return _accessToken!;
  }

  Future<void> _sendFlutterNotification({
    required String token,
    required String title,
    required String body,
    String friendUid  = '',
    String notifType  = 'message',
    String amount     = '',
    String chatId     = '',
    String splitId    = '',
    String msgId      = '',
    String senderUid  = '',
    String toUid      = '',
    String requestId  = '',
  }) async {
    try {
      final accessToken = await _getAccessToken();
      final res = await http.post(
        Uri.parse('https://fcm.googleapis.com/v1/projects/$_kSaProjectId/messages:send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'message': {
            'token': token,
            // Only sending data makes this a "data message"
            // This forces Android to ALWAYS run our background handler instead of 
            // bypassing it and showing a default system notification without buttons.
            'data': {
              'title':     title,
              'body':      body,
              'friendUid': friendUid,
              'notifType': notifType,
              'amount':    amount,
              'chatId':    chatId,
              'splitId':   splitId,
              'msgId':     msgId,
              'senderUid': senderUid,
              'toUid':     toUid,
              'requestId': requestId,
            },
            'android': {'priority': 'HIGH'},
          },
        }),
      );
      debugPrint('[FCM] v1 response: \${res.statusCode} \${res.body}');
    } catch (e) {
      debugPrint('[FCM] error: \$e');
    }
  }

  void _sendToWeb(String fn, String data) {
    final safe = data.replaceAll("'", "\\'");
    _controller.runJavaScript("window.$fn('$safe')");
    debugPrint('Flutter->JS: $fn($safe)');
  }

  Future<void> _handleGetContacts() async {
    try {
      final granted = await FlutterContacts.requestPermission(readonly: true);
      if (!granted) {
        _sendToWeb('onContactsResult', 'DENIED');
        return;
      }
      final contacts = await FlutterContacts.getContacts(withProperties: true);
      // Extract name + all phone numbers (normalized: digits only)
      final List<Map<String, String>> result = [];
      for (final c in contacts) {
        for (final phone in c.phones) {
          final raw = phone.number.replaceAll(RegExp(r'[^\d]'), '');
          // Keep last 10 digits for matching
          final normalized = raw.length >= 10 ? raw.substring(raw.length - 10) : raw;
          if (normalized.isNotEmpty) {
            result.add({'name': c.displayName, 'phone': normalized});
          }
        }
      }
      final json = jsonEncode(result);
      _sendToWeb('onContactsResult', json);
    } catch (e) {
      debugPrint('Contacts error: $e');
      _sendToWeb('onContactsResult', 'ERROR');
    }
  }

  static const _shareChannel = MethodChannel('com.spiltapp/share');

  /// Queries Kotlin for installed UPI apps and sends result to JS as onUPIApps
  Future<void> _getInstalledUPIApps() async {
    try {
      final json = await _shareChannel.invokeMethod<String>('getInstalledUPIApps') ?? '[]';
      _sendToWeb('onUPIApps', json);
    } catch (e) {
      debugPrint('getInstalledUPIApps error: $e');
      _sendToWeb('onUPIApps', '[]');
    }
  }

  /// Shares QR image to a specific UPI app by package name
  Future<void> _shareQRToApp(String packageName, String base64png, String text) async {
    try {
      await _shareChannel.invokeMethod('shareQRToApp', {
        'package': packageName,
        'base64': base64png,
        'text': text,
      });
      // Native share complete, web modal handles confirmation
    } catch (e) {
      debugPrint('shareQRToApp error: $e');
      // Fallback to generic share sheet
      _shareImage(base64png, text);
    }
  }

  Future<void> _shareImage(String base64png, String text) async {
    try {
      // Try to share directly to Google Pay via our method channel
      await _shareChannel.invokeMethod('shareToGPay', {
        'base64': base64png,
        'text': text,
      });
      // After the share/GPay screen closes, the web modal handles confirmation
    } catch (e) {
      debugPrint('shareToGPay error: $e — falling back to share_plus');
      // Fallback: write file and use generic share sheet
      try {
        final bytes = base64Decode(base64png);
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/pay-qr.png');
        await file.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(file.path)], text: text);
        // After the share screen closes, the web modal handles confirmation
      } catch (e2) {
        debugPrint('Share fallback error: $e2');
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    try {
      // Ensure Firebase is initialized before sign-in
      await Firebase.app();
      // Always disconnect so the account picker shows every time
      await _googleSignIn.signOut();
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        debugPrint('Google sign-in: user cancelled');
        _sendToWeb('onGoogleSignInResult', 'CANCELLED');
        return;
      }
      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken ?? '';
      final accessToken = googleAuth.accessToken ?? '';
      if (idToken.isEmpty) {
        debugPrint('Google sign-in: idToken is empty — check SHA-1 in Firebase console');
        _sendToWeb('onGoogleSignInResult', 'ERROR:idToken is empty. Add your SHA-1 to Firebase console.');
        return;
      }
      debugPrint('Google sign-in success, idToken length: ${idToken.length}');
      _sendToWeb('onGoogleSignInResult', 'SUCCESS|$idToken|$accessToken');
    } catch (e) {
      debugPrint('Google sign-in error TYPE: ${e.runtimeType}');
      debugPrint('Google sign-in error: $e');
      _sendToWeb('onGoogleSignInResult', 'ERROR:${e.toString()}');
    }
  }

  Future<void> _launchUPI({
    required String upiId,
    required String name,
    required String amount,
    required String txnRef,
  }) async {
    // Standard UPI deep link — works with GPay, PhonePe, Paytm etc.
    final upiUri = Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: {
        'pa': upiId,
        'pn': name,
        'tn': 'SplitPay Settlement',
        'am': amount,
        'cu': 'INR',
        'tr': txnRef,
      },
    );

    debugPrint('Launching UPI: $upiUri');

    bool launched = false;

    // Try standard upi:// first
    try {
      launched = await launchUrl(upiUri, mode: LaunchMode.platformDefault);
    } catch (e) {
      debugPrint('upi:// launch failed: $e');
    }

    // Fallback: tez:// (GPay native scheme)
    if (!launched) {
      final tezUri = Uri(
        scheme: 'tez',
        host: 'upi',
        path: '/pay',
        queryParameters: {
          'pa': upiId,
          'pn': name,
          'tn': 'SplitPay Settlement',
          'am': amount,
          'cu': 'INR',
          'tr': txnRef,
        },
      );
      try {
        launched = await launchUrl(tezUri, mode: LaunchMode.platformDefault);
      } catch (e) {
        debugPrint('tez:// launch failed: $e');
      }
    }

    if (launched) {
      // The web-based modal handles confirmation now
    } else {
      _sendToWeb('onUPIResponse', 'NO_UPI_APP');
    }
  }


  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        await _controller.runJavaScript("window.onFlutterBack && window.onFlutterBack();");
      },
      child: Scaffold(
        backgroundColor: _darkMode ? const Color(0xFF0F0F1A) : const Color(0xFFF7F8FC),
       body: SafeArea(
        bottom: false,
       child: ScrollConfiguration(
    behavior: const ScrollBehavior().copyWith(scrollbars: false),
    child: WebViewWidget(controller: _controller),
  ),
),
      ),
    );
  }

}
