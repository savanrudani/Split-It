---
trigger: always_on
description: Mandatory architectural constraints and system rules for SpiltPay
---

# Architecture Rules & System Constraints

These rules protect the structural integrity and architectural stability of SpiltPay.

---

## 1. Core Technology Boundaries
* **Mobile Client**: Pure native Flutter in `spilt_native/` (Dart 3.7.0, package `com.spiltapp.splitit`).
* **Database**: Google Cloud Firestore (`spiltapp-b3f9c`).
* **Backend**: Node.js 20 on Cloud Functions v2 in `functions/`.
* **Prohibition**: Never introduce an alternative database (MongoDB, SQLite, Realm), state management framework (Bloc, Redux, MobX), or backend runtime without explicit architecture review and user approval.

---

## 2. Clean Architecture Layer Separation
Code inside `spilt_native/lib/` must adhere to strict layer separation:
1. **`core/`**: Shared theme, utilities, and generic reusable UI widgets. Must NEVER depend on `presentation/` screens.
2. **`data/`**: Data models and Firestore/Auth/FCM service DAOs. Must NEVER contain presentation logic or UI widgets.
3. **`presentation/`**: Screens, local widgets, and navigation shells. Interacts with the backend strictly through `data/services/`.

---

## 3. Financial Data Integrity Invariants
* **Symmetrical Two-Way Ledgers**: The ledger document in `ledger/{chatId}` must always satisfy:
  $$\text{balances}[A] + \text{balances}[B] == 0$$
* **Cascade Delete Rule**: A group split deletion must synchronously cascade to clean all chats, reverse ledgers once, and delete the split document.
* **Isolated Expense Hiding**: A user deleting an expense in the **Expense** tab must only update `hiddenForExpenses` in the split doc. It must NEVER delete the split or reverse ledgers.
* **No Composite Index Traps**: New month/year queries must be filtered in-memory rather than requiring multi-field composite indexes.
