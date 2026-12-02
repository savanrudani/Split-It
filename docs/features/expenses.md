# Feature Specification: Personal Expense Tracker & Statistics

## 1. Feature Purpose
The Expense Tracker (`spilt_native/lib/presentation/screens/expense_tab/expense_tab_screen.dart`) provides users with a comprehensive personal breakdown of their monthly and annual expenditures. It combines personal out-of-pocket expenses with the user's individual shares from shared group splits, alongside category-based financial statistics and drill-downs.

---

## 2. Core Capabilities

### 2.1 Two-Way Sub-Navigation
A top segmented controller toggles between two primary views:
1. **`Expenses`**: Consolidated stream of all expenses incurred by the user during the selected month, displaying amounts, dates, categories, and direct action triggers.
2. **`Statistics`**: Visual category breakdown showing total expenditures, expense counts, spending percentages, uncategorized reminders, and interactive category drill-downs.

### 2.2 Month & Year Navigation
* Controlled by the reusable [`MonthYearNav`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/widgets/month_year_nav.dart) widget.
* Defaults to current month and year.
* Users can step forward or backward by month or year.
* Fixed summary cards display:
  * **Month Total**: Sum of all personal expense shares for the selected month.
  * **Year Total**: Cumulative expenditures across the entire selected calendar year.

---

## 3. Expense Categories & Theming

### 3.1 Predefined Categories & Custom High-Resolution Assets
SplitIt provides 10 predefined expense categories, each backed by theme-aware high-resolution icons located under `assets/icons/categories/`:

| Category Name | Asset Key | Theme Variants |
|---|---|---|
| General / Others | `general_others` | Light & Dark PNG |
| Bills & Utilities | `bills_utilities` | Light & Dark PNG |
| Rent & Living | `rent_living` | Light & Dark PNG |
| Food & Dining | `food_dining` | Light & Dark PNG |
| Fuel & Travel | `fuel_travel` | Light & Dark PNG |
| Health & Medical | `health_medical` | Light & Dark PNG |
| Entertainment | `entertainment` | Light & Dark PNG |
| Shopping | `shopping` | Light & Dark PNG |
| Study & Work | `study_work` | Light & Dark PNG |
| Uncategorized | `uncategorized` | Light & Dark PNG |

Asset paths are resolved dynamically via `ExpenseCategory.getAsset(bool isDark)`.

### 3.2 Custom Categories & Deterministic Color Palettes
* Users can create custom categories via the category selection bottom sheet.
* Custom category names are stored in `users/{uid}.customCategories` (array of strings).
* Colors are generated deterministically via `ExpenseCategory.customCategoryColor(name)` using a 10-color harmonious palette based on string hash code.
* Custom categories can be deleted from the picker sheet via `FirestoreService.instance.deleteCustomCategory(uid, categoryName)` with a confirmation dialog. Deletion removes the category from the user's selection list without corrupting historical expense records.

### 3.3 Category Picker Bottom Sheet
* Replaced native `DropdownButton` with a unified modal bottom sheet (`_openCategorySelectionSheet`).
* Single-column vertical list with compact spacing.
* Opens high on the screen (`0.85 * screenHeight`) to accommodate 20+ custom categories with smooth 60fps scrolling.
* Integrates custom category addition with a sleek pill button using native `AppSvgIcon('add')`.

---

## 4. Expense Composition & Data Sources

An expense item in `Expenses` is dynamically compiled from two distinct Firestore collections:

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

### 4.1 Personal Focus (No Group Participants Display)
* **Architectural Rule**: The Expense Tracker is a **personal finance view**, not a group administration tool.
* Expense cards display:
  * Title & creation date.
  * Personal share amount (`₹myShare`, highlighted).
  * Read-only category badge underneath the amount (unclickable to prevent accidental popups when expanding cards).
  * Total bill amount (if from a split).
  * Split type (`equal`, `custom`, `extra+equal`).
  * Personal notes.
  * Permanent "Set Category" button for uncategorized expenses (never removed after 3 days).
* **Invariant**: Expense cards intentionally **omit the group participant list** (`👥 Participants`). Group participant details belong strictly in the **My Splits** tab and the **Chat Screen**.

---

## 5. Adding & Editing Personal Expenses (`customExpenses`)
* A fixed button **`+ EXPENSE`** sits above the bottom navigation bar.
* Tapping opens a centered dialog via `showDialog(useRootNavigator: true)`:
  * Ensures the dialog renders entirely above the floating navigation bar and translucent gradient mask.
  * **Expense Name** (Required).
  * **Amount in ₹** (Required, positive decimal).
  * **Category Selector** (Modal bottom sheet).
  * **Note** (Optional).
  * **Date Picker** (Defaults to today, allows selecting past dates).
* Saves to `customExpenses/{expenseId}` with fields `uid`, `name`, `amount`, `category`, `note`, `date`, `createdAt`.

---

## 6. Deletion & Isolation Rules
Long-pressing an expense card reveals an in-card **`🗑️ Delete Expense`** button or bottom action bar.

### 6.1 Custom Expense Deletion
* If `e.isCustom == true`: The document in `customExpenses/{e.id}` is permanently deleted.

### 6.2 Split Expense Deletion (Hiding)
* If `e.isCustom == false` (the expense originated from a shared split):
  * **Action**: `FirestoreService.instance.hideSplitExpense(e.id, user.uid)` is executed.
  * **Firestore Mutation**: Appends `user.uid` to the `hiddenForExpenses` array in `splits/{e.id}`.
  * **Strict Isolation Guarantee**:
    * The parent split document in `splits` is **NOT** deleted.
    * Other participants' expense trackers continue showing their shares.
    * The shared chat cards in `chats/{cid}/messages` remain intact.
    * Running ledger balances between friends are **NOT** reversed or altered.

---

## 7. Statistics View & Category Drill-Down
Displays categorized spending breakdown for the active month:
* **Uncategorized Reminder Card**: Single-row compact banner (`[Icon] X expenses uncategorized ₹total ›`) directing user to review pending items.
* **Category Progress Cards**: Full-width cards with high-contrast icon banners, spend totals, percentage bars, and expense counts. Categories are normalized via `ExpenseCategory.find(...).id` so split categories (stored as IDs) and personal expenses (stored as names) merge into a single row.
* **Category Drill-Down**: Tapping any category displays an in-place list of all contributing expenses for that category, with full card details and category reassignment.
* **Predictable Hardware Navigation**: Pressing the Android hardware back button inside the category drill-down pops back to the monthly Statistics view without navigating away to the Home screen.
