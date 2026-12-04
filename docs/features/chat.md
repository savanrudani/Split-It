# Feature Specification: In-App Chat & Financial Settlement Cards

## 1. Feature Purpose
The In-App Chat (`spilt_native/lib/presentation/screens/chat/chat_screen.dart`) serves as the central operational hub for friend pairs. It combines standard messaging with interactive financial transaction cards, dispute management, payment initiation, and real-time ledger status.

---

## 2. Complete User Flows

### 2.1 Viewing Chat & Ledger Status
1. User taps a friend card on the Home Screen.
2. The Chat screen loads:
   * **Top App Bar**: Displays friend's avatar, name, phone, and a **"💵 Cash"** settlement button.
   * **Running Balance Bar**: Displays a sticky top banner indicating current financial standing:
     * Green banner: `TO TAKE ₹X` (friend owes you).
     * Amber banner: `TO PAY ₹X` (you owe friend).
     * Muted banner: `SETTLED` (balance is zero).
   * **Message List**: Real-time chronological message history.
   * **Bottom Action Bar**: Dynamic action buttons matching current balance state.

### 2.2 Dynamic Bottom Action Bar
Depending on whether the user owes money or is owed money:
* **When you owe friend (`balance < 0`)**:
  * Left button: **`Pay ₹X`** (green) — Initiates full settlement.
  * Middle button: **`Request`** — Request friend to log an expense or update balance.
  * Right button: **`Partial Pay`** — Enter a custom partial payment amount.
* **When friend owes you (`balance > 0`)**:
  * Left button: **`🔔 Remind`** — Sends a payment reminder (guarded by 30-min cooldown).
  * Middle button: **`Request`** — Request an additional specific amount.
  * Right button: **`Partial Pay`** — Initiate a payment if compensating a counter-expense.

---

## 3. Financial Message Cards & Business Logic

### 3.1 Split Card (`split`)
* **Content**: Bill total, split name, itemized breakdown (if any), participant avatars, and **Your Share**.
* **Visual States**:
  * Unsettled: Purple accent border (`#667EEA`), displaying highlighted user share.
  * Settled: Green accent border (`#27AE60`) with `✓ Settled` badge.
* **Actions**:
  * **Creator**: Long-press opens action menu to delete the split. (Deletes cascade across all chats and the `splits` collection).
  * **Non-Creator**: Long-press allows sending a `deleteRequest` to the creator.

### 3.2 Pending Payment Card (`pendingPayment`)
* **Trigger**: Created when the payer taps "Pay" and completes the external UPI step, or clicks "I Paid".
* **Payer View**: Displays "You paid [Friend] ₹X — Awaiting confirmation".
* **Receiver View**: Displays "[Friend] sent ₹X" with two interactive buttons:
  * **`✓ Confirm Received`**: Confirms receipt, flips card to settled `payment`, and subtracts amount from ledger.
  * **`⚠️ Did Not Receive`**: Marks card as `disputed: true` with a red warning banner alerting both parties to check their banking app.

### 3.3 Money Request Card (`moneyRequest`)
* **Compulsory Reason**: Creating a money request requires a `Reason` (displayed on top of the card, with the amount below it; legacy requests without a reason still render cleanly).
* **Sender View**: Displays "YOU REQUESTED" with Reason and ₹X. **Invariant: The sender's card NEVER shows a Pay button!**
* **Receiver View**: Displays "REQUESTING" with Reason and ₹X.

### 3.4 Deletion Audit Cards (`splitDeleted` / `requestDeleted`)
* Deleting a split (`deleteSplitCascade`) or deleting/cancelling a money request posts a themed audit card (`SplitDeletedCard`) into chat showing who deleted which split/request and the reversed/removed amount (falling back to `"Money Request"` for legacy requests without a reason).
* Deletion audit cards can only be hidden locally (`Delete for me`) and cannot be deleted for everyone.

### 3.5 30-Minute Reminder Cooldown (`paymentRequest`)
* To prevent notification spamming between peers, the **Remind** button enforces a strict **30-minute cooldown per friend**.
* Cooldown timestamp is stored in `shared_preferences` under `remindCooldown_${friendUid}`.
* While active:
  * The Remind button is visually faded/grayed out.
  * Tapping the button displays a floating toast indicating the exact remaining cooldown time (e.g., `Please wait 18m before reminding again`).
  * No duplicate notification or message is dispatched.

---

## 4. Read Receipts & Date Grouping

### 4.1 Real-Time Read Receipts (Double Ticks)
* SpiltPay tracks chat reads via `chatReads/${chatId}_${friendUid}.lastRead`.
* For outgoing messages:
  * Single gray tick (`✓`): Message delivered to Firestore, but not yet read by friend.
  * Double green/blue ticks (`✓✓`): Friend opened the chat after the message was sent (`lastRead >= createdAt`).

### 4.2 Date Sticky Separators
* Messages are grouped chronologically. When the calendar day changes between consecutive messages, a centered date bubble is inserted:
  * `Today`
  * `Yesterday`
  * Formatted date (e.g. `9 September 2026`)

---

## 5. Deletion Rules in Chat
1. **Delete for Me (`deletedFor`)**: Soft-deletes the message for the current user only. Message remains visible to the friend.
2. **Delete Split (Creator)**: Cascades via `FirestoreService.instance.deleteSplitCascade`:
   * Reverses the ledger delta.
   * Deletes the split message from this chat and all other participants' chats.
   * Deletes the parent document from `splits`.
