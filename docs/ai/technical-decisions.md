# Architecture Decision Records (ADRs) & Technical Rationale

This document records the foundational architectural decisions made in SpiltPay, detailing the context, decisions, trade-offs, and rejected alternatives.

---

## ADR 1: Native Flutter Client (`spilt_native`) vs. WebView Hybrid Wrapper (`spilt_flutter`)
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  The initial prototype embedded the React web client inside an Android WebView container (`spilt_flutter`). While functional for early prototyping, users experienced occasional touch latency, complex bidirectional JavaScript bridges, and Webview-specific Google Sign-In security blocks (`disallowed_useragent`).
* **Decision**:
  Rewrite the mobile client as a 100% pure native Flutter application (`spilt_native`, package `com.spiltapp.splitit`, app title **SplitIt**).
* **Rationale & Trade-offs**:
  * **Pros**: Native 60fps scrolling, zero WebView bridging overhead, native Google Sign-In SDK, seamless device contacts access via native APIs, instant QR intent dispatch.
  * **Cons**: Required re-implementing UI components in Flutter Dart while maintaining 1:1 parity with the React web benchmark.
* **Rejected Alternative**: Continuing with the WebView shell and attempting to patch JavaScript interface methods.

---

## ADR 2: Dynamic NPCI QR Image Force-Sharing vs. Payment Gateways / Deep Links
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Group expense apps typically require users to settle debts. However:
  1. Payment aggregators (Razorpay, Cashfree) require corporate registration and charge 2–3% transaction fees.
  2. URL deep links (`upi://pay?pa=...`) fail on modern Android due to package visibility restrictions and banking app security policies.
* **Decision**:
  Dynamically render an NPCI-compliant UPI QR code in device memory and dispatch it directly to external UPI applications (Google Pay, PhonePe, Paytm, FamPay, BHIM) using Android's native `Intent.ACTION_SEND` image intent.
* **Rationale & Trade-offs**:
  * **Pros**: Zero payment gateway commissions, no custodial money liability, 100% bypass of URL deep-link blocking, works with all major Indian UPI applications.
  * **Cons**: Requires payee to have a valid UPI ID (VPA) registered in their SpiltPay profile.

---

## ADR 3: Symmetrical Bidirectional Ledger Model
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Roommates and students have ongoing running debts that accumulate across multiple daily meals and groceries. Forcing immediate settlement per transaction creates high friction.
* **Decision**:
  Maintain a single document per friend pair at `ledger/{getChatId(uidA, uidB)}` storing `{ [uidA]: balanceA, [uidB]: balanceB }` where $\text{balanceA} == -\text{balanceB}$.
* **Rationale & Trade-offs**:
  * **Pros**: Atomic transactions, mathematically impossible for ledger to desynchronize, automatic direction inversion when overpaying.
  * **Rejected Alternative**: Storing separate independent balance records for each user in their own profile subcollection (prone to distributed transaction desynchronization).

---

## ADR 4: In-Memory Month/Year Filtering vs. Firestore Composite Indexes
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Querying splits and expenses by `participants == uid AND month == X AND year == Y AND createdAt DESC` in Firestore requires composite index creation. If an index is missing or building, queries crash with `FAILED_PRECONDITION`.
* **Decision**:
  Query Firestore using single-field clauses (`arrayContains: myUid` or `where('uid', isEqualTo: myUid)`), and filter by month/year in-memory within client stream transformers.
* **Rationale & Trade-offs**:
  * **Pros**: Zero composite index dependencies, immediate development agility, zero query crashes. Given that active student users accumulate hundreds (not millions) of expenses per year, client-side filtering runs in <2ms with negligible memory impact.

---

## ADR 5: Cascade Split Operations with Isolated Personal Expense Hiding
* **Date**: November 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Previously, deleting a split from **My Splits** tab deleted the split document and reversed the ledger, but left the message card in chat. Clicking delete in chat reversed the ledger a second time. Additionally, deleting a personal expense riskily threatened group records.
* **Decision**:
  1. Split deletion cascades synchronously: reverses ledger once, deletes all participants' chat cards, and deletes the split doc.
  2. Chat split deletion invokes the same cascade logic.
  3. Personal expense deletion uses `hideSplitExpense` (`hiddenForExpenses` arrayUnion), leaving group splits and ledgers untouched.
* **Rationale**: Complete consistency between My Splits, Chat, and Expense tabs with zero duplicate ledger adjustments.

---

## ADR 6: Native MediaStore QR Export & Device-Native App Launcher Icon Streaming
* **Date**: November 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  1. Apps like PhonePe and Paytm restrict third-party `ACTION_SEND` intent sharing for P2P UPI transfers, but feature built-in scanners that allow users to upload QR images from their device photo gallery.
  2. Bundled static assets for UPI app icons often suffer from outdated logos, wide rectangular wordmark scaling distortion in square grids, and invisible dark elements in Dark Mode.
* **Decision**:
  1. Implement native `saveQRToGallery` using Android's `MediaStore.Images.Media` API (`Pictures/SplitIt`) without requiring runtime storage permissions on modern Android versions (Android 10+).
  2. Dynamically extract 1:1 authentic square launcher icons directly from device-installed APKs via `packageManager.getApplicationIcon()` and stream compressed base64 bitmaps over MethodChannel.
  3. Wrap all icons inside white rounded squircle containers (`borderRadius: 12`) to enforce contrast across dark/light themes.
* **Rationale & Trade-offs**:
  * **Pros**: Zero distortion, instant compatibility with PhonePe/Paytm photo-scan flows, automatic adaptation to device-installed app versions, 100% theme contrast.
  * **Rejected Alternative**: Storing static PNGs for every potential Indian UPI app or relying strictly on deep links that fail on Android 11+.

---

## ADR 7: Themed Vector Category Assets & Bottom Sheet Navigation Architecture
* **Date**: November 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  1. Default system emojis for expense categories rendered inconsistently across Android OEM flavors (Samsung, Xiaomi, OnePlus) and lacked dark-mode contrast tuning.
  2. Native Flutter `DropdownButton` caused noticeable layout jump and jitter when displaying extensive category lists (20+ items) inside dialogs.
  3. Global `PopScope` on `MainShell` was intercepting the Android hardware back gesture and unilaterally jumping to tab 0, ignoring nested screen drill-down states.
* **Decision**:
  1. Replace system emojis with dedicated light/dark asset pairings under `assets/icons/categories/` resolved dynamically via `ExpenseCategory.getAsset(isDark)`.
  2. Standardize all category selections across Add Expense, Edit Expense, and Set Category onto a unified modal bottom sheet (`_openCategorySelectionSheet`) opening at 85% screen height with compact vertical density.
  3. Expose `handleBackPress()` on `ExpenseTabScreenState` and link via `GlobalKey<ExpenseTabScreenState>` to `MainShell`'s `PopScope` to unwind drill-downs and active filters prior to triggering root tab changes.
* **Rationale & Trade-offs**:
  * **Pros**: Pixel-perfect aesthetic consistency across all devices, zero layout jitter with arbitrary number of categories, intuitive Android back button behavior matching platform standards.

---

## ADR 8: Native PackageManager OTA Verification & Manual User-Initiated APK Install
* **Date**: November 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  1. Hardcoding the app version in Dart caused persistent false update prompts after upgrades, while `Directory.systemTemp` resolved outside standard `FileProvider` cache roots on Android.
  2. Launching `PackageInstaller` automatically upon stream completion collided with OEM biometric/App Lock prompts (OxygenOS SafeCenter), causing `INSTALL_FAILED_VERIFICATION_FAILURE` (`App not installed.`) and leaving stale installer tasks in Recents.
* **Decision**:
  1. Query installed app metadata (`getAppVersion`), inspect downloaded APKs (`getApkVersion`), check unknown-sources permission (`canInstallPackages`), and prune stale update files (`cleanUpUpdateApk`) natively via Android `PackageManager`.
  2. Never auto-launch the system installer on download completion; validate APK archive package name and `versionCode > installed` first, then launch with `FLAG_ACTIVITY_NEW_TASK | FLAG_ACTIVITY_CLEAR_TASK`, `ClipData`, and `WidgetsBindingObserver` resume state syncing on explicit `"Install Now"` tap.
  3. Separate GitHub Actions CI (`push`/`pull_request` on `main`) from CD (`workflow_dispatch`/`v*` tags) and publish the binary directly as `SplitIt.apk`.
* **Rationale & Trade-offs**:
  * **Pros**: Zero additional Flutter plugin dependencies (`package_info_plus` avoided), eliminates version-desync update loops and background biometric lock collisions, speeds up CD release dispatches.

