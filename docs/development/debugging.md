# Debugging Runbook (Physical Android Device & ADB)

This runbook contains commands and diagnostic procedures for debugging SpiltPay on physical Android devices.

---

## 1. ADB Connection Diagnostics

Verify device availability:
```powershell
adb devices
```
If the device appears as `unauthorized`:
* Unlock the phone and accept the **"Allow USB Debugging"** prompt.
* If daemon is hung, restart it:
  ```powershell
  adb kill-server
  adb start-server
  ```

---

## 2. Inspecting Foreground Window & Activity State

Verify which activity is active on the device:
```powershell
adb shell "dumpsys window | grep -E 'mCurrentFocus|mFocusedApp'"
```
* **Expected Active App**: `com.spiltapp.splitit/com.spiltapp.splitit.MainActivity`

---

## 3. Capturing Device Screen State

To visually verify UI state, layout alignment, or error toasts without requiring the user to send screenshots:
```powershell
adb exec-out screencap -p > "device_screenshot.png"
```

---

## 4. Reading Runtime Logs (Logcat)

Filter logs specifically for Flutter Dart exceptions and native Android runtime errors:
```powershell
adb logcat -v time -s flutter:* AndroidRuntime:*
```
To clear log buffer before reproducing a bug:
```powershell
adb logcat -c
```

---

## 5. Debugging Common Issues

### 5.1 Google Sign-In Fails with `ApiException: 10`
* **Root Cause**: SHA-1 fingerprint mismatch between the local debug keystore and Firebase Console.
* **Fix**:
  1. Extract debug keystore SHA-1:
     ```powershell
     keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
     ```
  2. Verify that both debug and release SHA-1 fingerprints are added to Firebase Project `spiltapp-b3f9c` under Android App `com.spiltapp.splitit`.
  3. Re-download and place `google-services.json` in `spilt_native/android/app/`.

### 5.2 UPI QR Image Intent Does Not Open Payment App
* **Check**: Verify the target payment app (Google Pay, PhonePe, Paytm, FamPay) is actually installed on the physical device.
* **Inspect Intent Logcat**:
  ```powershell
  adb logcat -s ActivityTaskManager:* IntentFirewall:*
  ```
  Confirm that `Intent.ACTION_SEND` contains `image/png` and is granted URI read permissions (`FLAG_GRANT_READ_URI_PERMISSION`).
