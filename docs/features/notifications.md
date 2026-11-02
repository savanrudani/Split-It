# Feature Specification: Notifications & Real-Time Sync

## 1. Feature Purpose
Notifications in SpiltPay ensure that financial actions—such as receiving a split, being asked for money, or having a payment confirmed—reach users immediately, even when the application is backgrounded or terminated.

---

## 2. Notification Triggers & Message Matrix

| Event | Initiator Action | Recipient Notification | Priority |
| :--- | :--- | :--- | :--- |
| **New Text Message** | User sends chat text | `[Sender]: [Message Text]` | High |
| **Group / Direct Split** | Creator saves a split | `[Sender]: 🧾 Created a split` | High |
| **Payment Sent** | Payer taps "I Paid" | `[Sender]: 💳 Sent a payment` | High |
| **Payment Confirmed** | Receiver taps "Confirm Received" | `[Sender]: ✅ Payment confirmed` | High |
| **Money Request** | User sends money request | `[Sender]: 📩 Requested money` | High |
| **Payment Reminder** | User taps "Remind" (30-min cooldown) | `[Sender]: 🔔 Payment reminder` | High |

---

## 3. Client-Side Lifecycle & Direct Routing

### 3.1 App in Foreground
* FCM message is received via `FirebaseMessaging.onMessage`.
* If the user is currently viewing the chat with the sender (`_activeChatFriendUid == senderUid`), the sound and banner are suppressed to prevent distracting the user.
* If the user is on the Home Screen, Expense Tab, or another friend's chat, a heads-up banner is presented using `FlutterLocalNotificationsPlugin`.

### 3.2 App in Background or Terminated
* Handled by the native Android system notification tray.
* Tapping the notification invokes the app with the payload `data: { friendUid: "<uid>" }`.
* The application reads `friendUid`, fetches the friend profile, and immediately pushes `ChatScreen` onto the navigation stack.

---

## 4. Unread Badges & Read Receipts

### 4.1 In-App Unread Counter
* Managed by [`UnreadService`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/data/services/unread_service.dart).
* For each connected friend:
  * Queries `chats/{chatId}/messages` where `createdAt > lastRead` and `senderUid == friendUid`.
  * Computes the unread message count and displays a blue badge indicator on the friend card on the Home Screen.

### 4.2 Clearing Unread Status
* When the user opens `ChatScreen`, `FirestoreService.instance.markChatRead(chatId, myUid)` is called.
* Writes server timestamp to `chatReads/${chatId}_${myUid}.lastRead`.
* Automatically clears the unread badge on the Home Screen and turns outgoing single ticks into double green/blue ticks for the friend.
