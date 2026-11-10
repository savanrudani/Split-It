# Feature Specification: Personal Payments & Settlements

## 1. Feature Purpose
Personal Payments and Settlements provide the mechanisms for two friends to settle their accumulated running balance—either via digital UPI transfers or physical cash.

---

## 2. Settlement Triggers

1. **Full Digital Settle**: Tapping the **`Pay ₹X`** button in the chat bottom bar or on an incoming `moneyRequest` card.
2. **Partial Digital Settle**: Tapping the **`Partial Pay`** button, allowing the user to pay a specific portion of the debt (e.g. paying ₹100 towards a ₹250 balance).
3. **Cash Settle**: Tapping the top-right **`💵 Cash`** button on the chat bar to record a physical cash payment.

---

## 3. Digital UPI Settlement Flow

```mermaid
sequenceDiagram
    autonumber
    actor Payer as Payer (User A)
    participant Chat as Chat Screen
    participant Sheet as Payment App Sheet
    actor Receiver as Receiver (User B)
    participant UPI as External UPI App (GPay/PhonePe)
    participant FS as Cloud Firestore

    Payer->>Chat: Taps "Pay ₹X"
    Chat->>Sheet: Opens installed UPI apps list
    Payer->>Sheet: Selects target app (e.g. Google Pay)
    Sheet->>UPI: Generates NPCI QR image & force-shares intent
    UPI->>Payer: Opens payment confirmation screen with VPA & amount pre-filled
    Payer->>UPI: Authenticates & transfers funds
    Payer->>Chat: Returns to SpiltPay & taps "Yes, I Paid"
    Chat->>FS: Writes type='pendingPayment' card
    Receiver->>Chat: Receives push & views pendingPayment card
    Receiver->>Chat: Taps "✓ Confirm Received"
    Chat->>FS: 1. Updates ledger by -amount
    Chat->>FS: 2. Flips message status to confirmed type='payment'
```

### 3.1 Payment App Sheet Features
* **Scannable QR Code**: Large scannable QR (`SplitQrView`) with brand red corner eyes and central SplitIt app icon.
* **Inline Save QR**: Tapping **`Save QR`** next to the amount saves an edge-to-edge compact payment card (with recipient name and rupees amount) directly to Android's Gallery (`Pictures/SplitIt`) for uploading inside PhonePe or Paytm.
* **1-Tap Copy & Open App**: Automatically copies recipient's VPA and presents a centered picker of installed UPI apps (GPay, PhonePe, Paytm, BHIM, Slice, Navi, CRED, PayZapp, etc.) with native 1:1 square launcher icons.
* **Resume Confirmation**: Switching back to the app after saving QR or opening a UPI app prompts the user with *"Did you send the payment?"*. Tapping *"Yes, Sent"* dispatches a `pendingPayment` message to the friend.

### 3.2 Payer & Receiver Card States
* **During Pending State (`pendingPayment`)**:
  * Payer sees: `💳 You paid [Friend] ₹X — Awaiting confirmation`.
  * Receiver sees: `[Friend] sent ₹X` with action buttons:
    * **`✓ Confirm Received`**: Updates ledger, marks settled.
    * **`⚠️ Did Not Receive`**: Marks `disputed: true`, prompting both users to verify payment details.
* **Confirmed State (`payment`)**:
  * Card turns green with a checkmark badge: `✓ ₹X settled`.
  * Reflects in both users' transaction history under the **Expense** tab.

---

## 4. Cash Settlement Flow
For situations where friends settle in person with physical cash:
1. User taps the **`💵 Cash`** button on the chat app bar.
2. A confirmation modal displays the current balance and allows confirming full or custom cash settlement.
3. Upon confirmation:
   * Ledger is updated immediately: `updateLedgerAfterSplit(payerUid, receiverUid, -cashAmount)`.
   * A confirmed payment message is added to chat:
     `type: 'payment'`, `method: 'cash'`, `amount: cashAmount`.
   * No pending confirmation step is required because the creditor initiates or confirms the physical exchange directly.

---

## 5. Overpayment Auto-Inversion
If User A owes User B ₹50, but transfers ₹100:
* The transaction is accepted and processed without error.
* The balance shifts from $-50$ to $+50$.
* User A's banner updates from **"TO PAY ₹50"** to **"TO TAKE ₹50"**.
* User B's banner updates from **"TO TAKE ₹50"** to **"TO PAY ₹50"**.

---

## 6. In-App Receive QR Code & Shake Gesture

Users can instantly display their Receive Payment QR code via two intuitive interactions:
1. **Interactive UI Entry Points**:
   * Tapping the UPI pill in the top Home screen header.
   * Tapping the **View QR** button on the Profile tab screen.
2. **In-App Motorola Double-Chop / Shake Gesture**:
   * Performing an intentional double-chop motion (Motorola flashlight style) or sideways double-shake while the app is in the foreground automatically pops the Receive QR sheet.
   * **Atomic Stacking Guard**: An active route state guard (`UserQrSheet.isShowing`) prevents subsequent shakes from stacking multiple sheet instances.
   * **Dropdown Mode Selector**: Allows toggling between **Default** (any amount), **Custom Amount** (dynamic on-the-fly QR regeneration), and pre-setting exact pending balances for friends who owe money.

