# Feature Specification: User Identity, Friend Discovery & Connections

## 1. Feature Purpose
SpiltPay allows users to quickly connect with friends, hostel roommates, and peers via phone numbers, contact book discovery, and mutual friend requests, while managing their user profiles and payment VPAs.

---

## 2. Authentication & Profile Flow

### 2.1 Sign-In Methods & Login Experience
* **Google Sign-In**: Native Android one-tap authentication (`GoogleAuthProvider`).
* **Minimal Theme-Aware Sign-In UI**: Displays `"Welcome"` at the top, centered **Split It** logo and `"Split your expenses"` headline in the middle, and `"Continue with Google"` anchored at the bottom, adapting to Light and Dark themes.
* **Custom Z-Axis Logo Loader**: Uses `SplitLogoLoader` (sequentially lifting the 3 logo panels along the Z-axis) while `"Connecting to Google…"` and preserves loading state seamlessly across `AuthGate` transitions.
* **Email & Password**: Secondary standard credential authentication.

### 2.2 Profile Initialization
On first login, users complete an onboarding profile:
* **Display Name**: User's real or familiar name.
* **Phone Number**: Normalized 10-digit mobile number (e.g. `9876543210`).
* **Primary UPI VPA**: Virtual Payment Address (e.g. `name@oksbi`).
* **Profile Photo**: Google avatar URL or default colored monogram.

---

## 3. Friend Discovery Channels ([`AddFriendScreen`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/add_friend/add_friend_screen.dart))

```mermaid
graph TD
    A[Add Friend Screen] --> B[Search by Phone Number: Direct 10-digit lookup]
    A --> C[Search by Display Name: Prefix matching]
    A --> D[People You May Know: Device Contacts Discovery]
    D --> E[Read local contacts via flutter_contacts]
    E --> F[Normalize phone numbers to 10-digit standard]
    F --> G[Query Firestore in chunks of 30]
    G --> H[Display registered contacts with 1-tap 'Add Friend']
```

### 3.1 Privacy Guarantee
The device address book is **never** uploaded to any external server or saved in the cloud. It is read transiently in device memory, queried in small anonymous chunks, and discarded upon leaving the screen.

---

## 4. Mutual Friend Request Lifecycle

To prevent unsolicited contact or spam:
1. **Send Request**: User A taps **"Add Friend"** on User B's profile.
   * A document is added to `friendRequests/`:
     ```json
     {
       "fromUid": "uid_A",
       "fromName": "User A",
       "toUid": "uid_B",
       "status": "pending",
       "createdAt": "serverTimestamp"
     }
     ```
2. **Review Request**: User B receives a pending invitation card in the **"Friend Requests"** section at the top of the Home Screen.
3. **Accept**:
   * Writes `users/A/friends/B`.
   * Writes `users/B/friends/A`.
   * Deletes `friendRequests/{requestId}`.
   * Both users now appear on each other's dashboards with a clean `₹0.00` ledger.
4. **Decline**:
   * Deletes `friendRequests/{requestId}` without establishing friendship.

---

## 5. Friend Deletion & Balance Safety Check
Users can delete one or more friends from the Home Screen:
1. Long-press on a friend card to enter **Multi-Selection Mode**.
2. Tap additional friends if desired.
3. Tap the **`🗑️ Delete`** icon on the selection header bar.
4. **Balance Safety Check** ([`ConfirmDialog`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/widgets/confirm_dialog.dart)):
   * The app checks the active running ledger for the selected friend.
   * If an **unsettled balance** exists ($\text{balance} \neq 0$):
     * The dialog subtitle explicitly turns red:
       `⚠️ You have unsettled balances with this friend. Removing them will clear the ledger record.`
   * Upon confirmation:
     * Deletes friendship documents from both users' `friends` subcollections.
     * Deletes the shared `ledger/{chatId}` document.
     * Deletes all messages in `chats/{chatId}/messages`.
