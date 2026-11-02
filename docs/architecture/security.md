# Security, Privacy & Permission Architecture

Security and privacy in SpiltPay are built into the architectural foundation. Because SpiltPay is designed for financial coordination, strict data isolation is enforced across every layer.

---

## 1. Non-Custodial Architecture (Zero Financial Liability)

* **No In-App Wallets**: SpiltPay does not store, hold, pool, or transmit actual currency.
* **No Banking Credentials**: The application never prompts for, reads, or stores bank account numbers, IFSC codes, debit/credit card numbers, PINs, or OTPs.
* **Public VPAs Only**: The only payment identifier stored is the user's public UPI Virtual Payment Address (e.g. `username@okhdfcbank`), which is designed by NPCI to be safely shared for receiving payments.

---

## 2. Cloud Firestore Security Model

Firestore data access follows a strict **Least Privilege** model:

### 2.1 User Data Isolation
* Users can only modify their own root document (`users/{uid}`) and their subcollections (`users/{uid}/tokens`, `users/{uid}/friends`).
* A user's device FCM token is stored under `users/{uid}/tokens/fcm` and cannot be read or written by other users.

### 2.2 Chat & Ledger Authorization
* A chat document `chats/{chatId}` and its subcollection `messages/` can only be queried or mutated by the two participants whose UIDs form the `chatId`:
  ```text
  request.auth.uid == uidA || request.auth.uid == uidB
  ```
* Running ledgers (`ledger/{chatId}`) can only be updated by the two authorized participants.

### 2.3 Group Splits Protection
* Read and edit permissions for `splits/{splitId}` are restricted strictly to UIDs present in the `participants` array.
* Deletion is restricted strictly to the creator (`request.auth.uid == resource.data.createdBy`).

---

## 3. Contact Discovery & Privacy

SpiltPay allows users to discover friends from their phone contacts without compromising privacy:

1. **Zero Cloud Upload**: The user's complete contact book is **never** uploaded, backed up, or transmitted to any server.
2. **Local In-Memory Sanitization**: Contact names and phone numbers are read locally via `flutter_contacts`.
3. **Normalization**: Phone numbers are stripped of non-digit characters and normalized to 10 digits (removing country codes like `+91` or leading zeroes).
4. **Batched Lookups**: The client queries Firestore in small batches (chunks of 10-30 phone numbers) strictly to determine if any matching registered user exists.
5. **No Persistent Address Book Storage**: Discovered contacts are shown dynamically in the UI and discarded from memory when leaving the screen.

---

## 4. Secret Prevention & Repository Hygiene

* **No Service Account Keys in Repository**: Firebase Admin SDK keys are never committed to version control. Cloud Functions run on Google Cloud using native IAM service identity.
* **API Key Restrictions**: The Google API key in `google-services.json` is restricted strictly to the Android package name `com.spiltapp.splitit` and the production/debug SHA-1 certificate fingerprints.
* **No Hardcoded Tokens**: FCM tokens, auth tokens, and session identifiers are generated dynamically at runtime.
