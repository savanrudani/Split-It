# Feature Specification: Personal Expense Tracker & Transaction Logs

## 1. Feature Purpose
The Expense Tracker (`spilt_native/lib/presentation/screens/expense_tab/expense_tab_screen.dart`) gives users a comprehensive, personal breakdown of their monthly and annual expenditures. It combines personal out-of-pocket expenses with the user's individual shares from shared group splits.

---

## 2. Core Capabilities

### 2.1 Two-Way Sub-Navigation
A top segmented controller toggles between two views:
1. **`My Expense`**: Consolidated stream of all expenses incurred by the user during the selected month.
2. **`Transactions`**: Chronological ledger of all actual cash and UPI payments sent or received.

### 2.2 Month & Year Navigation
* Controlled by the reusable [`MonthYearNav`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/widgets/month_year_nav.dart) widget.
* Defaults to current month and year.
* Users can step forward or backward by month or year.
* Fixed summary cards display:
  * **Month Total**: Sum of all personal expense shares for the selected month.
  * **Year Total**: Cumulative expenditures across the entire selected calendar year.

---

## 3. Expense Composition & Data Sources

An expense item in `My Expense` is dynamically compiled from two distinct Firestore collections:

```mermaid
graph TD
    A[Firestore splits collection] -->|where participants contains myUid| B{hiddenForExpenses contains myUid?}
    B -->|No| C[Add ExpenseModel.fromSplit: user's individual share only]
    B -->|Yes| D[Discard / Hidden]
    E[Firestore customExpenses collection] -->|where uid == myUid| F[Add ExpenseModel.fromCustomExpense]
    C --> G[Sort chronologically & filter by selected month/year]
    F --> G
    G --> H[Render Expense Card List]
```

### 3.1 Personal Focus (No Group Participants Display)
* **Architectural Rule**: The Expense Tracker is a **personal finance view**, not a group administration tool.
* Expense cards display:
  * Title & creation date.
  * Personal share amount (`₹myShare`, highlighted).
  * Total bill amount (if from a split).
  * Split type (`equal`, `custom`, `extra+equal`).
  * Personal notes.
* **Invariant**: Expense cards intentionally **omit the group participant list** (`👥 Participants`). Group participant details belong strictly in the **My Splits** tab and the **Chat Screen**.

---

## 4. Adding Personal Expenses (`customExpenses`)
* A fixed gradient button **`+ Add Expense`** sits above the bottom navigation bar.
* Tapping opens a centered modal dialog:
  * **Expense Name** (Required).
  * **Amount in ₹** (Required, positive decimal).
  * **Note** (Optional).
  * **Date Picker** (Defaults to today, allows selecting past dates).
* Saves to `customExpenses/{expenseId}` with fields `uid`, `name`, `amount`, `note`, `date`, `createdAt`.

---

## 5. Deletion & Isolation Rules
Long-pressing an expense card reveals an in-card **`🗑️ Delete Expense`** button.

### 5.1 Custom Expense Deletion
* If `e.isCustom == true`: The document in `customExpenses/{e.id}` is permanently deleted.

### 5.2 Split Expense Deletion (Hiding)
* If `e.isCustom == false` (the expense originated from a shared split):
  * **Action**: `FirestoreService.instance.hideSplitExpense(e.id, user.uid)` is executed.
  * **Firestore Mutation**: Appends `user.uid` to the `hiddenForExpenses` array in `splits/{e.id}`.
  * **Strict Isolation Guarantee**:
    * The parent split document in `splits` is **NOT** deleted.
    * Other participants' expense trackers continue showing their shares.
    * The shared chat cards in `chats/{cid}/messages` remain intact.
    * Running ledger balances between friends are **NOT** reversed or altered.

---

## 6. Transactions Sub-Tab
Displays settled transactions involving the user:
* Queries all messages of `type: 'payment'` where `senderUid == user.uid` or `receiverUid == user.uid`.
* **Paid to [Friend]**: Red badge (`📤`), negative indicator (`-₹X`).
* **Received from [Friend]**: Green badge (`📥`), positive indicator (`+₹X`).
* Displays settled method (Cash or Online) and exact confirmation timestamp.
