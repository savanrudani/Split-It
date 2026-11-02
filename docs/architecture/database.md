# Database Schema & Data Models (Cloud Firestore)

SpiltPay uses Google Cloud Firestore (NoSQL document database) under project `spiltapp-b3f9c`.

---

## 1. Collections & Document Hierarchy

```text
Firestore Root
│
├── users/ {uid}
│   ├── (fields: name, email, phone, upis, photo, createdAt)
│   ├── friends/ {friendUid}
│   │   └── (fields: uid, name, email, phone, photo, addedAt)
│   └── tokens/ fcm
│       └── (fields: token, updatedAt)
│
├── chats/ {chatId}
│   └── messages/ {msgId}
│       └── (fields: type, senderUid, senderName, amount, splitName, splitDocId, ...)
│
├── splits/ {splitId}
│   └── (fields: createdBy, createdByName, splitName, total, splitType, participants, splitDetails, hiddenForExpenses, ...)
│
├── ledger/ {chatId}
│   └── (fields: balances: { [uid]: double })
│
├── friendRequests/ {requestId}
│   └── (fields: fromUid, fromName, fromPhone, toUid, toName, status, createdAt)
│
├── customExpenses/ {expenseId}
│   └── (fields: uid, name, amount, note, date, createdAt)
│
└── chatReads/ {chatId_uid}
    └── (fields: lastRead: Timestamp)
```

---

## 2. Detailed Collection Schemas

### 2.1 `users/{uid}`
Represents the authenticated user profile.
* `name` (String, required): Display name.
* `email` (String, required): User email address.
* `phone` (String, optional): 10-digit normalized phone number (e.g. `9876543210`).
* `photo` (String, optional): Avatar image URL or initial identifier.
* `upis` (Array of Maps, optional): List of registered UPI Virtual Payment Addresses (VPAs).
  * `id` (String): e.g. `user@okhdfcbank`
  * `name` (String): e.g. `Google Pay`
  * `isPrimary` (Boolean): Default VPA used for settlements.
* `createdAt` (Timestamp / FieldValue): Profile creation timestamp.

#### Subcollection: `users/{uid}/friends/{friendUid}`
Bidirectional friendship records. When user A and user B become friends, both `users/A/friends/B` and `users/B/friends/A` are written simultaneously.
* `uid` (String): Friend's Firebase UID.
* `name` (String): Friend's display name.
* `email` (String): Friend's email.
* `phone` (String): Friend's phone number.
* `photo` (String): Friend's avatar URL.
* `addedAt` (Timestamp): Friendship establishment timestamp.

#### Subcollection: `users/{uid}/tokens/fcm`
* `token` (String): Device registration token for push notifications.
* `updatedAt` (Timestamp): Last token refresh timestamp.

---

### 2.2 `chats/{chatId}/messages/{msgId}`
Stores peer-to-peer chat messages, payment events, split cards, and requests.
* **`chatId` format**: Deterministic sorted string `getChatId(uidA, uidB)`:
  `[uidA, uidB].sort().join('_')`
* **Fields**:
  * `type` (String, required): One of:
    * `text`: Standard text message.
    * `split`: Group or 1-on-1 split card.
    * `pendingPayment`: Payer declared payment sent, awaiting receiver confirmation.
    * `payment`: Confirmed payment receipt (settled).
    * `moneyRequest`: Request sent to friend to settle balance.
    * `paymentRequest`: Reminder ping sent to friend (30-min cooldown).
    * `deleteRequest`: Request from non-creator to delete a shared split.
  * `senderUid` (String, required): UID of message creator.
  * `senderName` (String, required): Name of message creator.
  * `receiverUid` (String, optional): Recipient's UID.
  * `receiverName` (String, optional): Recipient's name.
  * `text` (String, optional): Message content.
  * `amount` (Double, optional): Amount in INR (for payment, moneyRequest, etc.).
  * `upi` (String, optional): Destination UPI VPA.
  * `note` (String, optional): Accompanying note or description.
  * `status` (String, optional): `pending`, `confirmed`, `approved`, `declined`.
  * `disputed` (Boolean, default `false`): True if receiver clicked "Did not receive".
  * `disputeText` (String, optional): Dispute description.
  * `confirmedByUid` (String, optional): UID of user who confirmed receipt.
  * `confirmedByName` (String, optional): Name of user who confirmed receipt.
  * `method` (String, optional): `online` or `cash`.
  * `splitName` (String, optional): Title of split (e.g. "Dinner", "Petrol").
  * `splitDocId` (String, optional): Document ID in `splits` collection linking this card to the parent split record.
  * `items` (Array of Maps, optional): List of itemized items `[{ name: String, price: Double }]`.
  * `total` (Double, optional): Total bill amount.
  * `splitType` (String, optional): `equal`, `custom`, `extra+equal`.
  * `allParticipants` (Array of Strings, optional): Participant names.
  * `myShare` (Double, optional): Share amount for current user.
  * `friendShare` (Double, optional): Share amount for friend.
  * `creatorShare` (Double, optional): Creator's share amount.
  * `deletedFor` (Array of Strings, optional): UIDs for whom this message is hidden ("Delete for me").
  * `targetMsgId` (String, optional): ID of message targeted by a deleteRequest.
  * `targetType` (String, optional): Type of target message.
  * `targetLabel` (String, optional): Friendly name of target.
  * `createdAt` (Timestamp / DateTime): Message timestamp.

---

### 2.3 `splits/{splitId}`
Top-level group split records displayed in the **My Splits** tab and aggregated into the **Expense** tab.
* `createdBy` (String, required): UID of creator.
* `createdByName` (String, required): Name of creator.
* `splitName` (String, required): Name of split.
* `note` (String, optional): Additional note.
* `participants` (Array of Strings, required): List of all participant UIDs (including creator).
* `splitDetails` (Map<String, Double>, required): Key-value map of `{ [uid]: shareAmount }`.
* `total` (Double, required): Total bill amount.
* `splitType` (String, required): `equal`, `custom`, or `extra+equal`.
* `items` (Array of Maps, optional): Itemized breakdown `[{ name: String, price: Double }]`.
* `hiddenForExpenses` (Array of Strings, default `[]`): UIDs of participants who deleted/hid this expense from their personal tracker.
* `createdAt` (Timestamp): Creation timestamp.

---

### 2.4 `ledger/{chatId}`
Maintains the running cumulative balance between two friends.
* `balances` (Map<String, Double>):
  * Format: `{ [uidA]: balanceA, [uidB]: balanceB }`
  * Rule: `balances[uidA] == -balances[uidB]`
  * If `balances[uidA] > 0`: `uidA` is owed money (credit / "TO TAKE").
  * If `balances[uidA] < 0`: `uidA` owes money (debt / "TO PAY").
  * When `balances` is 0 or doc does not exist: Account is fully settled.

---

### 2.5 `friendRequests/{requestId}`
* `fromUid` (String): Sender UID.
* `fromName` (String): Sender display name.
* `fromPhone` (String): Sender phone.
* `fromPhoto` (String): Sender avatar URL.
* `toUid` (String): Recipient UID.
* `toName` (String): Recipient name.
* `status` (String): `pending` or `accepted`.
* `createdAt` (Timestamp): Request creation timestamp.

---

### 2.6 `customExpenses/{expenseId}`
Personal manual expenses created by a user in the **Expense** tab (independent of any friend or group split).
* `uid` (String, required): Owner UID.
* `name` (String, required): Expense title.
* `amount` (Double, required): Expense amount in INR.
* `note` (String, optional): Description.
* `date` (Timestamp / DateTime, required): User-selected expense date.
* `createdAt` (Timestamp): Record creation timestamp.

---

### 2.7 `chatReads/{chatId_uid}`
Tracks the last time a user opened a chat to compute unread badges and double-tick read receipts.
* Document ID: `${chatId}_${uid}`
* `lastRead` (Timestamp): Server timestamp of last chat view.

---

## 3. Query & Indexing Strategy
To avoid blocking production queries on complex Firestore composite indexes:
* Splits and Expenses are queried using single-field `arrayContains` or `isEqualTo` clauses (e.g. `where('participants', arrayContains: myUid)` and `where('uid', isEqualTo: myUid)`).
* Filtering by specific **Month** and **Year** is performed **in-memory** within Dart/JavaScript client streams. This eliminates composite index build latency and index limit failures.
