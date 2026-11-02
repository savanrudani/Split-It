# Known Issues, Caveats & Platform Quirks

This document records active technical caveats, edge cases, and platform quirks across the codebase.

---

## 1. Authentication & Google Sign-In

### 1.1 Keystore Fingerprint Synchronization
* **Symptom**: Tapping "Continue with Google" throws `ApiException: 10` on a new development machine.
* **Cause**: Firebase requires the SHA-1 and SHA-256 fingerprints of the specific machine's debug keystore (`~/.android/debug.keystore`).
* **Workaround**: Extract the local machine's SHA-1 via `keytool` and register it under the `com.spiltapp.splitit` Android app in the Firebase Console.

---

## 2. Android 13+ (API 33+) Runtime Permissions

### 2.1 Post-Notification Permission
* On Android 13 and higher, notifications are blocked by default until the user explicitly accepts `android.permission.POST_NOTIFICATIONS`.
* `FCMService` requests this runtime permission upon first launch. If denied by the user, foreground heads-up banners will not display until enabled in Android System Settings.

### 2.2 Contacts Permission
* Reading device contacts for friend discovery requires `android.permission.READ_CONTACTS`.
* If the user denies contacts permission, the **"People You May Know"** section displays a polite empty state with a "Search by Phone Number" fallback.

---

## 3. Financial & Ledger Edge Cases

### 3.1 Non-Creator Split Deletion
* Non-creators cannot delete group splits directly. They must use the **"Request to delete split"** option (`deleteRequest`).
* The creator must explicitly approve or decline the deletion request before any ledger adjustment occurs.

### 3.2 Offline Ledger Synchronization
* Firestore handles offline persistence seamlessly. However, if a user initiates a payment while entirely offline, the pending card will queue in Firestore's local cache and sync to the cloud upon reconnection. The UI indicates this state via Firestore snapshot metadata.
