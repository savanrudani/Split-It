# Backend Architecture (Cloud Functions & Server Triggers)

The backend layer is hosted on Google Cloud Functions v2 under the Firebase project `spiltapp-b3f9c`, located in `functions/`.

---

## 1. Architectural Role

SpiltPay follows a **thick-client, serverless** model:
* Primary business logic (split calculations, ledger balancing, direct Firestore queries) runs directly on the authenticated client using Firebase Security Rules.
* The Cloud Functions backend is reserved for **asynchronous event processing and push notifications**, which cannot safely or reliably be executed on mobile devices when apps are backgrounded or terminated.

---

## 2. Function Implementation: `onNewMessage`

The core cloud trigger is defined in `functions/index.js`:

```javascript
exports.onNewMessage = onDocumentCreated(
  'chats/{chatId}/messages/{msgId}',
  async (event) => { ... }
);
```

### 2.1 Trigger Execution Lifecycle

```mermaid
sequenceDiagram
    autonumber
    participant App as Mobile App
    participant DB as Cloud Firestore
    participant CF as Cloud Function (onNewMessage)
    participant FCM as Firebase Cloud Messaging

    App->>DB: Writes new message doc to chats/{chatId}/messages/{msgId}
    DB-->>CF: Dispatches onDocumentCreated event
    CF->>CF: Extracts senderUid & computes recipientUid from chatId
    Note over CF: Wait 3 seconds (Debounce Period)
    CF->>DB: Reads chats/{chatId}/messages/{msgId}
    alt Message was deleted or deletedFor includes recipient
        CF-->>CF: Abort execution (Skip sending notification)
    else Message exists and is active
        CF->>DB: Reads users/{recipientUid}/tokens/fcm
        alt Token exists
            CF->>FCM: Dispatches high-priority Android notification payload
            FCM-->>App: Displays Heads-Up Notification on Recipient's Device
        end
    end
```

### 2.2 The 3-Second Notification Debounce
In peer-to-peer financial apps, users frequently make rapid typo corrections, cancel money requests immediately after sending, or delete test messages. 
* To prevent "ghost notifications" (where a user receives a push notification for a message that has already been deleted), the cloud function explicitly pauses for **3,000 milliseconds**:
  ```javascript
  await new Promise((resolve) => setTimeout(resolve, 3000));
  const msgSnap = await db.doc(`chats/${chatId}/messages/${msgId}`).get();
  if (!msgSnap.exists) return; // message was deleted — skip notification
  ```
* It also verifies `deletedFor`:
  ```javascript
  const deletedFor = msgSnap.data()?.deletedFor || [];
  if (deletedFor.includes(recipientUid)) return;
  ```

---

## 3. Push Notification Message Types & Payloads

The cloud function determines the notification text dynamically based on the `type` field:

| Message `type` | Notification Title | Notification Body | Purpose |
| :--- | :--- | :--- | :--- |
| `text` | Sender Name | `text` content | Direct chat message |
| `split` | Sender Name | `🧾 Created a split` | New shared expense added to ledger |
| `pendingPayment` | Sender Name | `💳 Sent a payment` | Friend marked payment as sent |
| `payment` | Sender Name | `✅ Payment confirmed` | Creditor verified receipt of funds |
| `moneyRequest` | Sender Name | `📩 Requested money` | Request to settle balance |
| `paymentRequest` | Sender Name | `🔔 Payment reminder` | 30-minute cooldown payment ping |

### 3.1 FCM Android Config
Notifications are sent with:
* `priority: 'high'` (wakes device from Doze mode).
* `channelId: 'messages'` (matches the notification channel created in Flutter `FCMService`).
* `data: { friendUid: senderUid }` (allows the Flutter app to immediately navigate to the specific chat on tap).
