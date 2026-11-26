# Feature Specification: Group Expense Splitting Engine

## 1. Feature Purpose
The Splitting Engine allows users to split expenses with one or more friends using flexible mathematical modes tailored for real-world college and roommate dynamics. It encompasses:
1. **Creation Wizard** ([`SplitModal`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/split/split_modal.dart)).
2. **Monthly Splits Archive & Manager** ([`SplitsTabScreen`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/splits_tab/splits_tab_screen.dart)).

---

## 2. Three Flexible Split Modes

| Mode | Mathematical Logic | Practical Example |
| :--- | :--- | :--- |
| **Equal** | $\text{share}_i = \frac{\text{Total}}{N}$ | ₹300 lunch bill across 3 friends = ₹100 each. |
| **Custom** | User enters explicit amounts for specific friends. Any unspecified balance is automatically divided evenly among unfilled friends: $$\text{share}_{\text{unfilled}} = \frac{\text{Total} - \sum \text{Explicit}}{N_{\text{unfilled}}}$$ | Food bill ₹500: Person A pays ₹200. The remaining ₹300 auto-splits ₹150 each for B and C. |
| **Extra + Equal** | User enters surcharge extras for specific friends who ordered personal items. The base remaining amount is split equally among all: $$\text{share}_i = \text{Extra}_i + \frac{\text{Total} - \sum \text{Extra}}{N}$$ | Shared dinner ₹600: Person A ordered a ₹100 dessert. Remaining ₹500 divides ₹166.67 among all three; Person A owes ₹266.67, others owe ₹166.67. |

---

## 3. Bill Input Options & Built-in Calculator

### 3.1 Total Only vs. By Items
* **Total Only**: Direct numeric entry of the final bill amount.
* **By Items**: Dynamic itemized list. Users add items with descriptive names and prices. The total dynamically updates as items are added or removed.

### 3.2 Collapsible Embedded Calculator
Inside `SplitModal`, users can toggle a built-in mathematical calculator ([`GeneralCalculator`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/split/widgets/general_calculator.dart)). Users can perform arithmetic (e.g. calculating delivery fees, dividing tips, or applying percentage discounts) and tap **"Use Amount"** to inject the result directly into the bill total.

---

## 4. Split Creation Flow (Step-by-Step)

```mermaid
graph LR
    A[Step 1: Select Friends] -->|Search & Multi-Select| B[Step 2: Split Details Form]
    B -->|Name, Items/Total, Mode, Notes| C[Step 3: Preview & Confirm]
    C -->|Calculates Shares & Shows Avatars| D[Save to Firestore]
```

### 4.1 Persistence & Atomicity

### 4.2 Split Categories & Color Identifiers
* **Categories**: Step 2 includes an optional Category selector with 9 predefined categories (Food & Dining, Fuel & Travel, Rent & Living, Entertainment, Shopping, Study & Work, Bills & Utilities, Health & Medical, General / Others). Tapping the selector opens a dead-centered modal dialog with 44px row height, pure black `#000000` styling in dark mode, and haptic feedback.
* **Color Identifiers**: Allows users to color-code related splits (e.g. tagging all splits during a Goa trip with Amber Gold) so they can effortlessly identify them in the feed and compute trip totals in 1 tap in **My Splits**.
* **Palette**: 6 curated vibrant dot colors: Coral Red (`#FF5252`), Amber Gold (`#FFB800`), Emerald Green (`#10B981`), Ocean Cyan (`#06B6D4`), Royal Blue (`#3B82F6`), and Violet Purple (`#A855F7`).
* **Visual Presentation**: Displayed as a clean circular dot at the bottom-right corner of split cards in `SplitsTabScreen`.
* **Interactive Guide**: Tapping the `ⓘ` info icon opens an animated bottom sheet demonstrating how selecting tagged splits immediately brings up the floating `TOTAL` pill to aggregate expenses.

### 4.3 WhatsApp-Style Friends Tray & Bin-Packing Chips
* **Selected Friends Tray**: In Step 1, selected friends appear in a horizontal scrollable bar with circular avatar DPs and two-line names (first name top, last name bottom, truncated). Smooth left-shift and collapse animations occur on selection/deselection with hit-testing focused around the upper-half cross button.
* **Participant Chips Layout**: In Step 2, selected participant chips are rendered in a compact layout computed via a theoretical branch-and-bound bin-packing algorithm that pairs longer names with shorter names into balanced rows without ragged voids.
* **Calculator Haptic Feedback & Visibility**: The embedded calculator features tactile haptic feedback on all buttons and smoothly auto-scrolls the form into view upon expansion.
When the user confirms the split:
1. **Save Split Document**: Writes to `splits/{splitId}`, recording total, items, participants, notes, and the mapped `splitDetails`.
2. **Ledger & Chat Distribution**: For every friend participant:
   * **Ledger**: Calls `FirestoreService.instance.updateLedgerAfterSplit(creatorUid, friendUid, friendShare)`.
   * **Chat Message**: Dispatches a `type: 'split'` message to `chats/${chatId}/messages` containing `splitDocId: splitId`, participant names, items, total, and individual shares.

---

## 5. My Splits Tab: Management, Edit & Delete

The **My Splits** tab displays a monthly archive of all group splits created by or including the user.

### 5.1 In-Card Action Menu (Long-Press)
Long-pressing a split card expands an action menu at the bottom of the card:
* **For Creator**: Displays two buttons side by side:
  * **`✏️ Edit`** (purple background).
  * **`🗑️ Delete`** (red background).
* **For Non-Creator**: Displays an informational hint: `Only the creator can edit or delete`.

### 5.2 Editing a Split (`updateSplitCascade`)
Tapping **Edit** opens `SplitModal` in edit mode (`isEdit: true`), pre-populated with original split data:
* Users can modify bill total, items, notes, and individual split amounts.
* Upon tapping **"Save Changes"**:
  1. Computes the share difference for each participant: $\Delta_P = \text{newShare}_P - \text{oldShare}_P$.
  2. Updates running ledgers by $\Delta_P$.
  3. Updates the existing split cards in each participant's chat in-place.
  4. Updates the document in `splits/{splitId}`.
  5. The participants' Expense tabs automatically reflect the revised amount via live snapshot listeners.

### 5.3 Deleting a Split (`deleteSplitCascade`)
Tapping **Delete** opens a centered `ConfirmDialog`:
1. Reverses running ledgers for all participants: `updateLedgerAfterSplit(creatorUid, friendUid, -friendShare)`.
2. Deletes matching split messages from all participants' chats.
3. Deletes the split document from `splits/{splitId}`.
4. Guaranteed to never leave orphaned split cards or cause double ledger reversals.
