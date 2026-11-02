# Environment Setup & Prerequisites

## 1. Workstation & System Specifications

* **Operating System**: Windows 11 (PowerShell terminal).
* **Workspace Directory**: `d:\ALL\SpiltPay_v3`
* **Native Flutter Application Directory**: `d:\ALL\SpiltPay_v3\spilt_native`
* **Web Client Directory**: `d:\ALL\SpiltPay_v3\money-manager`
* **Cloud Functions Directory**: `d:\ALL\SpiltPay_v3\functions`

---

## 2. Toolchains & SDK Paths

### 2.1 Flutter & Dart SDK
* **Flutter Version**: Flutter 3.29.0 / Dart 3.7.0.
* **SDK Binary Path**: `D:\ALL\app\flutter\bin\flutter.bat`
* **Verification Command**:
  ```powershell
  & "D:\ALL\app\flutter\bin\flutter.bat" --version
  ```

### 2.2 Android SDK & ADB
* **Android Debug Bridge (ADB)**: Available in global system PATH.
* **Target Architecture**: `android-arm64` (64-bit ARM physical devices).
* **Verify Connected Device**:
  ```powershell
  adb devices
  # Output should display: <device_id> device
  ```

### 2.3 Node.js & Firebase CLI
* **Node.js**: Node 20 LTS (required for Cloud Functions runtime).
* **Firebase Project ID**: `spiltapp-b3f9c`.
* **Verify Firebase CLI**:
  ```powershell
  firebase projects:list
  ```

---

## 3. Dependency Installation

### 3.1 Flutter Native Client
```powershell
cd d:\ALL\SpiltPay_v3\spilt_native
& "D:\ALL\app\flutter\bin\flutter.bat" pub get
```

### 3.2 Cloud Functions
```powershell
cd d:\ALL\SpiltPay_v3\functions
npm install
```

### 3.3 React Web Client (Reference)
```powershell
cd d:\ALL\SpiltPay_v3\money-manager
npm install
```
