# Authentication & User Profile Management

SpiltPay integrates Firebase Authentication to provide fast, reliable, and secure user identification across Android and Web.

---

## 1. Authentication Providers

### 1.1 Native Google Sign-In
* **Engine**: Google Sign-In SDK via Flutter plugin `google_sign_in: ^6.2.2`.
* **Flow**:
  1. User taps **"Continue with Google"** on [`LoginScreen`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/login/login_screen.dart).
  2. The Google Android Credential Picker presents registered accounts on the device.
  3. The SDK obtains an `idToken` and `accessToken`.
  4. Credentials are exchanged with Firebase Auth (`GoogleAuthProvider.credential(...)`).
  5. If the user record exists in `users/{uid}`, profile data is loaded; if not, a new user document is initialized with Google display name, email, and photo URL.

### 1.2 Email & Password
* **Engine**: Direct Firebase Auth `createUserWithEmailAndPassword` and `signInWithEmailAndPassword`.
* **Usage**: Available as a secondary option for users who prefer credential-based sign-in.

---

## 2. Profile Setup & Multi-UPI Management

### 2.1 First-Time Onboarding
Upon first sign-in, users complete a quick profile setup:
1. **Display Name**: Pre-filled from Google account or entered manually.
2. **Phone Number**: 10-digit mobile number, normalized to remove country codes (`+91`) or spaces. Used for frictionless friend discovery.
3. **Primary UPI VPA**: Virtual Payment Address (e.g. `username@okaxis`, `9876543210@paytm`). This is critical because SpiltPay uses peer-to-peer UPI settlements rather than custodial balances.

### 2.2 Multiple UPI ID Support
Users can store multiple UPI IDs (e.g., personal Google Pay VPA, business PhonePe VPA, or FamPay student account):
* Saved in `users/{uid}.upis` as an array of objects:
  ```json
  [
    { "id": "alex@okaxis", "name": "Google Pay", "isPrimary": true },
    { "id": "alex@ybl", "name": "PhonePe", "isPrimary": false }
  ]
  ```
* In [`EditProfileScreen`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/edit_profile/edit_profile_screen.dart), users can:
  * Add new VPAs.
  * Delete non-primary VPAs.
  * Switch the active primary VPA with a single tap.

---

## 3. Local Profile Caching & Instant Cold Start

To eliminate empty screens or loading spinners on app launch:
* When a user profile is fetched from Firestore, key fields (`uid`, `name`, `email`, `phone`, `primaryUpi`, `photo`) are cached in device `shared_preferences`.
* During application startup in `main.dart`, if a cached user is found, the application immediately paints the `MainShell` dashboard with cached data while the background Firestore snapshot listener synchronizes the latest profile state.

---

## 4. Sign-Out Lifecycle
When a user signs out via Settings:
1. Modal confirmation is requested (`ConfirmDialog`).
2. Current Firestore listeners are disposed.
3. Local cached session data in `shared_preferences` is cleared.
4. `FirebaseAuth.instance.signOut()` and `GoogleSignIn().signOut()` are executed.
5. Navigation state resets to `LoginScreen`.
