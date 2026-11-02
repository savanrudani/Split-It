# Data Flow, Ledger Calculations & State Synchronization

This document explains the mathematical and operational mechanics governing SpiltPay's running ledger, split operations, and state synchronization.

---

## 1. The Bidirectional Running Ledger Model

Every pair of connected friends shares a single, bidirectional ledger document in Firestore:
`ledger/{chatId}` where `chatId = getChatId(uidA, uidB)`.

### 1.1 Balance Symmetry Invariant
The document contains a single map field `balances`:
```json
{
  "balances": {
    "uidA": 150.00,
    "uidB": -150.00
  }
}
```
**Invariant**: For all friend pairs, the sum of their balances must always equal zero:
$$\text{balances}[A] + \text{balances}[B] = 0$$

* If $\text{balances}[A] > 0$: User A is owed money. The UI displays a green **"TO TAKE ₹X"** banner.
* If $\text{balances}[A] < 0$: User A owes money. The UI displays an amber **"TO PAY ₹X"** banner.
* If $\text{balances}[A] = 0$: The account is fully settled. The banner displays **"SETTLED"**.

---

## 2. Ledger Update Mechanics

All balance changes are executed via `FirestoreService.instance.updateLedgerAfterSplit(myUid, friendUid, delta)`:

```dart
Future<void> updateLedgerAfterSplit(String myUid, String friendUid, double delta) async {
  final cid = getChatId(myUid, friendUid);
  final ref = _db.collection('ledger').doc(cid);

  await _db.runTransaction((txn) async {
    final snap = await txn.get(ref);
    final data = snap.data();
    final balances = Map<String, dynamic>.from(data?['balances'] ?? {});

    final myCurrent = (balances[myUid] as num?)?.toDouble() ?? 0.0;
    final friendCurrent = (balances[friendUid] as num?)?.toDouble() ?? 0.0;

    // Symmetrical update
    balances[myUid] = myCurrent + delta;
    balances[friendUid] = friendCurrent - delta;

    txn.set(ref, {'balances': balances}, SetOptions(merge: true));
  });
}
```

### 2.1 Overpayment Auto-Inversion
If User B owes User A ₹100 ($\text{balances}[A] = +100$, $\text{balances}[B] = -100$) and User B transfers ₹150:
1. $\text{delta} = -150$ is applied to User A's ledger.
2. New balance for A: $100 - 150 = -50$.
3. New balance for B: $-100 - (-150) = +50$.
4. Without any error or boundary rejection, User A now owes User B ₹50. The UI instantly flips to show User A: **"TO PAY ₹50"**, and User B: **"TO TAKE ₹50"**.

---

## 3. Split Deletion Cascade Flow

When a creator deletes a split from **My Splits** tab or from **Chat Screen**:
To ensure that money is never reversed twice and no orphaned cards remain:

```mermaid
graph TD
    A[Creator taps 'Delete Split'] --> B[ConfirmDialog confirmation]
    B --> C[Execute FirestoreService.instance.deleteSplitCascade]
    C --> D[Loop through each friend participant]
    D --> E[1. Reverse ledger: updateLedgerAfterSplit creator, friend, -friendShare]
    D --> F[2. Query and delete matching split message from chats/cid/messages]
    C --> G[3. Delete document from splits/splitId]
    G --> H[Expense Tab automatically reflects deletion via real-time stream]
```

### 3.1 Chat Screen Deletion Guard
If the creator deletes a split card from inside the Chat screen:
1. It looks up the parent split in `splits` (using `msg.splitDocId` or query by `splitName` and `createdBy`).
2. If found, it executes `deleteSplitCascade`, cleaning up all chats, reversing the ledger once, and deleting the split doc.
3. If not found (e.g. split doc was already deleted), it does NOT reverse the ledger again, completely preventing the "double reversal" bug.

---

## 4. Split Edit Delta Flow

When a creator edits a split in **My Splits** tab:
Instead of deleting and recreating the split (which would cause jarring balance jumps and break chat history):
1. **Delta Calculation**: For each participant $P$:
   $$\Delta_P = \text{newShare}_P - \text{oldShare}_P$$
2. **Ledger Adjustment**: If $\Delta_P \neq 0$, `updateLedgerAfterSplit(creatorUid, P.uid, \Delta_P)` is executed.
3. **Chat Message Update**: The split card in `chats/{chatId}/messages` is updated in-place with new items, total, and shares.
4. **Split Document Update**: The document in `splits/{splitId}` is updated in-place.
5. **Automatic Expense Tracker Sync**: Because `ExpenseTabScreen` reads live from the `splits` collection, participants automatically see the revised total and share in their monthly expense tracker.

---

## 5. Personal Expense Hiding (Strict Isolation)

Deleting an expense from the **Expense Tab**:
* If `isCustom`: Permanently deletes `customExpenses/{expenseId}`.
* If split expense: Executes `FirestoreService.instance.hideSplitExpense(splitId, myUid)`, appending `myUid` to `splits/{splitId}.hiddenForExpenses`.
* **Guaranteed Safety**: The group split document is NOT deleted, participants' records are unaffected, and running ledgers are NOT modified.
