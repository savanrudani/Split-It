# Deployment & Release Runbook

This runbook documents the exact procedures for compiling production release artifacts and deploying backend cloud triggers.

---

## 1. Native Android Release Build (`spilt_native`)

### 1.1 Compilation
Run the release build command targeting the physical 64-bit ARM architecture (`android-arm64`):

```powershell
cd d:\ALL\SpiltPay_v3\spilt_native
& "D:\ALL\app\flutter\bin\flutter.bat" build apk --release --target-platform android-arm64
```

* **Output Artifact**:
  `spilt_native\build\app\outputs\flutter-apk\app-release.apk`
* **Typical Size**: ~25.1 MB.
* **Optimization Note**: Material Icon tree-shaking is enabled by default to reduce binary footprint.

### 1.2 Installing to Connected Physical Device
```powershell
adb install -r "spilt_native\build\app\outputs\flutter-apk\app-release.apk"
```
* **Expected Output**:
  ```text
  Performing Streamed Install
  Success
  ```

### 1.3 Launching the Application
```powershell
adb shell am start -n com.spiltapp.splitit/.MainActivity
```
* **Expected Output**:
  ```text
  Starting: Intent { cmp=com.spiltapp.splitit/.MainActivity }
  ```

---

## 2. Firebase Cloud Functions Deployment (`functions`)

When modifications are made to `functions/index.js`:

```powershell
cd d:\ALL\SpiltPay_v3\functions
firebase deploy --only functions
```

* Deploys `onNewMessage` v2 Cloud Function on Node.js 20.
* Target project is configured in `.firebaserc` (`spiltapp-b3f9c`).

---

## 3. React Web Client Build (`money-manager`)

When compiling the web benchmark or hosting assets:

```powershell
cd d:\ALL\SpiltPay_v3\money-manager
npm run build
```
* Production web build is output to `money-manager/build/`.
