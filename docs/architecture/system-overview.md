# System Architecture Overview

## 1. High-Level Architecture

SpiltPay is designed as a frictionless peer-to-peer expense tracking and settlement engine. Unlike traditional finance apps that demand payment on every single micro-transaction, SpiltPay aggregates shared expenses into a cumulative two-way running ledger between friend pairs, settling balance differences via native peer-to-peer UPI transfers.

```mermaid
graph TD
    A[Android Physical Device / Flutter Native] -->|Reads & Writes| B[(Google Cloud Firestore)]
    A -->|Authenticates| C[Firebase Auth]
    A -->|Receives Push| D[Firebase Cloud Messaging]
    A -->|Dispatches Intent| E[External UPI Apps: GPay / PhonePe / Paytm / FamPay]
    B -->|onDocumentCreated Trigger| F[Firebase Cloud Functions v2]
    F -->|Dispatches Notification| D
    G[React Web Client: money-manager] -.->|Direct Sync / Reference| B
```

---

## 2. Monorepo Structure & Technology Verification

| Directory | Technology | Status | Role & Purpose |
| :--- | :--- | :--- | :--- |
| **`spilt_native/`** | Flutter 3.7+ (Dart), Android Native | **PRODUCTION / ACTIVE** | Primary mobile application deployed to physical devices. Package `com.spiltapp.splitit` (app name: **SplitIt**). Implements complete native UI, direct Firestore streams, native Google Sign-In, device contacts matching, and QR image force-sharing. |
| **`money-manager/`** | React 18, React Hooks, CSS3 | **REFERENCE / WEB CLIENT** | The complete React web application. Served as the UI and algorithmic benchmark for the native Flutter app. Runs against the same Firestore database (`spiltapp-b3f9c`). |
| **`functions/`** | Node.js 20, Firebase Admin SDK | **PRODUCTION BACKEND** | Cloud Functions v2 handling asynchronous server-side events, specifically `onNewMessage` triggers to dispatch push notifications via Firebase Cloud Messaging (FCM). |
| **`spilt_flutter/`** | Flutter (WebView), Hive | **DEPRECATED** | Earlier hybrid prototype that embedded the React app inside an Android WebView container. Retained for historical reference, but entirely replaced by `spilt_native`. |

---

## 3. Technology Verification Details

### 3.1 Active Production Stack
* **Language & SDK**: Dart 3.7.0, Flutter SDK.
* **Mobile OS Target**: Android (minSdkVersion 21, targetSdkVersion 34, compiled for `android-arm64`).
* **Package Identity**: `com.spiltapp.splitit` (App Title: **SplitIt**).
* **Database**: Google Cloud Firestore (`spiltapp-b3f9c`), multi-region NoSQL database.
* **Authentication**: Firebase Authentication with native Google Sign-In (`google_sign_in: ^6.2.2`) and Email/Password.
* **Push Notifications**: Firebase Cloud Messaging (`firebase_messaging: ^15.2.4`) paired with `flutter_local_notifications: ^18.0.1`.
* **Hardware & OS Bridges**:
  * `flutter_contacts`: Reads device contacts for friend discovery (sanitizes numbers to 10-digit standard).
  * `permission_handler`: Manages runtime Android permissions (Contacts, Notifications, Camera).
  * `qr_flutter`: Dynamically renders NPCI-compliant UPI QR codes in memory.
  * `url_launcher` & Native Intents: Dispatches `Intent.ACTION_SEND` with image streams directly targeting external payment apps.

### 3.2 Backend Infrastructure
* **Runtime**: Node.js 20 on Cloud Functions v2.
* **Triggers**: Firestore Document Created triggers (`chats/{chatId}/messages/{msgId}`).
* **Notification Engine**: Firebase Admin Messaging SDK using HTTP v1 protocol.

---

## 4. Subsystem Interactions

```mermaid
sequenceDiagram
    autonumber
    actor Alice as Alice (User)
    actor Bob as Bob (Friend)
    participant Native as Flutter Native (spilt_native)
    participant FS as Cloud Firestore
    participant CF as Cloud Function (onNewMessage)
    participant FCM as Firebase Messaging
    participant UPI as External UPI App (GPay/PhonePe)

    Alice->>Native: Creates Split (₹100, Bob owes ₹50)
    Native->>FS: 1. saveSplit doc in 'splits'
    Native->>FS: 2. updateLedgerAfterSplit(+₹50) in 'ledger/alice_bob'
    Native->>FS: 3. addMessage(type='split') in 'chats/alice_bob/messages'
    FS-->>CF: Trigger onNewMessage
    CF->>CF: 3s debounce check (verifies msg not deleted)
    CF->>FCM: Send push to Bob's FCM token
    FCM-->>Bob: "Alice created a split: ₹50"
    Bob->>Native: Opens Chat & Taps "Pay ₹50"
    Native->>Native: Generates NPCI UPI QR for Alice's VPA
    Native->>UPI: Force-share QR Image Intent to selected app
    Bob->>UPI: Completes ₹50 transfer
    Bob->>Native: Taps "I Paid" (sends pendingPayment)
    Alice->>Native: Verifies receipt & Taps "Confirm"
    Native->>FS: updateLedgerAfterSplit(-₹50) & addMessage(type='payment')
```

---

## 5. Architectural Invariants (Must Never Be Violated)
1. **Zero Intermediate Custody**: The app never holds user funds in a wallet or escrow account. All money movement is peer-to-peer via UPI.
2. **Deterministic Ledger Symmetry**: For any friend pair `(A, B)`, `balance_A = -balance_B`. Ledger updates are atomic deltas.
3. **Cascading Split Operations**: Modifying or deleting a split must synchronously adjust all participants' chat messages, split docs, and ledger balances.
4. **Expense Independence**: A user deleting a split expense from their personal tracker must only hide it locally (`hiddenForExpenses`) and never mutate the group split or ledger.
