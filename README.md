# 💸 SplitPay

> **Smart, friction-free group expense splitting and running balance ledger built for students and roommates.**

SplitPay solves a daily pain point for college students, hostel roommates, and teenagers: splitting multiple everyday expenses (food orders, chai, groceries, rides) with a cumulative running ledger and direct UPI settlements — without the friction of spreadsheet-like apps or constant immediate payment requests.

---

## 📌 Table of Contents

- [Why SplitPay? (The Problem We Solve)](#-why-splitpay-the-problem-we-solve)
  - [The Splitwise Problem](#1-the-splitwise-problem)
  - [The Google Pay / PhonePe Problem](#2-the-google-pay--phonepe-problem)
  - [The SplitPay Solution](#3-the-splitpay-solution)
- [How It Works](#-how-it-works)
  - [1. Authentication & Onboarding](#1-authentication--onboarding)
  - [2. Why We Ask for Your UPI ID & How Payments Work](#2-why-we-ask-for-your-upi-id--how-payments-work)
  - [3. How to Connect & Add Friends](#3-how-to-connect--add-friends)
- [Core Splitting Engine](#-core-splitting-engine)
  - [Three Flexible Split Modes](#three-flexible-split-modes)
  - [Itemized vs. Total Bill Mode](#itemized-vs-total-bill-mode)
  - [Built-in Calculator](#built-in-calculator)
- [Cumulative Ledger & Settlement](#-cumulative-ledger--settlement)
  - [Running Balance System](#running-balance-system)
  - [Dynamic UPI QR Generation & Force-Sharing](#dynamic-upi-qr-generation--force-sharing)
  - [Cash Settlement & Overpayment Support](#cash-settlement--overpayment-support)
- [System Architecture](#-system-architecture)
  - [Architecture Diagram](#architecture-diagram)
  - [Monorepo Structure](#monorepo-structure)
  - [Technology Stack](#technology-stack)
- [Project Status & Prototype Note](#-project-status--prototype-note)
- [License](#-license)

---

## 🎯 Why SplitPay? (The Problem We Solve)

Living in a college hostel or sharing an apartment means splitting bills 5 to 10 times every single day. Existing solutions fall short:

### 1. The Splitwise Problem
- **No in-app payments**: It is purely an offline accounting sheet. When someone pays you in cash or via UPI, there is no automatic verification.
- **Complex & cumbersome**: Geared towards long trips or static bills rather than rapid, repeated micro-expenses.
- **Missing practical splits**: Lacks intuitive real-world college splits like *"Extra + Equal"* (e.g., someone ordered extra fries or a dessert on a shared dinner).

### 2. The Google Pay / PhonePe Problem
- **Forces a transaction every single time**: If 4 friends have lunch today (₹120 each) and chai tomorrow (₹20 each), Google Pay expects individual payments every single time.
- **No running ledger**: You cannot let small daily balances accumulate over the week and settle once at the end of the month.
- **No flexible split math**: Lacks customized item-by-item breakdown or asymmetric splitting.

### 3. The SplitPay Solution
- **Cumulative Running Ledger**: Balances add up and subtract over time between friend pairs automatically.
- **Dynamic UPI QR Code Generation & Force-Sharing**: Settle up instantly using any installed UPI app (Google Pay, PhonePe, Paytm, FamPay, BHIM) via native QR image sharing without paying any payment gateway fees or commissions.
- **Student-First Split Logic**: Equal, Custom, and Extra+Equal split modes designed for real-world scenarios.

---

## 🚀 How It Works

### 1. Authentication & Onboarding
Users can authenticate quickly using:
- **Google Sign-In**: Native one-tap Google Auth on Android (via Flutter) or popup authentication on web browsers.
- **Email & Password**: Standard credential authentication with instant profile registration.
- **Fast Profile Setup**: On first sign-in, users provide their display name, phone number, and primary UPI ID. Profile details are cached locally for zero-latency instant startup.

### 2. Why We Ask for Your UPI ID & How Payments Work
Unlike corporate payment apps, **SplitPay does not hold your money in a custodial wallet, nor do we route transactions through costly payment gateway intermediaries like Razorpay (which charge 2–3% commissions and require registered business entities).**

Instead:
- Your **UPI ID (VPA)** is securely stored in your user profile.
- When a friend owes you money and taps **"Pay"**, SplitPay **dynamically generates a high-resolution, NPCI-standard UPI QR code image** containing your UPI ID and the exact settlement amount.
- Rather than relying on fragile URL deep links (which modern Android versions often restrict without expensive merchant accounts), SplitPay passes the generated QR code image through the Flutter native bridge and **force-shares it directly to the target payment app** (Google Pay, PhonePe, Paytm, FamPay, etc.) using Android's native image sharing intent.
- The selected payment app opens immediately with the QR code recognized, pre-filling your UPI ID and the exact amount for instant, zero-commission payment!
- You can store **multiple UPI IDs** (e.g., one for GPay, one for FamPay) and switch your active default with a single tap.

### 3. How to Connect & Add Friends
SplitPay makes discovering friends seamless while respecting user privacy:
- **Search by Phone Number**: Enter any registered 10-digit mobile number for an instant match.
- **Search by Name**: Find friends across the user directory by display name.
- **"People You May Know" (Contact Discovery)**: The Flutter native shell reads device contacts (with user permission), normalizes phone numbers, and queries Firestore to show registered contacts ready to add.
- **Mutual Friend Request Flow**: To prevent spam, adding a friend sends a **Friend Request**. Once accepted, a two-way ledger and chat channel are created.

---

## 🧮 Core Splitting Engine

### Three Flexible Split Modes

| Mode | How it Works | Example |
|---|---|---|
| **Equal Split** | Divides total amount equally among all participants. | ₹300 split across 3 people = ₹100 each. |
| **Custom Split** | Manually set individual amounts. Unfilled participants automatically share the remaining amount evenly. | Total ₹500: Person A pays ₹200; Remaining ₹300 auto-splits ₹150 each for B and C. |
| **Extra + Equal** | Assign specific extra surcharges to individuals (e.g. personal items), and the rest splits evenly. | Food bill ₹600: Person A ordered a ₹100 shake. The remaining ₹500 splits ₹166.67 among all three; Person A pays ₹266.67. |

### Itemized vs. Total Bill Mode
- **Total Only**: Quick one-touch entry when you already know the total bill amount.
- **By Items**: Add individual items and item prices. SplitPay calculates the running total dynamically.

### Built-in Calculator
A collapsible quick-access calculator is embedded directly inside the split modal so you can sum up bill items, apply discounts, or divide taxes without leaving the app.

---

## 📊 Cumulative Ledger & Settlement

### Running Balance System
Every pair of friends shares a single, bidirectional ledger stored in Firestore:
- When you create a split, your friend's share is added to their balance with you (`+₹X`).
- When another split is created tomorrow, the new amount simply **accumulates**.
- No immediate transaction is demanded; users settle whenever convenient.

```
Split #1 (Lunch): Friend owes you ₹150  → Balance: +₹150
Split #2 (Chai):  Friend owes you ₹30   → Balance: +₹180
Friend pays ₹100 via UPI                → Balance: +₹80 (Remaining)
```

### Dynamic UPI QR Generation & Force-Sharing
1. In the shared friend chat, tap **"Pay ₹X"** (or choose **"Partial Pay"**).
2. SplitPay queries installed UPI apps (Google Pay, PhonePe, Paytm, FamPay, BHIM) on the device and displays an app picker.
3. Upon selecting an app, SplitPay dynamically renders an in-memory UPI QR code image and dispatches a native `shareQRToApp` intent, force-sharing the QR image directly into the chosen payment app.
4. Once the payment is made in the external UPI app, the payer confirms in chat.
5. The receiver verifies receipt with one tap, instantly settling the ledger balance.

### Cash Settlement & Overpayment Support
- **Cash Settlements**: If settled with physical cash, the creditor taps "Cash Settle" to instantly clear the balance.
- **Overpayment Handling**: If a friend owes you ₹100 but pays you ₹150, SplitPay does not crash or reject it — the ledger automatically flips direction (`You now owe friend ₹50`).

---

## 🏗️ System Architecture

### Architecture Diagram

```
┌────────────────────────────────────────────────────────┐
│               Flutter Native Shell (Android)           │
│  - Native Google Sign-In                               │
│  - Device Contacts Reader                              │
│  - Installed UPI App Discovery & QR Intent Dispatch    │
│  - FCM Background Isolate & Interactive Notifications  │
│                                                        │
│  ┌──────────────────────────────────────────────────┐  │
│  │           WebView (JavaScript Bridge)            │  │
│  │                                                  │  │
│  │            React.js SPA (`/money-manager`)       │  │
│  │    - Real-time Balance & Friend Ledgers          │  │
│  │    - Split Engine (Equal, Custom, Extra+Equal)   │  │
│  │    - Dynamic In-Memory UPI QR Generator          │  │
│  │    - In-App Chat & Verified Settlement Flow      │  │
│  │    - Monthly Expense Tracker & Analytics         │  │
│  │    - LocalStorage Cache-First Optimistic UI      │  │
│  └─────────────────────────┬────────────────────────┘  │
└────────────────────────────┼───────────────────────────┘
                             │
                             ▼
┌────────────────────────────────────────────────────────┐
│                 Firebase Cloud Backend                 │
│  - Firebase Authentication                             │
│  - Cloud Firestore (Real-time NoSQL Listeners)         │
│  - Firebase Cloud Functions v2 (Server Triggers)       │
│  - Firebase Cloud Messaging v1 (Push Notifications)    │
└────────────────────────────────────────────────────────┘
```

### Monorepo Structure

```text
SpiltPay/
├── money-manager/           # Core React.js Web Application
│   ├── public/              # Static assets & web manifest
│   └── src/
│       ├── components/
│       │   ├── Home/        # Dashboard, balances & friend list
│       │   ├── Chat/        # In-app chat, settlement cards & UPI actions
│       │   ├── SplitModal/  # Split creation wizard & calculator
│       │   ├── SplitsTab/   # Monthly splits archive & edit/delete
│       │   ├── TransactionsTab/ # Expense tracker & verified transactions
│       │   └── AddFriend/   # Search & contact discovery
│       └── hooks/           # Real-time Firestore & FCM hooks
│
├── spilt_flutter/           # Flutter Mobile Application
│   ├── lib/
│   │   ├── main.dart        # Hybrid WebView container & platform bridges
│   │   └── splash_screen.dart # Native animated splash screen
│   └── android/             # Native Android configuration
│
├── functions/               # Firebase Cloud Functions (Node.js)
│   └── index.js             # Cloud message & notification triggers
│
└── firebase.json            # Firebase configuration
```

### Technology Stack
- **Mobile Frontend**: Flutter (Dart), Android WebView, Android Method Channels
- **Web Client**: React 18, React Hooks, CSS3, `qrcode` library
- **Backend / Database**: Google Cloud Firestore, Firebase Cloud Functions
- **Authentication**: Firebase Auth (Google OAuth, Email/Password)
- **Push Notifications**: Firebase Cloud Messaging (FCM HTTP v1)
- **Payments**: Dynamic UPI QR generation, Android `Intent.ACTION_SEND` to target payment apps

---

## 💡 Project Status & Prototype Note

SplitPay was conceived, designed, and built by a computer science student to solve the genuine day-to-day friction of splitting expenses among hostel and college peers.

> **Engineering Note**: This project is an end-to-end working prototype that has been validated through daily use among real student groups. Because it is an independent student project, it intentionally leverages dynamic UPI QR image generation and force-sharing to payment apps rather than holding custodial balances or paying payment aggregator commission fees. The core split logic, cumulative ledger algorithms, and user interaction patterns represent a proven feature set ready for native fintech integration.

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
