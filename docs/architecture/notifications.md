# Push Notification Infrastructure

SpiltPay provides instant, reliable push notifications for payments, money requests, and chat events using Firebase Cloud Messaging (FCM) and Cloud Functions.

---

## 1. Notification Subsystem Components

```mermaid
graph LR
    A[Firestore Write: chats/{cid}/messages] --> B[Cloud Function: onNewMessage]
    B -->|3s Debounce & Token Lookup| C[FCM HTTP v1 Server]
    C -->|High Priority Push| D[Android System / Google Play Services]
    D -->|Foreground| E[FlutterLocalNotifications Plugin]
    D -->|Background / Terminated| F[Android System Tray]
    E --> G[Interactive In-App Banner]
    F -->|User Tap with friendUid payload| H[Deep-Link Directly to ChatScreen]
```

---

## 2. Client-Side Implementation (`spilt_native/lib/data/services/fcm_service.dart`)

### 2.1 FCM Token Lifecycle
* During user authentication, `FCMService.instance.init(uid)` is invoked.
* The device requests notification permissions via `permission_handler` and `FirebaseMessaging.instance.requestPermission()`.
* The device token is retrieved (`FirebaseMessaging.instance.getToken()`) and persisted in Firestore at `users/{uid}/tokens/fcm`:
  ```dart
  await _db.doc('users/$uid/tokens/fcm').set({
    'token': token,
    'updatedAt': FieldValue.serverTimestamp(),
  });
  ```
* A token refresh listener (`onTokenRefresh`) automatically updates Firestore whenever Google Play Services rotates the FCM token.

### 2.2 Android Notification Channel
An Android Notification Channel with maximum priority is created at startup:
* **Channel ID**: `messages`
* **Name**: `Messages & Settlements`
* **Importance**: `Importance.max`
* **Priority**: `Priority.high`
* **Sound**: Default system notification tone.

### 2.3 Handling Notification States
1. **Foreground**: When the app is in the foreground, `FirebaseMessaging.onMessage` receives the payload and displays a native heads-up banner using `FlutterLocalNotificationsPlugin`.
2. **Background / Terminated**: Handled by the top-level background isolate function `@pragma('vm:entry-point') Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message)`.
3. **Notification Tap**: The payload contains `data: { friendUid: "<uid>" }`. When the user taps the notification, the app navigates directly to the specific friend's chat screen.

### 2.4 Direct FCM HTTP v1 Dispatch
* To guarantee free, immediate delivery without relying on external cloud function hosting, `FCMService` generates Google OAuth2 access tokens via a Service Account and communicates directly with `https://fcm.googleapis.com/v1/projects/{projectId}/messages:send`.
* In `FirestoreService.addMessage()`, every message (text, split, moneyRequest, payment, paymentRequest) automatically triggers asynchronous notification dispatch to the recipient UID.
* Payload is dispatched as high-priority data messages to ensure single, non-duplicated notification delivery across all clients.

---

## 3. Server-Side Debounce & Ghost Notification Prevention

In financial messaging apps, users occasionally send a payment request or test message and delete it within 1-2 seconds. Without server-side validation, a push notification would reach the friend's lock screen even though the message no longer exists.

* **3-Second Debounce Rule**: The backend Cloud Function (`functions/index.js`) pauses for 3 seconds before querying the message doc:
  ```javascript
  await new Promise((resolve) => setTimeout(resolve, 3000));
  const msgSnap = await db.doc(`chats/${chatId}/messages/${msgId}`).get();
  if (!msgSnap.exists) return; // Discard: sender deleted the message
  ```
* **Soft-Deletion Check**: If `deletedFor` contains the recipient's UID, the notification is aborted.
