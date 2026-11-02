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

### 2.2 Native Intent Dispatch
In [`upi_apps.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/utils/upi_apps.dart):
* Target application packages:
  * **Google Pay**: `com.google.android.apps.nbu.paisa.user`
  * **PhonePe**: `com.phonepe.app`
  * **Paytm**: `net.one97.paytm`
  * **FamPay**: `com.fampay.in`
  * **BHIM**: `in.org.npci.upiapp`
* The generated PNG image is temporarily saved to application cache and dispatched via `Intent.ACTION_SEND` with `image/png` MIME type, targeted explicitly with `intent.setPackage(targetPackage)`.
* Every major UPI application features a built-in intent receiver designed to accept QR code images, parse the payload, and instantly open the payment confirmation screen.

---

## 3. Manual Copy Fallback

If a user is on an unsupported device or prefers to use an unlisted banking app:
* Tapping **"Pay Manually"** opens a modal displaying the friend's exact UPI ID.
* Tapping **"Copy"** copies the VPA to the clipboard with an instant confirmation toast so the user can paste it into any UPI app.
