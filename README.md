# 💸 SplitPay v2

SplitPay is a comprehensive money management and expense splitting application designed to help individuals and groups track their finances with ease. This repository is a monorepo containing the web client, mobile application, and backend cloud functions.

---

## 🏗️ Project Architecture

The project is divided into three main components:

- **Web App (`/money-manager`)**: Built with **React.js**, providing a sleek and responsive dashboard for desktop and mobile browsers.
- **Mobile App (`/spilt_flutter`)**: A cross-platform mobile application developed using **Flutter**, delivering a native experience on both iOS and Android.
- **Backend (`/functions`)**: **Firebase Cloud Functions** written in Node.js to handle secure server-side logic and database triggers.

---

## ✨ Core Features

- **Group Expense Splitting**: Easily split bills with friends and family.
- **Real-time Synchronization**: Powered by Firebase Firestore for instant updates across all devices.
- **Expense Categorization**: Track where your money goes with detailed categories.
- **Multi-platform Access**: Seamlessly switch between web and mobile versions.
- **Secure Authentication**: Integrated with Firebase Auth for robust user security.

---

## 🚀 Getting Started

### 1. Web Application (`money-manager`)
```bash
cd money-manager
npm install
npm start
```
The app will be available at `http://localhost:3000`.

### 2. Mobile Application (`spilt_flutter`)
Ensure you have the [Flutter SDK](https://docs.flutter.dev/get-started/install) installed.
```bash
cd spilt_flutter
flutter pub get
flutter run
```

### 3. Firebase Functions
```bash
cd functions
npm install
```
To deploy: `firebase deploy --only functions`

---

## 🛠️ Technology Stack

- **Frontend**: React.js, CSS3
- **Mobile**: Flutter, Dart
- **Backend**: Node.js, Firebase Cloud Functions
- **Database**: Firebase Firestore
- **Authentication**: Firebase Auth

---

## 📁 Repository Structure

```text
SpiltPay_v2/
├── money-manager/      # React Web Application
├── spilt_flutter/      # Flutter Mobile Application
├── functions/          # Firebase Cloud Functions
├── firebase.json       # Firebase Configuration
└── .gitignore          # Root-level ignore rules
```

---

## 📄 License
This project is licensed under the MIT License - see the LICENSE file for details.
