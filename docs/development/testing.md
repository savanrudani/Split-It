# Testing & Quality Assurance Runbook

Quality assurance in SpiltPay is mandatory before any Git commit. Every change must be validated through static analysis, regression verification, and physical device validation.

---

## 1. Static Analysis (Zero-Tolerance Policy)

Before committing any code changes to `spilt_native`, static analysis must pass with **zero errors and zero critical warnings**:

```powershell
cd d:\ALL\SpiltPay_v3\spilt_native
& "D:\ALL\app\flutter\bin\flutter.bat" analyze
```

* **Expected Output**: `No issues found!`
* If any errors or warnings occur (unused imports, type mismatches, missing overrides), fix them before proceeding.

---

## 2. Regression Testing Checklist (Mandatory for Financial Features)

Whenever modifying ledger, split, or payment logic, execute this checklist:

### 2.1 Running Ledger Balance Symmetry
1. Create a split for ₹100 where Friend owes ₹50.
2. In Creator's chat: Verify banner displays **`TO TAKE ₹50.00`**.
3. In Friend's chat: Verify banner displays **`TO PAY ₹50.00`**.
4. Confirm $\text{balance}_{\text{creator}} + \text{balance}_{\text{friend}} == 0$.

### 2.2 Split Cascade Deletion Integrity
1. Create a split for ₹50 with Friend.
2. Navigate to **My Splits** tab. Long-press the split card and tap **`🗑️ Delete`**.
3. Confirm deletion in `ConfirmDialog`.
4. Open the friend's chat:
   * Verify the split card is **completely gone** from the chat message history.
   * Verify the ledger banner has returned to **`SETTLED`** (₹0.00).
   * Confirm the split is not visible in the friend's **Expense** tab.
5. In Firestore: Confirm the document was removed from `splits/`.

### 2.3 Split Deletion from Chat Screen
1. Create a split for ₹50 with Friend.
2. Open the Chat screen as Creator.
3. Long-press the split card and tap **`🗑️ Delete Split`**.
4. Navigate to **My Splits** tab:
   * Verify the split has been removed from **My Splits** tab.
   * Verify ledger was reversed **exactly once** (not twice).

### 2.4 Personal Expense Isolation Guarantee
1. Open the **Expense** tab on an account that participated in a shared split.
2. Long-press the split expense card and tap **`🗑️ Delete Expense`**.
3. Verify the expense is removed from your personal monthly total.
4. Open the group chat:
   * Verify the split card is **still present in the chat**.
   * Verify the friend's running ledger has **NOT** changed.
   * Verify the friend still sees the expense in their own Expense tab.

### 2.5 30-Minute Reminder Cooldown
1. In a chat where Friend owes you money, tap **`🔔 Remind`**.
2. Verify the reminder message is delivered to chat.
3. Immediately tap **`🔔 Remind`** again:
   * Verify the button is faded.
   * Verify a floating message appears: `Please wait ~30m before reminding again`.
   * Verify no duplicate message or push notification is sent.

### 2.6 Dark Mode High-Contrast Verification
1. Toggle Dark Mode via Settings.
2. Verify:
   * Text inside input fields and modals is crisp white/light gray (`#F0F0FF`).
   * No black text on dark background in `SplitModal`, `SettingsModal`, or `ConfirmDialog`.
   * Action buttons have distinct border contrast.
