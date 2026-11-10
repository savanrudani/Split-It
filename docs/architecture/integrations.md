# External Integrations: UPI Settlements & QR Force-Sharing

SpiltPay provides direct peer-to-peer UPI settlements without relying on custodial accounts or fee-charging payment gateway aggregators.

---

## 1. Why Traditional Methods Fail

### 1.1 The Payment Gateway Problem
Payment aggregators (e.g. Razorpay, Cashfree, PayU):
* Charge 2% to 3% commission on every transaction.
* Require a registered business entity (LLP/Pvt Ltd), GST registration, and corporate merchant accounts.
* Are completely impractical for peer-to-peer college students splitting chai, food, and grocery bills.

### 1.2 The UPI Deep Link (`upi://pay`) Problem on Modern Android
Historically, apps launched external payments using URL schemes like `upi://pay?pa=user@vpa&am=100`. On modern Android (Android 11, 12, 13, 14):
* Android enforces strict **Package Visibility** policies.
* Major UPI applications (such as Google Pay, PhonePe, Paytm, and FamPay) actively block or ignore unverified deep links originating from non-whitelisted third-party apps to prevent clickjacking and unauthorized merchant payments.
* URL intents frequently fail silently or dump the user on the home screen of the payment app without pre-filling the amount or recipient.

---

## 2. The SpiltPay Solution: Dynamic QR Image Force-Sharing

To bypass deep link restrictions while avoiding gateway fees, SpiltPay uses **Dynamic NPCI QR Image Generation and Native Intent Force-Sharing**:

```mermaid
graph TD
    A[User taps 'Pay ₹X' in Chat] --> B[App queries installed UPI packages]
    B --> C[PaymentAppSheet displays installed apps GPay / PhonePe / etc.]
    C --> D[User selects app e.g. Google Pay]
    D --> E[App formats NPCI UPI URI: upi://pay?pa=VPA&pn=NAME&am=AMOUNT&cu=INR]
    E --> F[App dynamically renders in-memory PNG QR Code]
    F --> G[Android Intent.ACTION_SEND dispatches QR image stream to target app package]
    G --> H[Google Pay opens with QR image recognized, VPA and Amount pre-filled!]
```

### 2.1 The NPCI-Standard URI Structure
The QR code is generated following the National Payments Corporation of India (NPCI) UPI specifications:
```text
upi://pay?pa=<recipient_vpa>&pn=<recipient_name>&am=<amount_in_two_decimals>&cu=INR&tn=SpiltPay+Settlement
```

### 2.2 Supported UPI Applications & Package Visibility
To satisfy Android 11+ Package Visibility (`<queries>` in `AndroidManifest.xml`), SpiltPay explicitly declares and dynamically queries supported UPI apps:
* **Google Pay**: `com.google.android.apps.nbu.paisa.user`
* **PhonePe**: `com.phonepe.app`
* **Paytm**: `net.one97.paytm`
* **BHIM**: `in.org.npci.upiapp`
* **Amazon Pay**: `in.amazon.mShop.android.shopping` / `com.amazon.mShop.android.shopping`
* **FamPay**: `com.fampay.in`
* **Slice**: `indwin.c3.shareapp`
* **Navi**: `com.naviapp`
* **POP UPI**: `com.popclub.android`
* **CRED**: `com.dreamplug.androidapp`
* **MobiKwik**: `com.mobikwik_new`
* **BharatPe**: `com.bharatpe.app`
* **PayZapp (HDFC)**: `com.hdfcbank.payzapp`
* **YONO SBI**: `com.sbi.lotusintouch`
* **BHIM SBI Pay**: `com.sbi.upi`
* **iMobile Pay (ICICI)**: `com.csam.icici.bank.imobile`

### 2.3 Runtime 1:1 OS Launcher Icon Streaming
Instead of static or distorted rectangular logos, [`MainActivity.kt`](file:///d:/ALL/SpiltPay_v3/spilt_native/android/app/src/main/kotlin/com/spiltapp/splitit/MainActivity.kt) invokes Android's native `packageManager.getApplicationIcon()`, converts the official launcher drawable to an in-memory 96x96 PNG bitmap, and streams base64 bytes to Flutter over the `com.spiltapp/share` method channel. In Flutter, all icons are rendered inside rounded white squircles (`borderRadius: 12`) to guarantee high-contrast legibility across both Dark and Light UI themes.

---

## 3. MediaStore Scoped Storage Gallery QR Export

Applications such as PhonePe and Paytm restrict third-party `Intent.ACTION_SEND` image piping for peer VPAs, but provide first-class support for **scanning QR codes uploaded from the device photo gallery**:
1. Tapping **`Save QR`** executes `saveQRToGallery` via Android's `MediaStore.Images.Media` API (`Pictures/SplitIt`).
2. An offscreen graphics pipeline generates a clean, compact payment photo card featuring:
   * **Pay to [Friend Name]**
   * **₹[Amount]** in bold brand red
   * Large scannable QR code with red corner finder eyes and the official SplitIt center app logo (`assets/icon.png`).
3. The photo is immediately indexed in device MediaStore with zero runtime storage permissions required on Android 10+ (API 29+).
4. When returning to SpiltPay after uploading the photo in PhonePe or Paytm, the app lifecycle resumption handler automatically dismisses lingering sheets and presents the **"Did you send the payment?"** confirmation prompt.

---

## 4. Manual Copy Fallback

If a user prefers manual transfer:
* Tapping **"Copy UPI & Open App"** copies the friend's exact VPA to the clipboard, centers the app selection picker above Android's bottom clipboard preview, and launches the target application via `pm.getLaunchIntentForPackage()`.

---

## 5. In-App Shake & Motorola Chop Gesture Architecture

To provide instantaneous peer payment receiving, SpiltPay integrates an in-app physical gesture detector in [`MainActivity.kt`](file:///d:/ALL/SpiltPay_v3/spilt_native/android/app/src/main/kotlin/com/spiltapp/splitit/MainActivity.kt):

### 5.1 Continuous Gravity Subtraction (High-Pass Linear Filter)
A low-pass filter tracks the continuous gravity baseline vector ($\alpha = 0.8$):
$$\text{gravity}_i = \alpha \cdot \text{gravity}_i + (1 - \alpha) \cdot \text{raw}_i$$
$$\text{linear}_i = \text{raw}_i - \text{gravity}_i$$
Subtracting gravity guarantees that static tilting, rotation, and re-orienting the phone produces near-zero linear acceleration ($< 3.0\text{ m/s}^2$), completely eliminating orientation false positives.

### 5.2 Z-Axis Surface Drop & Bed-Toss Rejection
When a device is dropped on a table or tossed onto a bed/cushion, the impact deceleration shock is concentrated perpendicularly on the phone's screen face ($Z$-axis). The detector checks:
$$\text{if } |linearZ| > 1.8 \cdot \sqrt{linearX^2 + linearY^2} \text{ and } |linearZ| > 10.0\text{ m/s}^2$$
Any drop event matching this signature immediately resets the gesture state machine and discards the impulse.

### 5.3 Direction Reversal State Machine (Motorola Chop Style)
An intentional wrist chop (Motorola flashlight gesture) or deliberate sideways double-shake produces rapid directional reversals along the dominant planar axis ($X$ or $Y$):
* **Peak Acceleration Threshold**: Must exceed $12.5\text{ m/s}^2$ ($\sim 1.27\text{g}$ dynamic impulse).
* **Zero-Crossing Hysteresis**: Must cycle back below $4.0\text{ m/s}^2$ between alternating peaks.
* **Reversal Count**: Must register at least 3 rapid reversals ($+ \to - \to + \to -$) within an $850\text{ms}$ window.
* **Lifecycle & Battery Hygiene**: The accelerometer listener is registered strictly on `onResume()` using `SENSOR_DELAY_GAME` and unregistered immediately on `onPause()`, consuming zero background battery.

