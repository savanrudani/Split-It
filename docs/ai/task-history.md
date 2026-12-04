# Verified Task & Bug Fix History

This document maintains a chronological audit trail of completed tasks, bug fixes, root causes, and commit references.

---

## Task Audit Log

### Task ID: `TASK-20261204-03`
* **Date**: 2026-12-04
* **User Requirement**:
  - In the **Request Money** modal inside Chat, place the **Amount (`₹`)** field back on top and the **Reason** field below it.
  - Auto-focus the **Amount** field (opening the numeric keyboard immediately) when tapping **Request**, while keeping validation errors and field shake animations working for both fields.
* **Root Causes & Design**:
  - A prior update placed the Reason field above Amount and focused `_requestReasonFocusNode` on modal open, opening the text keyboard instead of the numeric keyboard.
* **Implementation Details**:
  - Reordered `_buildRequestMoneyModal` so the Amount `TextField` (`_requestShakeKey`, `_requestAmountFocusNode`, `autofocus: true`) appears above the Reason `TextField` (`_requestReasonShakeKey`, `_requestReasonFocusNode`).
  - Updated the Request button `addPostFrameCallback` to focus `_requestAmountFocusNode`.
  - Updated `_handleSendMoneyRequest` to validate Amount (`<= 0` / `> 999999`) before Reason (`note.isEmpty`) so errors and shake animations trigger top-to-bottom.
* **Behavior Before**:
  - Reason appeared above Amount and received initial focus/text keyboard on opening the Request Money modal.
* **Behavior After**:
  - Amount appears above Reason, receives initial cursor focus and numeric keyboard on opening, and both fields validate with independent error messages and shake animations.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Release build: `flutter build apk --release --target-platform android-arm64` succeeded (`28.5MB`).
  - Physical device verification: Installed and verified on OnePlus 12R (`a12e2aa9`). Confirmed by user.
* **Related Commit**: Pending (see Git log for `feat(chat): reorder Request Money modal fields and auto-focus amount`)
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261204-02`
* **Date**: 2026-12-04
* **User Requirement**:
  - Fix stale `SETTLED ₹0.00` balance when opening a chat directly from a cold-start push notification.
  - Add a visible `SplitLogoLoader` processing overlay and double-tap prevention across all financial and deletion actions in Chat (`Delete Split`, `Cancel Request`, `Cash Settle`, etc.).
* **Root Causes & Design**:
  - Single-friend `ledgerStream` shared the singleton `_activeLedgerStream` / `_activeLedgerKey` with `HomeScreen` and suppressed emission when `_cachedLedger[fid]` matched the snapshot, leaving `ChatScreen`'s `StreamBuilder` with `null` data and falling back to `widget.initialBalance ?? 0.0`.
  - `Delete Split`, `Cancel Request`, and `Cash Settle` lacked `_isBusy` guards, and `ChatScreen` did not mount `ProcessingOverlay`.
* **Implementation Details**:
  - Returned a dedicated single-friend Firestore snapshot stream in `FirestoreService.ledgerStream` when `friendUids.length == 1` and seeded `ChatScreen`'s `StreamBuilder` with `initialData` from `widget.initialBalance ?? cachedLedger`.
  - Upgraded `ProcessingOverlay` to render the Light/Dark-themed Z-axis `SplitLogoLoader` with an `AbsorbPointer` touch blocker, mounted it in `ChatScreen`, and guarded all financial/deletion actions with `_isBusy` while keeping plain text messaging lightweight via `_isSendingText`.
* **Behavior Before**:
  - Notification-opened chats flashed `SETTLED ₹0.00` until navigating back to Home; deleting splits/requests or settling cash had no loader or double-tap lock.
* **Behavior After**:
  - Notification-opened chats show the live balance immediately; all financial/delete actions display the `SplitLogoLoader` overlay and block double-taps.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Release build: `flutter build apk --release --target-platform android-arm64` succeeded (`28.5MB`).
  - Physical device verification: Installed and verified on OnePlus 12R (`a12e2aa9`). Confirmed by user.
* **Related Commit**: `639b687`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261204-01`
* **Date**: 2026-12-04
* **User Requirement**:
  - Update all `ConfirmDialog` Cancel buttons to solid Black (Light Mode) / solid White (Dark Mode) with exact button height parity.
  - Fix `Log out?` dialog to dim the entire screen including the bottom navbar, remove the red box, and replace the logout icon with the custom circular `LogoutIcon` (Light/Dark themed).
  - Update `"Did you send the payment?"` card to show **Your DP → Amount + Arrow → Friend's DP**, green `Yes, I Paid` button, and black/white `No, I didn't` button.
  - Remove the UPI section from Home, apply elevated white shadow cards to Home (`SummaryBar` and `FriendCard`) in Light Mode, redesign `FriendRequestsSection` with full-width bottom buttons, replace the blue `👥` empty state with `FriendsIcon`, and fix deleted friends persisting in `Create Split` when 0 friends remain.
  - Replace the `🧾` emoji on chat `SplitCard` with `AppSvgIcon('receipt')`.
  - Make **Reason** compulsory in Request Money (on top, auto-focused, with its own shake key) and display Reason on top / Amount below on `MoneyRequestCard`.
  - Post themed `splitDeleted` / `requestDeleted` audit cards in chat when splits or money requests are deleted (no delete icon, bottom-right time/ticks, and `"Delete for everyone"` disabled).
* **Root Causes & Design**:
  - `ProfileTabScreen` rendered `ConfirmDialog` inside its own `Stack` underneath `MainShell`'s floating navbar; switching to `showGeneralDialog(..., useRootNavigator: true)` dims the full viewport.
  - `deleteSplitCascade` called `addMessage` without `createdAt`, causing Firestore's `.orderBy('createdAt')` chat stream to exclude the audit message even though notifications fired. `Cancel Request` in `_showMoneyRequestOptions` also lacked `requestDeleted` posting.
  - `friendsStream` and `prewarmFriends` returned early on `list.isEmpty` without clearing `_cachedHomeFriends`, `_cachedSplitFriends`, and `_saveFriendsToPrefs([])`, leaving deleted friends cached in `Create Split`.
  - `ListView.separated` in `FriendRequestsSection` lacked `padding: EdgeInsets.zero`, inheriting top status-bar padding.
* **Implementation Details**:
  - Standardized `ConfirmDialog` button heights (`46px`), added `LogoutIcon` and `FriendsIcon` `CustomPainter` widgets, updated `MainShell` payment confirm UI, polished `HomeScreen`/`SummaryBar`/`FriendCard`/`FriendRequestsSection`, added `SplitDeletedCard`, updated `MoneyRequestCard` & `SplitCard`, fixed `FirestoreService` empty-list cache clearing and `addMessage` default `createdAt`, and updated `ChatScreen` request modal & delete guards.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Release build: `flutter build apk --release --target-platform android-arm64` succeeded (`28.5MB`).
  - Physical device verification: Installed and verified end-to-end on OnePlus 12R (`a12e2aa9`). Confirmed and approved by user (`ok done so commit it and push it`).
* **Related Commits**: `e15ba85`, `42fb168`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261203-01`
* **Date**: 2026-12-03
* **User Requirement**:
  - Fix friend search bug where searching for users (such as `rushi` or `Tester 2`) worked from the main account (`rudanisavan249@gmail.com`) but returned no results from test account `tester 1` (`savanrudani2007@gmail.com`).
* **Root Causes & Design**:
  - Commit `4a04319` filtered search results and contact suggestions by matching normalized phone numbers (`norm == myNormPhone`), which excluded other test accounts sharing the placeholder `0000000000` phone number.
  - Commit `0e007d6` added a `nameLower` prefix query in `searchUsersByName` that returned early whenever `fastSnap.docs.isNotEmpty` (even if only the searching user or another prefix match was found), skipping the fallback and missing legacy users without `nameLower` as well as middle/last-name substring matches.
* **Implementation Details**:
  - Added `_isRealPhone(norm)` guard in `AddFriendScreen` so all-zero placeholder numbers are not used in self/friend phone exclusion (`u.uid == myUid` and email checks remain active).
  - Updated `FirestoreService.searchUsersByName` to perform a case-insensitive substring match across `users` (capped at 20 results), guaranteeing recall for prefix, middle/last-name, and legacy accounts.
* **Behavior Before**:
  - Test accounts sharing `0000000000` filtered each other out, and non-contact users with middle/last-name matches or missing `nameLower` were skipped when prefix queries returned any doc.
* **Behavior After**:
  - Searching by name finds matching users consistently across all accounts regardless of placeholder phone numbers or contact book presence.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Release build: `flutter build apk --release --target-platform android-arm64` succeeded (`28.5MB`).
  - Physical device verification: Installed on OnePlus 12R (`a12e2aa9`) and confirmed working by user (`ok you commit this search is working now`).
* **Related Commit**: `9983575`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261202-02`
* **Date**: 2026-12-02
* **User Requirement**:
  - Fix post-Google-Sign-In static login screen flash before Home screen appears.
  - Redesign the Login screen to be minimal and follow the app's Light/Dark theme: `"Welcome"` in large text at the top, Split It logo + name + `"Split your expenses"` centered in the middle, and Google login button at the bottom.
  - Build a custom 3-part Z-axis logo processing loader (`SplitLogoLoader`) where the 3 tiles lift sequentially (`1 → 2 → 3 → 1…`) with shadows and clean spacing without touching.
* **Root Causes & Design**:
  - When `authStateChanges` emitted the signed-in user after `signInWithGoogle()`, `AuthGate` switched branches and mounted a fresh `LoginScreen` instance where `_loading` defaulted to `false`, briefly showing `"Continue with Google"` before `MainShell` mounted.
  - `LoginScreen` previously used a hardcoded light background and 3 feature highlight cards.
* **Implementation Details**:
  - Created `spilt_native/lib/core/widgets/split_logo_loader.dart` using the exact 3 SVG panel paths, staggered cosine Z-axis lift (`0.88` to `1.08` scale), Z-order sorting, and drop shadows.
  - Updated `spilt_native/lib/presentation/screens/login/login_screen.dart` to preserve `AuthService.instance.isSigningIn` in `initState()`, adapt to Light/Dark theme, use the top-middle-bottom minimal layout, and render `SplitLogoLoader` inside `"Connecting to Google…"`.
* **Behavior Before**:
  - Static `"Continue with Google"` flashed briefly after account selection; login screen had hardcoded light styling and extra feature cards; button used a generic `CircularProgressIndicator`.
* **Behavior After**:
  - Smooth continuous `"Connecting to Google…"` state with custom 3-tile Z-axis `SplitLogoLoader` until Home mounts; minimal theme-aware login screen.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Build verification: `flutter build apk --release --target-platform android-arm64` succeeded (`28.5MB`).
  - Physical device verification: Installed and verified on OnePlus 12R (`a12e2aa9`). Confirmed and approved by user (`ok done commit it`).
* **Related Commit**: `ea375b6`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261202-01`
* **Date**: 2026-12-02
* **User Requirement**:
  - Fix duplicate categories appearing in **Expense → Statistics** (e.g., `Entertainment` and `Food & Dining` appearing twice).
* **Root Causes & Design**:
  - Group splits save category IDs (e.g., `'entertainment'`, `'food'`), whereas manual expenses save category names (e.g., `'Entertainment'`, `'Food & Dining'`). `_buildStatisticsContent` grouped by raw `e.category.trim()`, creating two separate map keys that later rendered with the same category title and icon.
* **Implementation Details**:
  - Normalized every non-uncategorized key in `_buildStatisticsContent` using `ExpenseCategory.find(catName).id` so split expenses and manual expenses in the same category aggregate together.
* **Behavior Before**:
  - Categories like `Entertainment` and `Food & Dining` appeared as two separate rows when both splits and manual expenses existed.
* **Behavior After**:
  - All expenses in the same category merge cleanly into a single row with accurate totals, counts, and percentages.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Build verification: `flutter build apk --release --target-platform android-arm64` succeeded (`28.5MB`).
  - Physical device verification: Installed and verified on OnePlus 12R (`a12e2aa9`). Confirmed and approved by user (`ok done commit it`).
* **Related Commit**: `0238157`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261128-02`
* **Date**: 2026-11-28
* **User Requirement**:
  - Fix cold-start Google Sign-In persistence regression where reopening the app prompted "Continue with Google" despite prior login.
  - Fix OxygenOS App Lock fingerprint / `"App not installed."` OTA installation failure, re-prompt cancelled updates on app resume, and migrate public OTA hosting to the user's Vercel deployment (`https://split-it-app-gamma.vercel.app`) with free-tier Spark Firebase untouched and private-repo compatibility.
  - Separate GitHub Actions CI and CD into two dedicated workflows (CI on push/PR only, CD strictly manual via `workflow_dispatch`) and resolve Vercel CLI double-directory deployment error.
* **Root Causes & Design**:
  - Device logcat showed `AndroidKeyStoreProvider` failing to load `firebear_main_key_id_for_storage_crypto` (`Key not found`), causing `FirebaseAuth.instance.currentUser` to return `null` on cold start even though `cached_user_profile` and Google Sign-In remained persisted.
  - Launching the APK via `ACTION_VIEW` `FileProvider` URI streamed the package during OxygenOS verification, triggering `App not installed.` over App Lock.
  - `MainShell` only checked for updates once in `initState()`, hiding cancelled updates until process kill.
  - Passing `landing-page` to `vercel deploy` when the Vercel project already had `Root Directory = landing-page` resolved to `landing-page/landing-page`.
* **Implementation Details**:
  - Added `trySilentRestore()` in `AuthService` and wired it into `_initializeApp()` and `AuthGate` in `main.dart` with a `ValueNotifier<bool>` restoration guard.
  - Rewrote native `installApk` in `MainActivity.kt` to use Android `PackageInstaller.Session` with `fsync` and mutable `PendingIntent` confirmation, pointed `UpdateService` to `https://split-it-app-gamma.vercel.app`, and added post-resume update checks in `MainShell`.
  - Split CI into `.github/workflows/ci.yml` (`push`/`pull_request` on `main`) and CD into `.github/workflows/release.yml` (`workflow_dispatch` only), running `vercel deploy --prod --yes` from repo root.
  - Bumped version metadata to `1.0.4+8`.
* **Behavior Before**:
  - Cold starts lost Firebase Auth on Keystore error, OTA installs failed on OxygenOS, cancelled updates stayed hidden, and Vercel CD failed on `landing-page/landing-page` while sharing a workflow file with CI.
* **Behavior After**:
  - Cold starts silently restore the Google/Firebase session behind the splash screen, OTA uses `PackageInstaller.Session`, cancelled updates re-prompt on resume, and CI/CD run in clean separate workflows with Vercel deployment from repo root.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Physical device (`a12e2aa9`, OnePlus 12R): Verified live `v1.0.2 → v1.0.3` OTA install and verified cold-start force-stop persistence landing directly on Home (`uiautomator` confirmed).
* **Related Commits**: `7279ee4`, `68f7753`, `a7032ec`, `2adf363`, `d8ae950`, `6955ff9`, `9900ec8`
* **Remaining Limitations**:
  - Live `v1.0.4` CD + Vercel deployment to be verified upon manual `Run workflow` dispatch.

---

### Task ID: `TASK-20261126-01`
* **Date**: 2026-11-26
* **User Requirement**:
  - Implement WhatsApp-style horizontal selected friends tray in Step 1 of SplitModal with two-line names (first name top, last name bottom), smooth slide animations on add/remove, and cross-button touch isolation.
  - Implement optimal bin-packing algorithm for participant chips in Step 2 of SplitModal to eliminate ragged right-edge gaps.
  - Add category selection with 9 predefined categories, centered dialog route, pure black `#000000` styling in dark mode, and 44px row heights.
  - Add haptic feedback to built-in calculator buttons and auto-scroll to reveal full calculator on expansion.
* **Root Causes & Design**:
  - The friend selection tray previously used full-name chips that consumed excessive horizontal space and lacked smooth shifting animations when items were added or removed.
  - Wrap-based chip rendering in Step 2 led to sub-optimal row breaks and uneven line occupancy.
  - Floating dialog positioning coordinates previously drifted relative to scroll offsets; centered dialog architecture ensures consistent geometry across light and dark themes.
* **Implementation Details**:
  - In `spilt_native/lib/presentation/screens/split/split_modal.dart`:
    - Replaced vertical chips with horizontal `SingleChildScrollView(child: Row(...))` tray; split names into two lines (first name on top, remaining on bottom, truncated with ellipsis).
    - Added upper-half hit testing on friend DPs for removal to avoid accidental deselects when tapping lower name labels.
    - Added `_packChipsIntoRows` with theoretical branch-and-bound bin-packing solver to balance participant chip row widths.
    - Implemented centered `_openCategoryPicker` dialog displaying all 9 categories with 44px comfortable row height, pure black background in dark mode, and haptic feedback.
    - Main Category selector bar updated with dead-centered icon and label, right arrow icon (opaque gesture detection), and clear `✕` button when a category is active.
  - In `spilt_native/lib/presentation/screens/split/widgets/general_calculator.dart`:
    - Added `HapticFeedback.lightImpact()` on all numeric and operator keys.
    - Added `onToggle` callback with auto-scroll integration in `SplitModal`.
  - In `spilt_native/lib/data/models/split_model.dart` and `spilt_native/lib/data/models/expense_model.dart`:
    - Added `category` field serialization and deserialization.
  - In `spilt_native/lib/data/services/firestore_service.dart`:
    - Updated `updateSplitCascade` to preserve or update split `category`.
  - In `spilt_native/lib/presentation/navigation/main_shell.dart`:
    - Wired `SplitModalKey` back press handling into root navigation.
* **Behavior Before**:
  - Selection lacked WhatsApp-style horizontal tray and smooth animations; category selection floated inconsistently; calculator lacked haptics and auto-scroll.
* **Behavior After**:
  - Smooth animated WhatsApp tray in Step 1, optimal chip layout in Step 2, dead-centered category dialog with pure black dark mode, and tactile calculator feedback.
* **Tests Performed**:
  - Static analysis: `flutter analyze` returned `No issues found!`.
  - Build verification: `flutter build apk --release --target-platform android-arm64` succeeded (28.4MB).
  - Physical device verification: Installed and verified on OnePlus 12R (`a12e2aa9`). User tested and confirmed: "OK DONE COMMIT IT".
* **Related Commit**: `b873967`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261125-01`
* **Date**: 2026-11-25
* **User Requirement**:
  - Implement on-device local storage persistence for all user and friend profile pictures (DPs).
  - Ensure zero image files are uploaded to or stored on Firebase Storage.
  - Enable instant (0ms) profile picture loading in low-network (2G/weak connectivity) areas and in complete offline mode (Airplane Mode).
  - Ensure zero modifications to any other app features or financial invariants.
* **Root Causes & Design**:
  - `UserAvatar` previously fetched avatar images directly over the network via standard `Image.network(photo!)` on every cold launch.
  - Flutter's default `ImageCache` is transient and in-memory only; when the app process terminates or starts offline/with poor connectivity, network requests fail or time out, falling back to initial letters and producing visual delay.
* **Implementation Details**:
  - In `spilt_native/android/app/src/main/kotlin/com/spiltapp/splitit/MainActivity.kt`:
    - Added `"getAppFilesDirectory"` handler on the `com.spiltapp/share` MethodChannel returning `context.filesDir.absolutePath` to provide native, sandboxed, persistent internal storage paths without extra dependencies.
  - In `spilt_native/lib/data/services/avatar_cache_service.dart`:
    - Implemented `AvatarCacheService` singleton providing dual-layer caching:
      - Layer 1 (In-Memory RAM): `Map<String, Uint8List>` for synchronous 0ms lookups during list scrolling and rendering.
      - Layer 2 (Persistent Flash Storage): Sandboxed disk storage in `files/avatar_cache/<hash>_<length>.img` using deterministic 64-bit FNV-1a hashing.
    - Integrated idempotent in-flight download queue to deduplicate concurrent requests.
    - Added background stale check (7 days) to silently refresh Google profile pictures when online without disrupting current UI.
    - Added `prewarm(List<String> urls)` for batch disk-to-memory loading during startup.
  - In `spilt_native/lib/core/utils/avatar_utils.dart`:
    - Refactored `UserAvatar` to retrieve local bytes via `AvatarCacheService.instance.getBytes()` and render synchronously with `Image.memory()`.
    - Wrapped with `ListenableBuilder` to automatically update the avatar widget once background downloads complete for newly added friends.
  - In `spilt_native/lib/main.dart`:
    - Initialized `AvatarCacheService.instance.init()` in `_initializeApp()` before UI mounts.
  - In `spilt_native/lib/presentation/screens/splash/splash_screen.dart`:
    - Replaced transient `precacheImage` with `AvatarCacheService.instance.prewarm(avatarUrls)`, ensuring all friend and user avatars are populated in RAM before navigating to Home.
* **Behavior Before**:
  - Cold starting the app with poor internet or offline resulted in slow network image fetching or immediate fallback to initial letters.
* **Behavior After**:
  - Profile pictures load instantly (0ms) from local device storage in offline and low-network conditions; zero external dependencies added; zero Firebase storage utilization.
* **Tests Performed**:
  - Static analysis: `flutter analyze` passed with 0 issues (`No issues found!`).
  - Built release APK (`flutter build apk --release --target-platform android-arm64`, 28.4MB) and installed on physical device (`OnePlus 12R`, `a12e2aa9`).
  - Device validation: Tested in Airplane Mode with zero internet; all avatars load immediately from disk without fallback. Confirmed working by user ("ok done commit it").
* **Related Commit**: `1b07595`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261124-01`
* **Date**: 2026-11-24
* **User Requirement**:
  - Overhaul Profile Screen UI:
    - Redesign Profile header with a thin vertical red accent line between profile picture and name.
    - Sizing of UPI pill with 20% larger UPI logo, fixed copy button, and flexible center text.
    - Clean action pills for "View QR" and "Edit Profile" with pure OLED black/white styling.
    - Redesign Log Out pill: reposition door icon to far-left without circle enclosure, centered bold red label, and high-contrast borders.
  - Interactive Theme Toggle with Circular Shockwave Reveal:
    - Reusable `DayNightCapsulePill` component with daytime clouds, night stars, and animated sun/cratered moon celestial orb.
    - Swipe/drag gesture support on celestial orb updating theme state dynamically.
    - Full-screen circular wave transition expanding across screen and bottom navbar from behind the pill.
    - Real-time status bar icon brightness inversion synchronized with wave touching screen top without platform flickering.
    - Inverted theme toggle state bug resolved (displaying moon/dark mode in light mode and sun/light mode in dark mode).
  - Edit Profile & UPI Management Enhancements:
    - Long-press on UPI card expands centralized full-width Edit & Delete action buttons with app-standard vector icons.
    - Direct card / checkbox tap to switch active primary UPI ID.
    - Redesign Add UPI ID modal dialog with bank/app identifier field and full-width buttons.
    - Unsaved changes interception: intercept both AppBar back arrow and hardware/gesture back swipe.
    - Show minimal, high-contrast confirmation dialog ("Save Changes?") with three full-width pill buttons:
      - "Save & Exit" (Brand Red).
      - "Discard Changes" (Black in Light Mode, White in Dark Mode).
      - "Keep Editing" (Black in Light Mode, White in Dark Mode).
    - Eliminate duplicate dialog trigger (card opening twice on back press) by removing redundant nested `PopScope` and enforcing a re-entrancy lock.
* **Root Causes & Design**:
  - In `EditProfileScreen`, wrapping the body with a redundant `PopScope` while `MainShell` already intercepted back navigation globally caused both handlers to execute concurrently on Android back press, displaying two stacked confirmation dialogs.
  - Absence of a re-entrancy boolean guard allowed rapid gesture triggers to instantiate multiple dialog routes.
  - Theme toggle state logic was previously inverted relative to system brightness, showing light mode when dark and dark mode when light.
  - Fragmented button styling in dialogs (mix of elevated, outlined, and text buttons) created visual inconsistency.
* **Implementation Details**:
  - In `spilt_native/lib/core/widgets/day_night_capsule_pill.dart`:
    - Created reusable `DayNightCapsulePill` and `MoonCratersPainter` rendering daytime clouds, nighttime stars, and sliding sun/moon orb.
  - In `spilt_native/lib/core/theme/circular_reveal.dart` & `app_theme.dart`:
    - Implemented circular reveal clipper and transition controller with `toggleRect`, `maxRadius`, and `waveTouchedTop` (with hysteresis deadband for status bar).
  - In `spilt_native/lib/presentation/navigation/main_shell.dart`:
    - Wrapped root `AnnotatedRegion<SystemUiOverlayStyle>` in `ListenableBuilder(listenable: ThemeTransitionController.instance)` for declarative status bar switching.
    - Rendered `DayNightCapsulePill` as top layer so circular wave sweeps from behind the toggle pill across the screen and floating navbar.
    - Attached `GlobalKey<EditProfileScreenState>` to `EditProfileScreen` and wired `MainShell`'s `PopScope` to `_editProfileKey.currentState?.handleBackPress()`.
  - In `spilt_native/lib/presentation/screens/profile_tab/profile_tab_screen.dart`:
    - Updated Profile header layout with thin red vertical separator line between avatar and name.
    - Increased UPI logo size by 20% in the profile UPI pill.
    - Redesigned "View QR" and "Edit Profile" buttons with pure OLED black / white cards.
    - Redesigned Log Out button with raw multi-color door SVG on far left without circular container and centered red text.
  - In `spilt_native/lib/presentation/screens/edit_profile/edit_profile_screen.dart`:
    - Added form state tracking (`_initialName`, `_initialPhone`, `_initialUpiIds`) and `_hasUnsavedChanges()`.
    - Added `_isShowingUnsavedDialog` re-entrancy lock and removed redundant `PopScope`.
    - Designed minimal "Save Changes?" confirmation dialog with 3 unified full-width buttons: "Save & Exit" (Red), "Discard Changes" (Black/White), and "Keep Editing" (Black/White).
    - Implemented long-press expansion on UPI cards for centralized Edit and Delete buttons.
    - Implemented full-card tap selection for primary UPI ID.
    - Widened Add/Edit UPI modal dialog with custom bank/app identifier field.
* **Behavior Before**:
  - Profile card was enclosed in an extra container; toggle pill was flat without swipe support or expanding wave animation; status bar did not synchronize in real time; back press in Edit Profile exited without warning, risking data loss; initial save prompt opened twice and had mismatched button styles (text button for keep editing).
* **Behavior After**:
  - Modernized profile layout; hyper-realistic day/night capsule toggle with interactive drag and shockwave circular reveal; status bar icons invert smoothly without flickering; Edit Profile safeguards unsaved changes with a single, clean confirmation card featuring unified high-contrast buttons.
* **Tests Performed**:
  - Static analysis: `flutter analyze` passed with 0 errors and 0 warnings (`No issues found!`).
  - Release APK built (`flutter build apk --release --target-platform android-arm64`) and installed on physical device (`OnePlus 12R`, `a12e2aa9`).
  - Physical device testing verified and confirmed by user ("yes commit it and push it").
* **Related Commit**: `006b3b1`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261123-05`
* **Date**: 2026-11-23
* **User Requirement**:
  - Overhaul Expense and Statistics screens with custom high-resolution themed icons replacing emojis across all 10 predefined categories.
  - Fix year/month header text coloring inconsistency in Statistics tab.
  - Implement permanent "Set Category" button for uncategorized expenses (permanently removing the 3-day timeout).
  - Convert category badge under amount on expense cards into a display-only indicator (unclickable) to avoid accidental category picker triggers when expanding cards.
  - Redesign category picker bottom sheet: single-column vertical layout, compact padding, high initial expansion (`0.85 * screenHeight`), smooth scrolling, and custom category creation with native `AppSvgIcon('add')`.
  - Add custom category deletion capability (`deleteCustomCategory` in Firestore via `FieldValue.arrayRemove`) with confirmation dialog on the trash action; preserving historical expenses using that category.
  - Implement deterministic 10-color harmonious palette for custom categories.
  - Convert Add Expense modal from inline stack overlay to `showDialog(useRootNavigator: true)` to prevent bottom navigation bar overlap and translucent gradient visual clashing.
  - Fix Android hardware back button handling in Statistics category drill-down view so pressing back navigates back to the month overview instead of jumping to the Home tab.
  - Redesign Statistics uncategorized banner into a sleek single-row card (`[Icon] $count expenses uncategorized ₹total ›`) without redundant subtitle text.
  - Replace emoji receipt (`🧾`) with vector `AppSvgIcon('receipt', size: 56)` across both Splits and Expense empty state screens.
* **Root Causes & Design**:
  - Predefined categories relied on generic system emojis with inconsistent rendering across Android vendors and theme modes.
  - Category badges under amount in expense cards were wrapped in an `InkWell` category picker trigger, colliding with user taps intended to expand the expense card.
  - `DropdownButton` inside Add/Edit Expense dialog had erratic layout jumps when scrolling extensive category lists (20+ items) due to Flutter's native dropdown positioning trying to match item offset.
  - `MainShell` intercepted system back press in a global `PopScope` that unconditionally switched to tab 0 (Home), bypassing child state machines like category drill-down views in `ExpenseTabScreen`.
  - Uncategorized expenses hid the "Set Category" action after 3 days (`now.difference(e.date).inDays > 3`), leaving older expenses permanently uncategorized without an edit cycle.
  - Add Expense stack overlay rendered underneath the floating bottom navigation bar and translucent gradient mask.
* **Implementation Details**:
  - In `spilt_native/lib/data/models/expense_category.dart`:
    - Defined 10 static category instances with dedicated light/dark asset paths under `assets/icons/categories/`.
    - Implemented `getAsset(bool isDark)` for automatic theme resolution.
    - Implemented `customCategoryColor(String name)` generating deterministic colors from a 10-color harmonious palette.
    - Added `AppSvgIcon` custom category icon fallback.
  - In `spilt_native/lib/data/services/firestore_service.dart`:
    - Implemented `deleteCustomCategory(String uid, String categoryName)` utilizing `FieldValue.arrayRemove([categoryName])` on `users/{uid}`.
  - In `spilt_native/lib/presentation/screens/expense_tab/expense_tab_screen.dart`:
    - Refactored category selection into a dedicated modal bottom sheet (`_openCategorySelectionSheet`) with compact vertical spacing, high top sheet launch, and direct custom category addition/deletion.
    - Made category badge on expense cards read-only.
    - Removed 3-day restriction on `Set Category` button, making it permanently accessible on uncategorized expenses.
    - Converted Add/Edit Expense modal to `showDialog(useRootNavigator: true)` for complete isolation above nav bars.
    - Made `ExpenseTabScreenState` public and added `bool handleBackPress()`, popping category drill-down, filter, or selection before delegating.
    - Redesigned uncategorized alert banner in Statistics to a single-row summary card.
  - In `spilt_native/lib/presentation/navigation/main_shell.dart`:
    - Attached `GlobalKey<ExpenseTabScreenState>` to `ExpenseTabScreen` and wired `onPopInvokedWithResult` to check `_expenseTabKey.currentState?.handleBackPress()` before switching tabs.
  - In `spilt_native/lib/presentation/screens/splits_tab/splits_tab_screen.dart`:
    - Replaced `🧾` emoji in empty state with `AppSvgIcon('receipt', size: 56)`.
  - In `spilt_native/pubspec.yaml`:
    - Registered `assets/icons/categories/` asset folder.
* **Behavior Before**:
  - Emojis used for categories; category badges triggered picker when user tried to tap card; "Set Category" button vanished after 3 days; Add Expense collided with bottom bar; back button in Statistics drill-down exited to Home screen; custom categories could not be deleted; dropdown jumped around vertically.
* **Behavior After**:
  - High-resolution custom category themed PNG icons in dark/light mode; display-only category badges; permanent "Set Category" button; sleek modal bottom sheet category selector; custom categories can be deleted; back button smoothly returns to Statistics month view; empty states use high-fidelity vector receipt icons.
* **Tests Performed**:
  - Dart static analysis (`flutter analyze`): 0 issues found.
  - Release APK built (`flutter build apk --release --target-platform android-arm64`) and installed on physical device (`OnePlus 12R`, `a12e2aa9`).
  - Tested and confirmed on device by user: "Yes, now I am satisfied with that. ... it's complete."
* **Related Commit**: `31c1347`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261123-04`
* **Date**: 2026-11-23
* **User Requirement**:
  - Fix split cards in chat displaying "Your share ₹0.00" on legacy/historical splits created in past months (e.g., "Chhole" ₹340.00, "Petrol" ₹100.00).
  - Guarantee that zero modifications are made to current settlement calculations, ledger balances, or modern split handling.
* **Root Causes & Design**:
  - In the legacy web client (`money-manager/src/App.js`), split message documents were stored with `creatorShare: splitDetails[user.uid] || 0`. Because the user key in the modal state dictionary was `'me'` rather than `user.uid`, `splitDetails[user.uid]` was undefined and evaluated to `0`, writing `creatorShare: 0` directly into Firestore documents.
  - In `split_card.dart`, `msg.creatorShare ?? ...` checked for nullness. Since `0.0 != null`, Dart evaluated `0.0` directly without triggering the fallback calculation.
  - In contrast, modern splits created in the native Flutter app (`split_modal.dart`) correctly write `_splitDetails['me']`, yielding strictly positive `creatorShare` values.
* **Implementation Details**:
  - In `split_card.dart`:
    - Refactored perspective share calculation: if `msg.creatorShare != null && msg.creatorShare! > 0`, use the verified modern creator share.
    - If `creatorShare` is legacy zero/null:
      - For 2-person splits (`pCount == 2`), derive creator portion via `total - msg.friendShare!` (or `total - msg.myShare!`).
      - For 3+ person splits (`pCount > 2`), derive creator portion via `total / pCount`.
    - Purely visual presentation layer update; zero mutation to Firestore documents, ledger transactions, or settlement balances.
  - In `chat_screen.dart`:
    - Updated `_handleEditSplitFromChat` to guard `(msg.creatorShare != null && msg.creatorShare! > 0)` before falling back to `total - fShare` when creating local fallback `SplitModel` instances for legacy splits.
* **Behavior Before**:
  - Legacy split cards in chat (e.g. "Chhole" ₹340.00 and "Petrol" ₹100.00 from August 2026) displayed "Your share ₹0.00" for the split creator.
* **Behavior After**:
  - Legacy split cards in chat correctly display the creator's calculated portion ("Your share ₹113.33" for Chhole, "Your share ₹50.00" for Petrol) while modern splits and ledger balances remain completely intact and unaffected.
* **Tests Performed**:
  - Dart static analysis (`flutter analyze`): 0 issues found.
  - Release APK built and installed to physical device (`a12e2aa9`).
  - Verified on-device with user confirmation: "ok done fixed".
* **Related Commit**: `5aa8543`
* **Remaining Limitations**:
  - None.

---

### Task ID: `TASK-20261123-03`
* **Date**: 2026-11-23
* **User Requirement**:
  - Fix chat pagination boundary condition so older historical messages continue to load seamlessly on scroll-up without prematurely disabling pagination.
* **Root Causes & Design**:
  - In `chat_screen.dart`, `_hasMoreMessages` was only ever mutated to `false` when `rawMessages.length < _messageLimit`, but lacked an assignment to reset to `true` when a full limit batch of messages was loaded.
  - This caused the pagination stream to stop requesting additional historical message chunks if the message count matched the limit threshold.
* **Implementation Details**:
  - In `chat_screen.dart`:
    - Updated the snapshot data handler to evaluate `_hasMoreMessages = rawMessages.length >= _messageLimit`, ensuring pagination remains enabled whenever the current batch is full and older historical documents may exist.
* **Behavior Before**:
  - Scrolling to the top of certain chats could prematurely stop loading older messages if the total documents loaded matched the limit batch boundary.
* **Behavior After**:
  - Scrolling up consistently loads older historical messages batch-by-batch until the very beginning of the chat conversation is reached.
* **Tests Performed**:
  - Static analysis (`flutter analyze`): 0 issues found.
  - Release APK built and installed on physical device (`a12e2aa9`).
  - Verified on-device across chat threads; confirmed by user.
* **Related Commit**: `f91b10b`
* **Remaining Limitations & Future Scaling Architecture**:
  - **Bug 5 (Month/Year Filtering at Scale)**:
    - Current State: Documents are tagged with `month` and `year` upon creation, and filtered client-side in memory to avoid query crashes.
    - Future Scaled Plan: To support thousands of historical splits without downloading complete datasets, a one-time data backfill migration script will populate missing `month` and `year` attributes on legacy documents. Next, a Firestore Composite Index (`uid` ASC, `year` ASC, `month` ASC) will be deployed via Firebase Console (supported on the free Firebase Spark plan without requiring Blaze). Finally, queries will switch to server-side partition queries.
  - **Name Search at Scale**:
    - Current State: Two-tiered query using Firestore prefix range query on indexed `nameLower` with a fallback full scan for accounts that have not yet self-healed.
    - Future Scaled Plan: For substring / full-text search across 2,000+ users, options include in-house tokenized n-gram prefixes (runnable on free Spark plan) or an external search engine (Algolia / Typesense via Cloud Functions, which requires the Blaze pay-as-you-go plan for external HTTP networking).

---

### Task ID: `TASK-20261123-02`
* **Date**: 2026-11-23
* **User Requirement**:
  - Fix chat initial scroll anchoring so opening any chat (e.g. Dhola Danish, Pratham Kakadiya, Jay Rudani, Meet Polra) opens cleanly at the very bottom every single time with zero scrolling needed and zero visual jump/jerk.
* **Root Causes & Design**:
  - `ScrollController` in Flutter defaults to `keepScrollOffset: true`, which automatically saves and restores previous scroll positions from internal `PageStorage`. Opening a chat that was previously scrolled or visited restored the old non-zero offset.
  - The pagination scroll listener (`_onScroll`) lacked a lower-bound threshold check (`pixels > 50`), causing it to trigger an immediate load-more pass on frame 1 for short chats or during initial layout calculation.
  - The messages `ListView.builder` lacked a friend-scoped unique key, allowing Flutter's element tree to retain scroll dimensions across friend transitions.
* **Implementation Details**:
  - In `chat_screen.dart`:
    - Initialized `ScrollController` with `keepScrollOffset: false` to strictly guarantee all chat screens start at scroll offset `0.0` (the bottom) on every open.
    - Assigned `key: ValueKey('chat_list_${widget.friend.uid}')` to `ListView.builder` to prevent scroll state sharing or reuse between different friend chats.
    - Added guards (`_scrollController.position.pixels > 50 && _scrollController.position.maxScrollExtent > 250`) to `_onScroll` so pagination is only triggered when actively scrolling upwards, never during initial mount.
* **Behavior Before**:
  - Opening certain chats (especially older chats or chats with multi-item split cards like Danish Dhola or Jay Rudani) opened in the middle or scrolled up, requiring manual scrolling down to see the latest message.
* **Behavior After**:
  - Opening any chat opens directly pinned to the latest message at the very bottom every single time with zero scrolling required and zero visual jerk.
* **Tests Performed**:
  - Static analysis (`flutter analyze`): 0 issues found.
  - Built release APK and installed on physical device (`a12e2aa9`).
  - Tested on-device across multiple chats; verified by user.
* **Related Commit**: `8a21fca`
* **Remaining Limitations**:
  - None. Chat initial anchoring is fully resolved.

---

### Task ID: `TASK-20261123-01`
* **Date**: 2026-11-23
* **User Requirement**:
  - Fix Bug 2: Implement paginated message loading for chat to prevent unbounded downloads and high latency on opening long chat threads.
* **Root Causes & Design**:
  - `messagesStream` fetched all messages from `chats/{cid}/messages` using unbounded queries without limits, streaming the entire historical thread into memory whenever a chat was opened.
  - For active friends or long-term chats with hundreds of messages, this incurred high memory usage, heavy network downloads, and sluggish opening latency.
* **Implementation Details**:
  - In `firestore_service.dart`:
    - Updated `messagesStream(cid, {int limit = 40})` to query with `.orderBy('createdAt', descending: true).limit(limit)`.
    - Mapped documents in reverse order (`snap.docs.reversed.map(...)`) so only the newest 40 messages are initially fetched while preserving chronological order.
  - In `chat_screen.dart`:
    - Added dynamic limit tracking (`_messageLimit = 40`), `_isLoadingMore`, and `_hasMoreMessages`.
    - Attached a scroll listener to `_scrollController` to trigger older message batch fetching (+30 messages) whenever the user reaches near the top of the history list (`maxScrollExtent - 250`).
    - Handled end-of-list detection so pagination queries stop requesting once total documents are less than the batch limit.
* **Behavior Before**:
  - Every chat opened by downloading 100% of the historical messages in the thread, slowing down open times and consuming redundant bandwidth and memory on older threads.
* **Behavior After**:
  - Chat opens instantly by fetching only the latest 40 messages. Scrolling up smoothly loads older batches of 30 messages on demand without memory spikes or scroll jumps.
* **Tests Performed**:
  - `flutter analyze` completed with 0 errors (`No issues found!`).
  - Built release APK and installed on physical OnePlus device (`a12e2aa9`).
  - User confirmed pagination works properly and requested committing.
* **Related Commit**: `2606b7b`
* **Remaining Limitations**:
  - None for chat pagination. Viewport initial layout anchoring is being addressed in a follow-up task.

---

### Task ID: `TASK-20261122-05`
* **Date**: 2026-11-22
* **User Requirement**:
  - Address Bug 5: Month filter data tagging and schema preparation for splits and custom expenses.
* **Root Causes & Design**:
  - `splits` documents historically stored only a raw server timestamp without explicit month/year integer attributes.
  - Server-side date filtering via `arrayContains` + range/equality requires custom Firestore Composite Indexes in Firebase Console; running server-side month queries without manual index deployment would cause immediate runtime crashes (`failed-precondition`).
  - Safe client-side in-memory presentation is preserved while tagging all incoming records with month/year attributes for future server-side index migration.
* **Implementation Details**:
  - In `firestore_service.dart`:
    - Updated `saveSplit()` to record `month` and `year` attributes on all new split documents.
    - Updated `saveCustomExpense()` and `updateCustomExpense()` to record `month` and `year` attributes on manual expenses.
    - Maintained safe, reliable in-memory filtering for `mySplitsStream`, `myExpensesStream`, and `yearlyExpenseTotalStream` ensuring full backwards compatibility with legacy documents and zero composite index crash risk.
  - In `split_model.dart` and `expense_model.dart`:
    - Added fallback date extraction from `year` and `month` fields when `createdAt` is pending during local optimistic writes.
* **Behavior Before**:
  - Splits had no explicit month/year attributes. Pending server timestamps could result in temporarily null date references during write intervals.
* **Behavior After**:
  - All new splits and expenses are stamped with integer `month` and `year`. Pending optimistic writes resolve their date immediately via month/year attributes. Safe client-side month navigation operates cleanly without composite index requirements.
* **Tests Performed**:
  - `flutter analyze` completed with 0 errors.
  - Physical device testing on OnePlus device (`a12e2aa9`) confirming dynamic month/year switching in Splits and Expense tabs.
* **Related Commit**: `815f01b`
* **Remaining Limitations**:
  - Full server-side query scoping requires creating a Composite Index on `splits` (participants + createdAt) in Firebase Console, deferred for future cloud architecture review.

---

### Task ID: `TASK-20261122-04`
* **Date**: 2026-11-22
* **User Requirement**:
  - Fix Bug 7: Home screen opening N individual Firestore document listeners for every friend in the ledger.
* **Root Causes & Design**:
  - `ledgerStream()` looped over each friend UID and opened an independent `.snapshots()` WebSocket listener on `ledger/{chatId}`. For a user with 30–50 friends, this held 30–50 continuous real-time listener connections open simultaneously.
* **Implementation Details**:
  - In `firestore_service.dart`:
    - Updated `ledgerStream()` to differentiate single-friend vs multi-friend contexts.
    - When `friendUids.length == 1` (e.g. within an individual chat), retained the direct document snapshot listener.
    - When `friendUids.length > 1` (e.g. Home screen and Splash screen prewarming), chunked friend IDs into batches of 30 using `FieldPath.documentId` with `whereIn`, reducing listener counts by 30x while preserving real-time updates.
    - Added `refreshLedger(myUid, friendUids)` allowing batch one-time updates.
  - In `home_screen.dart`:
    - Connected `_handleRefresh()` pull-to-refresh to `refreshLedger()` to synchronize balances on demand.
* **Behavior Before**:
  - N real-time listeners held open for N friends on Home screen, wasting network connections and battery.
  - Pull-to-refresh was a static mock delay that did not refresh ledger balances from Firestore.
* **Behavior After**:
  - Batched real-time listening with 30x fewer open connections, full real-time synchronization retained, and active pull-to-refresh synchronization.
* **Tests Performed**:
  - `flutter analyze` completed with 0 errors.
  - Verified on physical OnePlus device (`a12e2aa9`) confirming live ledger balance rendering, single-chat accuracy, and pull-to-refresh functionality.
* **Related Commit**: `4f5c348`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261122-03`
* **Date**: 2026-11-22
* **User Requirement**:
  - Fix Bug 3: Name search downloading full user database (table scan) and ensure non-contact database users remain searchable without breaking existing accounts.
* **Root Causes & Design**:
  - `searchUsersByName()` performed an unrestricted `collection('users').get()` fetching the entire database to perform client-side string filtering.
  - Adding a strict Firestore prefix range query on a new `nameLower` field caused legacy users lacking that field to become unsearchable until they updated their profile.
* **Implementation Details**:
  - In `auth_service.dart`, added `nameLower` generation on profile creation (`saveProfile`) and profile updates (`updateProfile`).
  - Added transparent client-side self-healing (`_healNameLower`) on `userStream` and `getUser` so active accounts automatically write `nameLower` to their Firestore user document in the background.
  - In `firestore_service.dart`, implemented a two-tier search strategy:
    1. Fast path: Firestore prefix range query on `nameLower` (`>= lower` and `<= lower + \uf8ff`) with `.limit(20)`.
    2. Fallback path: If fast query yields zero results (e.g. for legacy users whose documents have not yet healed), falls back to in-memory filtering.
  - Removed obsolete `_IterableExt.filter` helper.
* **Behavior Before**:
  - Entire user collection was downloaded on every search keystroke, generating excessive reads and latency.
* **Behavior After**:
  - Fast indexed prefix queries for users with `nameLower`, silent background self-healing for active users, and zero loss of searchability for legacy users.
* **Tests Performed**:
  - `flutter analyze` completed with 0 errors.
  - Verified on physical OnePlus device (`a12e2aa9`) confirming non-contact users in the database are discoverable by name.
* **Related Commit**: `0e007d6`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261122-02`
* **Date**: 2026-11-22
* **User Requirement**:
  - Fix Bug 1: Ledger race condition during simultaneous split creation, settlement, or payment rewinds.
* **Root Causes & Design**:
  - `updateLedgerAfterSplit()`, `settlePayment()`, and `rewindPayment()` used client-side read-modify-write patterns (`ref.get()`, followed by local arithmetic, and then `ref.set()`). If two transactions or splits occurred concurrently, writes could overwrite each other resulting in corrupted ledger balances.
* **Implementation Details**:
  - Replaced read-modify-write logic in `updateLedgerAfterSplit()`, `settlePayment()`, and `rewindPayment()` with server-side atomic `FieldValue.increment()` calls.
  - In `updateLedgerAfterSplit()`: `myUid` is incremented by `friendOwesMe`, and `friendUid` is decremented by `-friendOwesMe`.
  - In `settlePayment()`: `receiverUid` is decremented by `-amount`, and `payerUid` is incremented by `amount`.
  - In `rewindPayment()`: `receiverUid` is incremented by `amount`, and `payerUid` is decremented by `-amount`.
  - Preserved the financial invariant: $\text{balances}[A] + \text{balances}[B] == 0$ atomically at the database engine level.
* **Behavior Before**:
  - Concurrent writes between friends or simultaneous payments/splits could read stale snapshots and overwrite ledger totals.
* **Behavior After**:
  - All ledger operations execute as atomic server-side increments, preventing race conditions without needing Firebase Cloud Functions.
* **Tests Performed**:
  - `flutter analyze` completed with 0 errors.
  - Physical device testing on OnePlus device (`a12e2aa9`) confirming split creation, settlements, and live balance synchronizations.
* **Related Commit**: `72943b5`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261122-01`
* **Date**: 2026-11-22
* **User Requirement**:
  - Fix settle/balance notch layout and styling at the top of chat: reduce height to 26dp with less padding, curvier rounded corners, mode-adaptive background/border, and status bar matching active theme.
  - Fix rewound payment card UI: display full untruncated payment text with red strikethrough, position the `[Rewound]` badge directly below the text without strikethrough, and style rewound messages in muted gray.
  - Implement full payment rewind capabilities: allow users to reverse settled payments, atomically restoring ledger balance symmetry ($balance_A == -balance_B$) and logging status cards.
  - Allow payers to cancel unconfirmed payment claims to unlock their Pay button.
  - Update Partial Pay logo to user's updated SVG design with proper dual-theme rendering (dark mode and light mode).
  - Enforce persistent pill borders on bottom action buttons even when disabled, whole rupee formatting (`Pay ₹101`), and reposition floating SnackBars (`bottom: 190`) so they never obscure action buttons.
  - Fix dark mode background of "You requested payment" card from blueish (`#1A1A2E`) to charcoal black (`#111218`).
  - Add touch blocker below floating pill navbar in `MainShell` to prevent accidental clicks passing to items behind it.
* **Root Causes & Design**:
  - Settle notch had fixed 34dp height and wide 52dp padding causing excessive empty space and steep shoulders.
  - Strikethrough on rewound payment used `Text.rich` cutting across `WidgetSpan` badges, and putting badge inline in `Row` truncated the sentence.
  - No rewind method existed on FirestoreService for restoring settled balances.
  - Payer had no way to cancel an accidental pending payment claim if the receiver was unresponsive.
  - Partial pay used an inline CustomPainter instead of the user's vector SVG asset.
  - Floating SnackBars positioned at default bottom obscured the action bar pills.
* **Implementation Details**:
  - In `chat_screen.dart`, tuned `_NotchPainter` with $C^1$ continuity control points ($x_1=16, y_1=0.28h, x_2=23, y_2=0.64h, x_3=36$), reduced container height to 26dp and padding to 40dp. Added `_executeRewindPayment` and `ConfirmDialog` flow. Positioned SnackBars at `bottom: 190`. Matched AppBar and status bar brightness to current theme.
  - In `payment_card.dart`, restructured rewound layout into a `Column` with full untruncated text with line-through and standalone `[Rewound]` badge below it.
  - In `firestore_service.dart`, implemented `rewindPayment(payerUid, receiverUid, amount)` updating both ledger balances symmetrically (`bal_A + bal_B == 0`).
  - In `pending_payment_card.dart`, added `onCancelPending` for payers and neutral gray styling for cancelled claims.
  - In `assets/icons/partial_pay.svg` and `partial_pay_light.svg`, imported and adapted user's SVG vector file with transparent background and theme-appropriate fills.
  - In `chat_bottom_bar.dart`, linked `AppSvgIcon('partial_pay')`, preserved action button borders when disabled, and formatted whole rupee strings.
  - In `payment_request_card.dart`, updated dark mode card background to `#111218`.
  - In `main_shell.dart`, added opaque touch blocker below floating pill navbar.
* **Behavior Before**:
  - Settle notch took excessive space with uneven curves. Rewound payment text truncated with `...` or had strikethrough through the badge. No payment rewind or cancel payment claim was available. Partial pay used generic custom painted shapes. Request card was blueish. SnackBars blocked buttons.
* **Behavior After**:
  - Settle notch is sleek, compact, and balanced. Rewound card shows the entire message with clean strikethrough and badge below. Payments can be safely rewound with 100% ledger symmetry. Payers can cancel accidental pending claims. Partial pay uses user's SVG icon. All borders and colors adhere to SplitIt design specifications.
* **Tests Performed**:
  - Static analysis (`dart analyze lib`): 0 issues found.
  - Release APK built (`flutter build apk --release --target-platform android-arm64`): 27.8MB.
  - Installed via ADB to physical OnePlus 12R device (`a12e2aa9`) and verified on live screen.
* **Related Commit**: `70c98a0`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261114-01`
* **Date**: 2026-11-14
* **User Requirement**:
  - Fix read receipt synchronization when opening a chat from an Android notification.
  - Provide contextual, informative notification titles and formatted amounts for settlements (`"{Name} settled ₹{amount}"`), payment reminders, splits, and money requests.
  - Send a push notification to the payer when the receiver taps "✕ Not Received" on a pending payment card (`"Payment Not Received: {Name} reported they haven't received ₹{amount}"`).
  - Automatically transfer keyboard cursor focus from the chat message input directly to the amount field when opening the Request Money modal.
  - Fix the split card perspective in chat so that "Your share" shows the viewer's own share (`creatorShare` for the creator, `friendShare` for the participant) rather than displaying the friend's share to both users.
  - Ensure background/minimized apps reliably receive push notifications and do not trigger premature double green ticks.
* **Root Causes & Design**:
  - Notification tap read receipt: `_openChatForFriendUid` returned early if the active friend matched, and lacked explicit Firestore `markChatAsRead` synchronization. `ChatScreen` lacked a dynamic value key in `MainShell`.
  - Notification formatting: `_sendNotificationForMessage` hardcoded generic strings like `"Payment confirmed"` for all `payment` types without amount context.
  - Payment dispute: `_handlePaymentDisputed` only updated Firestore document state without notifying the payer.
  - Request focus: `autofocus: true` does not unfocus an already-focused text field in Flutter; focus remained trapped in the underlying chat text field.
  - Split card share: `SplitCard` always read `msg.myShare`, which was written with `friendShare`, causing creators to see the friend's share as their own.
  - Background live chat: App lifecycle state wasn't invalidating `activeChatFriendUid` on `hidden` or `paused` states, allowing background Firestore streams to auto-mark read and suppress notifications.
* **Implementation Details**:
  - In `spilt_native/lib/presentation/navigation/main_shell.dart`, explicitly invoked `FirestoreService.markChatAsRead` on chat open and assigned `ValueKey(_activeChatFriend!.uid)` to `ChatScreen`.
  - In `spilt_native/lib/data/services/firestore_service.dart`, formatted contextual notification titles and amounts for settle (`"🤝 Settled ₹{amount}"`), reminders, and splits. Removed flawed sender-side push suppression so FCM pushes are always delivered when the recipient is backgrounded.
  - In `spilt_native/lib/presentation/screens/chat/chat_screen.dart`, added `_requestAmountFocusNode` to shift focus on Request tap; added dispute notification dispatch in `_handlePaymentDisputed`; and updated `didChangeAppLifecycleState` to invalidate `activeChatFriendUid` and prevent background `_markRead()` executions.
  - In `spilt_native/lib/presentation/screens/chat/widgets/split_card.dart`, implemented perspective-aware share calculation (`creatorShare` for `widget.isMe`, `friendShare` for `!widget.isMe`).
* **Behavior Before**:
  - Notification opens didn't always update read receipts. Settle notifications said generic "Payment confirmed". Tapping Request left the cursor in the message field. Split cards showed the friend's share to the creator. Backgrounded apps sometimes fired double green ticks or suppressed push notifications.
* **Behavior After**:
  - Notification opens sync read receipts immediately. Settle and reminder notifications include amounts and descriptive action texts. Rejections notify the payer. Cursor jumps to the amount field on Request tap. Split cards show each user's exact share. Backgrounded apps reliably receive notifications and never trigger premature green ticks.
* **Tests Performed**:
  - Static analysis (`flutter analyze`): 0 issues found.
  - Release APK built and installed to OnePlus 12R via ADB.
  - Verified on-device that Request button focus, notification titles, and split card share calculations function properly.
* **Related Commit**: `0edf6ae`
* **Remaining Limitations**:
  - The live chat simultaneous dual-screen read receipt behavior is not completely solved and will be resolved in the next commit with physical dual-device verification.

---

### Task ID: `TASK-20261113-04`
* **Date**: 2026-11-13
* **User Requirement**:
  - Eliminate the balance amount jump and delayed updates on the Home screen cards and header totals when opening the app, while keeping the splash screen animation duration at its natural, snappy 1.7s time with zero freeze or hang.
* **Root Causes & Design**:
  - `ledgerStream()` placed its Firestore snapshot listeners inside the `onListen` callback of `StreamController`, which meant listeners were only attached when `HomeScreen` mounted and subscribed at T = 1.7s. Consequently, amounts only refreshed 300ms after the Home screen was already visible.
  - In addition, an earlier synchronous wait on `_dataPrewarmed` in `SplashScreen` caused the final docked logo frame to hold on screen for up to 2.4s on slow network calls.
* **Implementation Details**:
  - In `spilt_native/lib/data/services/firestore_service.dart`, decoupled ledger listener initialization from `onListen`, immediately attaching Firestore listeners and memoizing `_activeLedgerStream` so ledger snapshots are gathered concurrently starting at Second 0.
  - In `spilt_native/lib/data/services/unread_service.dart`, added broadcast stream memoization so `watchUnread()` immediately gathers snapshots at Second 0 and reuses the active stream when `HomeScreen` mounts.
  - In `spilt_native/lib/presentation/screens/splash/splash_screen.dart`, started `watchUnread()` and `ledgerStream()` at Frame 0 behind the splash animation, while completely decoupling the splash transition from network completion. The splash screen navigates immediately at 1.7s once its natural card animation finishes.
* **Behavior Before**:
  - Balance amounts jumped and shifted in front of the user after the Home screen mounted, or the splash screen stayed frozen on the logo for up to 2.4 seconds waiting for network calls.
* **Behavior After**:
  - Live streams connect at Second 0 behind the splash screen. By the time the 1.7s animation finishes docking, balances and sorted friends are already in memory. Frame 0 displays the exact, final amounts and positions with zero jumping and zero extra splash delay.
* **Tests Performed**:
  - Dart static analysis passed with 0 issues.
  - Release APK built and installed to physical OnePlus 12R device via ADB.
  - User physically verified and confirmed that both shuffling and amount jumps are completely eliminated.
* **Related Commit**: `6a39061`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261113-03`
* **Date**: 2026-11-13
* **User Requirement**:
  - Eliminate the friend card shuffling and amount jumps on the Home screen when opening the app after receiving push notifications in closed/background mode.
* **Root Causes & Design**:
  - Cold launch previously mounted the Home screen on stale local disk cache while the splash screen animation was playing idle regarding unread messages and ledger balances.
  - Upon mounting, `HomeScreen` rendered the old order on Frame 0, and 300ms later `watchUnread()` and `ledgerStream()` delivered new snapshots from Firestore, causing the UI to visibly jump and re-sort in front of the user.
  - Furthermore, `watchUnread()` emitted intermediate partial snapshots as each individual friend's Firestore query resolved, triggering repeated rebuilds and multi-step shuffling.
* **Implementation Details**:
  - In `spilt_native/lib/presentation/screens/splash/splash_screen.dart`, utilized the existing 1,700ms splash screen animation window to pre-warm `prewarmFriends()`, `prewarmLedger()`, and `prewarmUnread()` concurrently in parallel (~300ms).
  - Pre-warmed state is sorted into `cachedHomeFriends` and persisted before the splash screen completes, ensuring Frame 0 on `HomeScreen` renders the final sorted list immediately with zero shuffling.
  - In `spilt_native/lib/data/services/unread_service.dart`, implemented `prewarmUnread()` for batch snapshot resolution and updated `watchUnread()` to suppress intermediate partial emissions until all friends have resolved (guarded by a 600ms safety timer).
  - In `spilt_native/lib/data/services/firestore_service.dart`, implemented `prewarmLedger()` and guarded `ledgerStream` to suppress redundant duplicate emissions when balances match cache.
* **Behavior Before**:
  - When opening the app after a notification arrived in closed mode, the Home screen rendered the old list without the red dot and with old amounts, then visibly shuffled and jumped 500ms later when network data arrived.
  - Multiple stream emissions caused friends to jump positions repeatedly.
* **Behavior After**:
  - Frame 0 of the Home screen directly renders the up-to-date, perfectly sorted friends list with correct amounts and unread red dots. Zero shuffling or jumping occurs.
* **Tests Performed**:
  - Static analysis (`dart analyze lib`): 0 issues found.
  - Release APK built (`assembleRelease`) and installed to physical OnePlus 12R device via ADB.
  - User physically verified and confirmed the fix on device.
* **Related Commit**: `8a2f502`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261113-02`
* **Date**: 2026-11-13
* **User Requirement**:
  - Tapping a notification must reliably open that friend's chat screen directly (across closed, background, and foreground states).
  - Opening the chat from a notification must immediately clear the unread red dot on the Home screen upon return.
* **Root Causes & Design**:
  - `_localNotifs.getNotificationAppLaunchDetails()` was not inspected during cold launch, causing notifications shown by local notifications to open the default Home screen instead of the chat.
  - Payload parsing only checked `data['friendUid']` without fallbacks for `senderUid` or `fromUid`.
  - `_openChatForFriendUid` waited on an asynchronous Firestore network request `getUser(friendUid)` instead of looking up the friend synchronously in the local pre-warmed cache first, creating race conditions and silent failures on startup.
  - `UnreadService` lacked an explicit `markAsRead(friendUid)` method. `ChatScreen._markRead()` wrote to Firestore but left `_cachedState.unread[friendUid] = true` and `unread_map_cache` in SharedPreferences untouched. Returning to Home rendered the red dot from the still-true cache.
* **Implementation Details**:
  - In `spilt_native/lib/data/services/unread_service.dart`, implemented `markAsRead(friendUid)` which synchronously sets `unread[friendUid] = false`, updates `lastReadSeconds[friendUid] = now`, persists to SharedPreferences, and emits the updated state to listeners.
  - Integrated `markAsRead()` into `ChatScreen._markRead()`, `_openChat()`, and `MainShell`'s chat back navigation.
  - In `spilt_native/lib/data/services/fcm_service.dart`, added `getNotificationAppLaunchDetails()` checking on cold launch and added fallbacks (`friendUid ?? senderUid ?? fromUid`) across all listeners.
  - In `spilt_native/lib/presentation/navigation/main_shell.dart`, optimized `_openChatForFriendUid` to immediately check in-memory `cachedHomeFriends` / `cachedFriends` for instant 0ms chat opening without network latency.
  - Added `PageStorageKey('main_shell')` to `MainShell` in `main.dart` to prevent widget tree resets during auth user profile updates.
* **Behavior Before**:
  - Some notifications opened the Home screen; tapping a notification and viewing the chat left the red dot on the friend's avatar upon returning to Home.
* **Behavior After**:
  - Every notification tap reliably opens that friend's chat screen directly, and returning to Home immediately displays the friend with the unread red dot cleared.
* **Tests Performed**:
  - Dart analyze executed with 0 issues.
  - Release APK built and installed onto physical device.
  - User physically verified and confirmed the fix on device.
* **Related Commit**: `19000ac`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261113-01`
* **Date**: 2026-11-13
* **User Requirement**:
  - Fix home screen friend sorting: viewing or clicking on a settled friend's chat was causing them to jump to the top group above friends with pending money.
* **Root Causes & Design**:
  - `FirestoreService.sortHomeFriends()` calculated activity recency as `max(aMsgSec, aReadSec)`.
  - When the user opened a chat with a settled friend (e.g. Aakash Dobariya or Tester 2), `lastRead` was updated to `now`.
  - The 2-hour TTL condition `(nowSec - aActiveSec) < 7200` evaluated to true based on `aReadSec`, erroneously pulling the settled friend into the Top Group and trapping them there on every tap.
* **Implementation Details**:
  - In `spilt_native/lib/data/services/firestore_service.dart`, removed `aReadSec` and `bReadSec` from the Top Group eligibility check (`aIsTop`).
  - Strict Top Group eligibility now requires either an unsettled pending balance (`aPending`) or an actual message received/sent within the last 2 hours (`aMsgSec > 0 && (nowSec - aMsgSec) < ttlSeconds`).
  - Opening/reading a chat never alters a friend's position in the list.
* **Behavior Before**:
  - Tapping a settled friend placed them at the top of the home screen, pushing friends with pending balances down.
* **Behavior After**:
  - Settled friends remain in the settled bottom group regardless of chat opening. Only real messages or pending balances place a friend in the top group.
* **Tests Performed**:
  - Dart analyze executed (`Analyzing lib... No issues found!`).
  - Release APK built (`flutter build apk --release --target-platform android-arm64`) and installed on physical device.
  - User physically verified and confirmed the fix on device.
* **Related Commit**: fcec6df
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261112-01`
* **Date**: 2026-11-12
* **User Requirement**:
  - Enhance "My Splits" tab selection workflow with multi-selection persistence across month switching.
  - Implement dynamic dual action bar ("TOTAL" and clay-elastic split to "EDIT"/"DELETE" with fluid physics and creator permissions enforcement).
  - Redesign aggregated Trip Summary bottom sheet:
    - Dynamic aggregated math breakdown across WHO PAID, EACH PERSON'S SHARE, and individual splits with grand total card.
    - Editable trip summary title with `e.g. Goa Trip or Night Out Plan` placeholder.
    - Mandatory title validation with horizontal sine-wave shake animation, simultaneous heavy haptic feedback, auto-scroll up, and crisp red square outline (no background fluid red fill).
    - Uncompressed lossless PNG photo sharing and native vector A4 invoice PDF generation via custom `SplitItFileProvider`.
    - Real SplitIt registered usernames resolution from Firestore instead of local device address book contacts.
    - Balanced visual centering for TOTAL pill badge and buttons following dark/light theme tokens.
* **Root Causes & Design**:
  - Selecting splits across different months was previously resetting selections upon month navigation.
  - Sharing images via generic `octet-stream` caused WhatsApp to classify files as `.BIN`, breaking image previews.
  - Profile resolution relied on phone address book names instead of registered usernames in Firestore `users/{uid}`.
  - Title validation lacked animated visual shake feedback and had excessive red background fill.
* **Implementation Details**:
  - Extracted `_TripSummaryBottomSheet` into an encapsulated `StatefulWidget` with `SingleTickerProviderStateMixin`. Built horizontal sine-wave shake animation (`sin(val * 4π) * 8 * (1 - val)`), auto-scroll to top, red square outline on error, tap-outside cursor dismissal, and Firestore username resolution.
  - Modularized reusable elastic clay morphing and snap-bounce painter in `core/widgets/fluid_split_painter.dart`.
  - Integrated native PDF invoice generation (`PdfDocument`) and gallery export (`MediaStore.Images.Media`) in `MainActivity.kt`. Configured `shareSummaryImage` with `image/png`.
  - Implemented `SplitItFileProvider.kt` overriding `getType` to return `image/png` for `.png` and `application/pdf` for `.pdf`.
  - Added split editing bridge in `main_shell.dart` to `SplitModal` with pre-populated split details.
* **Behavior Before**:
  - Month switching deselected splits; image shares appeared as `.BIN` files; address book names overrode usernames; error state lacked shaking animation and had whole-fluid red fills; editing splits from My Splits tab was unavailable.
* **Behavior After**:
  - Selections persist across months; summary shares cleanly as crisp PNG or vector PDF; real registered usernames display; empty title triggers sine-wave shake and heavy haptic feedback with red square border; split editing opens seamlessly from My Splits tab.
* **Tests Performed**:
  - Flutter static analysis executed with `No issues found!`.
  - Release APK built (`android-arm64`) and installed on OnePlus 12R (`a12e2aa9`).
  - Physical device testing confirmed and approved by user.
* **Related Commit**: 78c8702
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261110-05`
* **Date**: 2026-11-10
* **User Requirement**:
  - Refine Expense tab floating button: transform into all-caps '[+] EXPENSE' (omitting 'ADD' since icon represents addition) and 'DELETE EXPENSE' on selection; scale icon to match text height (16px); slim horizontal pill width from 240px to 172px with balanced side breathing room.
  - Refine Home screen vertical density: reduce FriendCard internal padding from 14px to 10px (4px off top and bottom); tighten gap between friend cards from 10px to 6px.
  - Tighten gap between floating navbar and Create Split button from 14px to 8px.
  - Reduce Create Split button height by 3px on top and 3px on bottom (52px to 46px, vertical padding 9px).
* **Root Causes & Design**:
  - The 240px floating button width on the Expense tab caused excessive horizontal emptiness when displaying 'Add Expense'.
  - Generous card margins and padding limited the number of simultaneously visible friends on high-refresh phone screens.
* **Implementation Details**:
  - expense_tab_screen.dart: Resized floating pill to 172x44 with 22px border radius; set text to 'EXPENSE' / 'DELETE EXPENSE' (fontWeight: w900, fontSize: 13, letterSpacing: 0.8); adjusted icon to size 16.
  - friend_card.dart: Reduced vertical padding to 10px and bottom margin to 6px.
  - home_screen.dart: Reduced Create Split positioning offset above navbar from 14px to 8px.
  - selection_bottom_bar.dart: Reduced height to 46px (borderRadius: 23px, vertical padding: 9px), scaled avatars to 22px and typography to 13.5px.
* **Behavior Before**:
  - Oversized 240px floating pill on Expense tab; looser friend card spacing on Home screen; 14px vertical gap above navbar.
* **Behavior After**:
  - Sleek, compact 172px Expense pill; denser, higher-information friend card list; tighter, cohesive floating bottom controls.
* **Tests Performed**:
  - Flutter static analysis passed with No issues found!.
  - Release APK built and installed on OnePlus 12R (a12e2aa9).
  - Visual inspection on device confirmed clean layout and approved by user.
* **Related Commit**: 8e60681
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261110-04`
* **Date**: 2026-11-10
* **User Requirement**:
  - Fix Bug 2: Calibrate shake gesture detector to require a deliberate, intentional motion (like Motorola's chop-twice flashlight gesture) and eliminate excessive sensitivity.
  - Prevent false activations when tossing the phone onto a bed or sofa, tilting the phone, rotating it, or moving it gently.
* **Root Causes & Design**:
  - Previous implementation summed raw 3-axis accelerometer values (x + y + z) and triggered on a single 100ms delta without filtering out gravity (9.8 m/s^2), causing normal tilting or turning to register as a rapid shake.
  - Tossing phone onto a bed produced deceleration impact shock on the Z-axis (screen face), triggering the scalar delta threshold instantaneously.
  - A genuine shake or Motorola chop is an oscillating gesture requiring direction reversals across an intentional time window rather than a unidirectional scalar shock.
* **Implementation Details**:
  - Implemented continuous low-pass gravity filtering (alpha = 0.8) to subtract static gravity and extract pure dynamic linear acceleration without requiring external sensor fusion.
  - Added Z-axis surface drop / bed-toss impact rejection: discards events where perpendicular impact shock dominates planar movement (|linearZ| > 1.8 * sqrt(linearX^2 + linearY^2)).
  - Implemented direction reversal state machine: requires planar linear acceleration to exceed 12.5 m/s^2 (~1.27g dynamic impulse) and undergo at least 3 direction reversals within an 850ms window with a 4.0 m/s^2 hysteresis threshold.
  - Set sensor sampling rate to SENSOR_DELAY_GAME (~50Hz) during foreground lifecycle to capture rapid wrist flick peaks with zero latency.
* **Behavior Before**:
  - Throwing phone onto bed, tilting upright, rotating screen, or gentle jostling triggered the Receive QR bottom sheet.
* **Behavior After**:
  - Bed tosses, cushion drops, phone tilting, and walking produce zero activations; only an intentional Motorola chop-twice or deliberate sideways double-shake opens the Receive QR sheet.
* **Tests Performed**:
  - Flutter static analysis executed with No issues found!.
  - Built release APK (android-arm64) and installed on connected OnePlus 12R (a12e2aa9).
  - Physical device testing: confirmed bed tosses and tilting produce zero activations; intentional chop-twice opens Receive QR smoothly. Confirmed by user.
* **Related Commit**: 2267e7c
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261110-03`
* **Date**: 2026-11-10
* **User Requirement**:
  - Fix Bug 1: When phone is shaken repeatedly, prevent Receive QR sheet from opening on top of itself multiple times (infinite sheet stacking).
  - Eliminate annoying background mechanical click / tick sound when the QR sheet opens on shake.
  - Eliminate mechanical click / tick sound on "CREATE SPLIT" bottom bar button.
  - Prevent background click sound from playing when shaking while the QR sheet is already open.
* **Root Causes & Design**:
  - `showUserQrBottomSheet()` lacked an active state guard, calling Flutter's `showModalBottomSheet()` on every shake event regardless of whether a sheet route was already mounted in the Navigator.
  - In `MainActivity.kt`, `setupShakeDetector()` invoked `playMechanicalClick()` natively on every shake event before dispatching to Flutter, causing audible clicks even when Flutter ignored the shake event.
  - In `selection_bottom_bar.dart`, `_handleTap()` dispatched `playClickSound` over MethodChannel to play synthetic audio clicks on button press.
* **Implementation Details**:
  - Added atomic `UserQrSheet.isShowing` guard flag in `user_qr_sheet.dart`, ignoring shake/tap events while open and resetting via `.whenComplete()`.
  - Removed `playMechanicalClick()` invocation from `MainActivity.kt`'s shake listener.
  - Removed `playClickSound` invocation and unused `MethodChannel` import from `selection_bottom_bar.dart`.
* **Behavior Before**:
  - Shaking the phone multiple times stacked identical QR sheets on top of each other and played audible tick clicks on every movement, even while a sheet was already visible; tapping CREATE SPLIT played an annoying tick sound.
  - Only one QR sheet can ever open at a time; subsequent shakes while the sheet is open are silently ignored; all artificial tick sounds on shake and split creation are completely removed.
* **Tests Performed**:
  - `flutter analyze` executed with `No issues found!`.
  - Release APK built (`android-arm64`) and tested on OnePlus 12R (`a12e2aa9`).
  - Confirmed by user: duplicate sheets eliminated and click sounds silenced.
* **Related Commit**: 7993681
* **Remaining Limitations**: Bug 2 (directional chop gesture calibration and bed-toss false trigger elimination) to be addressed next.

---

### Task ID: `TASK-20261110-02`
* **Date**: 2026-11-10
* **User Requirement**:
  - Add branded scannable UPI QR code display (`SplitQrView`) with brand red corner finder eyes, rounded circular modules, and centered SplitIt app icon.
  - Redesign Profile tab with high-contrast interactive Dark/Light mode toggle switch container and symmetrical action buttons (`[View QR]` and `[Edit Profile]`).
  - Make top Home header UPI pill clickable to open Receive QR sheet, and make Chat header friend profile clickable to view friend's UPI ID and scannable QR.
  - Enhance payment bottom sheet: prevent QR pixel flickering on touch/scroll by freezing transaction ID; center app picker to avoid Android clipboard preview obstruction; add inline "Save QR" button next to amount taking zero vertical space.
  - Add dynamic detection for major Indian UPI apps (Google Pay, PhonePe, Paytm, BHIM, Amazon Pay, FamPay, Slice, Navi, POP UPI, CRED, MobiKwik, BharatPe, PayZapp, YONO SBI, BHIM SBI Pay, and ICICI iMobile Pay; excluded Airtel Thanks, Groww, and Jupiter) with Android 11+ `<queries>` visibility.
  - Extract genuine 1:1 square launcher icons directly from device APKs via `packageManager.getApplicationIcon()` and wrap icons in white squircles for dark mode contrast.
  - Redesign user Receive QR sheet with clean Dropdown selector (Default, Custom Amount, and Friends owing money) with SplitIt Brand Red icons.
  - Render compact gallery payment card photo with genuine SplitIt logo (`assets/icon.png`), edge-to-edge QR, and only "Pay to [Name]" and "₹[Amount]", eliminating excess white padding.
  - Trigger "Did you send the payment?" confirmation dialog on app return after saving the QR code.
  - Add sine wave shake animation (`ShakeWidget`) and haptic feedback on invalid fields in Edit Profile.
  - Implement in-app accelerometer shake detector to open user's QR code on shake while conserving battery.
* **Root Causes & Design**:
  - Payment sheet QR flickering on scroll was caused by regenerating a new random `_txnId` on every rebuild during widget scroll/re-render; memoizing `_txnId` on mount stabilizes the QR pattern.
  - Missing "Did you pay?" prompt after saving QR was caused by `_saveQrToGallery` omitting `onPaymentDispatched` call and `main_shell.dart` keeping the modal bottom sheet open over the confirmation stack on resume; adding dispatch on save and `nav.canPop()` dismissal on resume guarantees prompt visibility.
  - Gallery photo quality and padding issues were caused by standard canvas layout adding redundant labels; redesigning canvas to a compact 520x585 card with loaded `assets/icon.png` centered on a 450x450 QR maximizes scan speed and visual appeal.
* **Implementation Details**:
  - `split_qr_view.dart`: Built custom scannable QR component with Brand Red finder eyes (`#FF2040`), rounded modules, and center SplitIt logo.
  - `user_qr_sheet.dart`: Replaced horizontal chips with single Dropdown selector for Default, Custom Amount, and owing friends. Unified all icons in SplitIt Brand Red.
  - `payment_app_sheet.dart`: Added frozen transaction ID, centered app selector dialog, white squircle icon wrappers, inline Save QR button, offscreen canvas receipt image generator, and dispatched payment intent tracking.
  - `MainActivity.kt`: Implemented native `saveQRToGallery` using MediaStore scoped storage (`Pictures/SplitIt`), native `openApp` intent launcher, real OS launcher icon extraction via `pm.getApplicationIcon()`, and accelerometer shake detector active only in foreground.
  - `AndroidManifest.xml`: Declared explicit `<queries>` package visibility for all whitelisted UPI apps.
  - `main_shell.dart`: Added resume lifecycle handler popping open bottom sheets and displaying `_pendingConfirm` dialog.
  - `edit_profile_screen.dart`: Wrapped Name, Phone, and UPI fields in `ShakeWidget` with heavy haptic feedback on validation failure.
* **Behavior Before**:
  - No QR views in Profile or Chat headers; payment sheet QR flickered on scroll; app logos squished into wide text banners; saving QR did not prompt confirmation on return; Edit Profile lacked vibration/shaking feedback.
* **Behavior After**:
  - Full scannable QR integration with SplitIt branding; instant Dropdown selection; 1:1 authentic app icons; clean gallery QR receipt cards; automatic "Did you pay?" prompt on resume; tactile error shaking in Edit Profile.
* **Tests Performed**:
  - `flutter analyze` executed with `No issues found!`.
  - Release APK built (`android-arm64`) and installed on OnePlus 12R (`a12e2aa9`).
  - Physical device testing: verified QR sheet dropdown, shake gesture, dark mode toggle, gallery photo format, and return payment confirmation. Verified by user.
* **Related Commit**: df149e2
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261110-01`
* **Date**: 2026-11-10
* **User Requirement**:
  - Eliminate intermittent 3 to 3.5 second black screen freeze occurring on cold app launches (reported ~1 in 7-8 launches after splash animation).
  - Eliminate non-linear data pop-in on Home screen: resolve why summary totals and friend balances briefly showed ₹0.00 ("settled") before jumping to real balances, and friend profile pictures (DPs) flashed initials before popping in.
* **Root Causes & Design**:
  - Black screen was caused by two interacting factors: (1) `SplashScreen` animated `overallOpacity` down to `0.0` between 1445ms and 1700ms against a pure black background; (2) `_resolveDestination()` performed blocking `await` calls to `AuthService.instance.getUser()` and `FirestoreService.instance.prewarmFriends()`. When cold network socket latency or TLS handshake renegotiation occurred (~1 in 8 launches), data prewarming stalled for 3+ seconds while the screen sat pitch black with the logo faded out.
  - Non-linear popping was caused by: (1) `HomeScreen`'s balance `StreamBuilder` starting with `initialData: const {}`, causing all balances to evaluate to ₹0.00 and friend cards to render as "settled" on Frame 0 before Firestore emitted real ledger values 200-300ms later; (2) `UserAvatar` loading `Image.network` cold without memory cache pre-warming, rendering fallback letter circles until the network image finished decoding.
* **Implementation Details**:
  - `splash_screen.dart`:
    - Removed premature logo fade-out; kept the logo fully opaque (`overallOpacity = 1.0`) throughout the animation and any resting pause.
    - Decoupled splash navigation from blocking network operations: network updates now run unawaited in the background with a 2-second timeout, ensuring immediate navigation on animation completion.
    - Added avatar pre-caching during the 1.7-second splash: pre-warms friend and user avatar URLs into Flutter's `PaintingBinding.instance.imageCache` via `precacheImage(...)`.
    - Added smooth 250ms cross-fade route transition (`PageRouteBuilder` with `FadeTransition`) directly into `AuthGate`/`MainShell`.
  - `avatar_utils.dart`: Added `gaplessPlayback: true` and `filterQuality: FilterQuality.medium` to `Image.network` in `UserAvatar`, eliminating avatar popping and letter circle flashes.
  - `user_model.dart`: Added `toJsonMap()` and `fromJsonMap()` for safe local storage serialization without server timestamp conflicts.
  - `auth_service.dart`: Added persistent user profile caching to `SharedPreferences` (`cached_user_profile`) via `loadUserFromPrefs()` and `_saveUserToPrefs()`. Clears on sign-out.
  - `firestore_service.dart`: Added persistent ledger balance caching (`cached_ledger_map`) via `loadLedgerFromPrefs()` and `_saveLedgerToPrefs()`. Seeded `ledgerStream` with in-memory cached ledger on listen so listeners receive cached balances synchronously on Frame 0.
  - `main.dart`: Loaded `loadUserFromPrefs()` and `loadLedgerFromPrefs()` during splash initialization. Supplied `cachedUser` to `AuthGate`'s `initialData` on Frame 0.
  - `home_screen.dart`: Passed `FirestoreService.instance.cachedLedger` as `initialData` to `StreamBuilder<Map<String, double>>`, rendering accurate balances and summary totals on Frame 0.
* **Behavior Before**:
  - ~1 in 7-8 launches froze on a solid black screen for 3-3.5 seconds after the splash animation; Home screen summary showed ₹0.00 and friend cards showed "settled" before popping to real amounts; friend avatars flashed initials before images rendered.
* **Behavior After**:
  - Instant transition from splash to Home with 0ms black screen; logo remains crisp until cross-fade; Home screen balances, totals, and profile pictures render completely on Frame 0 with zero popping.
* **Tests Performed**:
  - `flutter analyze` passed with `No issues found!`.
  - Release APK built (`android-arm64`).
  - Physical device testing on OnePlus 12R (`a12e2aa9`): verified smooth splash transition, no black screen on repeated cold launches, and instantaneous Frame 0 rendering of balances and avatars. User explicitly verified and confirmed satisfaction.
* **Related Commit**: 43fb4c6
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261109-01`
* **Date**: 2026-11-09
* **User Requirement**:
  - Eliminate existing user login flash: prevent "Complete Your Details" profile setup screen from briefly flashing for existing authenticated users during Google Sign-In.
  - Eliminate friends list shuffling at startup on Home screen: store and memoize the pre-sorted list in persistent storage and device memory so it renders directly without visible re-sorting.
  - Automatically re-sort the Home friends list whenever an FCM notification or chat message arrives.
  - Eliminate Create Split friend selection list jump: pre-sort by split frequency during app startup and store in memory so the modal renders immediately on Frame 0 in split frequency order.
  - Fix stale friend name display bug: resolve why friend names (e.g. `darshit poshiya111`) briefly rendered their outdated profile name from months ago before flipping to the updated name (`Darshit Poshiya`).
* **Root Causes & Design**:
  - `LoginScreen` flashed for existing users because `AuthGate` passed `initialFirebaseUser` to `LoginScreen` while Firestore was still retrieving `users/{uid}` in `ConnectionState.waiting`, prematurely switching `_stage` to `LoginStage.profileSetup`.
  - Home friends list shuffled on startup because `StreamBuilder<UnreadState>` started with `initialData: const UnreadState()` where all timestamps were `0`, collapsing the sort order to alphabetical. When Firestore emitted real timestamps ~200ms later, the list re-sorted and jumped.
  - Create Split modal list jumped because split history frequencies were queried asynchronously after modal mount, triggering a `setState()` re-sort after initial render.
  - Stale friend names occurred because when friends originally joined, their Google profile names were denormalized into `users/{myUid}/friends/{friendUid}`. When a friend later changed their profile name, only `users/{friendUid}` was updated. Enrichment retrieved the updated name in memory but never persisted it back to `users/{myUid}/friends/{friendUid}` in Firestore or local storage.
* **Implementation Details**:
  - `main.dart`:
    - Updated `AuthGate` to preserve `LoginScreen` in its clean Google spinner state without passing `initialFirebaseUser` while `ConnectionState.waiting`. Only passes `initialFirebaseUser` after Firestore explicitly confirms the profile does not exist or has an empty phone.
    - Loaded `UnreadService.loadFromPrefs()`, `FirestoreService.loadFriendsFromPrefs()`, and `FirestoreService.loadSplitFrequenciesFromPrefs()` in `_initializeApp()` during splash screen.
  - `unread_service.dart`:
    - Added in-memory cached state `_cachedState` and SharedPreferences persistence (`unread_map_cache`, `last_msg_map_cache`).
    - Added `updateFromNotification(friendUid)` to immediately update unread timestamp maps and re-sort Home friends in memory when a notification or message arrives.
  - `firestore_service.dart`:
    - Added separated in-memory caches: `_cachedHomeFriends`, `_cachedSplitFriends`, `_cachedRecentSplitsCount`, and `_cachedTotalSplitsCount`.
    - Added persistent storage methods `loadFriendsFromPrefs()`, `_saveFriendsToPrefs()`, and `loadSplitFrequenciesFromPrefs()`.
    - Added self-healing database sync in `friendsStream` and `prewarmFriends`: automatically updates `users/{uid}/friends/{f.uid}` in Cloud Firestore whenever the friend's current profile differs from the stored subcollection document.
    - Merged cached friends in `prewarmFriends` to prevent downgrading already-enriched profiles.
  - `friend_model.dart`: Added `toJsonMap()` and `fromJsonMap()` for clean persistent storage serialization without server timestamp conflicts.
  - `auth_service.dart`: Updated `updateProfile()` to propagate profile updates to all friends' subcollections in the background.
  - `fcm_service.dart`: Hooked background and foreground notifications to update timestamps in `SharedPreferences` and trigger in-memory re-sorting.
  - `home_screen.dart`: Memoized initial data with `cachedHomeFriends` and `UnreadService.instance.cachedState`.
  - `main_shell.dart`: Pre-warmed friends and split frequencies in `initState()`, passing `cachedSplitFriends` to `SplitModal`.
  - `split_modal.dart`: Initialized split counts from in-memory cache directly on Frame 0.
* **Behavior Before**:
  - Existing users saw profile setup card flash for ~100ms on login; Home friends list opened alphabetically and shuffled 200ms later; Create Split modal jumped 300ms after opening; stale friend names flashed old initial names.
* **Behavior After**:
  - Seamless login transition without profile setup flash; Home friends list renders directly with zero shuffle; Create Split modal renders instantly in split frequency order on Frame 0; stale friend names are permanently healed in Firestore and loaded from local cache.
* **Tests Performed**:
  - `flutter analyze` completed with `No issues found!`.
  - Release APK built for `android-arm64`.
  - Physical device testing on OnePlus 12R (`a12e2aa9`): verified zero list shuffle, zero modal jump, zero profile setup flash, and permanent correction of friend names.
* **Related Commit**: 9dc3632
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261108-01`
* **Date**: 2026-11-08
* **User Requirement**:
  - Redesign Login and Profile Setup screen into a clean white theme with dark status bar icons (network, battery, clock) and solid black 'Get Started' button.
  - Implement hardware SIM and Google Play Services Phone Number Hint detection with direct number pre-fill and manual fallback.
  - Provide a 'Skip for now' option for UPI ID with confirmation modal, and ensure only ONE single 'Enter UPI' button appears when skipped.
  - Implement granular input field shaking on validation errors: shake and highlight red ONLY the specific invalid/missing field (Name, Phone, or UPI ID) with haptic feedback rather than shaking the whole screen.
  - Display dynamic security pop-up callout ('100% Safe to Share') above the UPI input field when focused or auto-advanced from phone input.
  - Fix typing cursor visibility across themes by styling with brand red cursor and selection handles.
  - Adjust splash screen mechanical click audio volume to avoid loudness spikes and refine click ripple canvas rendering.
  - Permanently delete tester accounts 1, 2, and 3 from Firebase Auth and Firestore.
* **Root Causes & Design**:
  - Full-screen shaking occurred because the entire form card was wrapped in an AnimatedBuilder with horizontal sinusoidal offset.
  - Skipping UPI displayed two conflicting actions (`+ Add UPI ID` in the label and `Enter UPI` in the info banner).
  - Splash synthesized audio played at 1.0f volume with 0.95 amplitude, causing harsh clipping on high-gain smartphone speakers.
  - Cursors lacked high-contrast theme definitions in ThemeData.
* **Implementation Details**:
  - `login_screen.dart`:
    - Converted layout to high-contrast white theme; configured `AnnotatedRegion<SystemUiOverlayStyle>` with `statusBarIconBrightness: Brightness.dark`.
    - Added `_buildShakableField` helper that binds sinusoidal horizontal translation specifically to `_errorField == field`.
    - Removed duplicate `+ Add UPI ID` button from header; unified into single `[Enter UPI]` button in skipped state container.
    - Added dynamic UPI safety helper card above the UPI input field.
    - Restricted mobile number input to 10 digits via `LengthLimitingTextInputFormatter(10)` and `FilteringTextInputFormatter.digitsOnly`.
    - Styled 'Get Started' button in solid obsidian black (`#111827`) with white text.
  - `app_theme.dart`: Added `TextSelectionThemeData` with `cursorColor: AppColors.brandRed` and `selectionColor: Color(0x33FF2040)` to both light and dark themes.
  - `MainActivity.kt`: Added `getDevicePhoneNumbers` via `SubscriptionManager` / `TelephonyManager`, and `requestPhoneNumberHint` via Google Play Services Identity API. Attenuated mechanical click volume to `0.40f` and amplitude to `0.38`.
  - `splash_screen.dart`: Added `clickRippleProgress` animation expanding outward from red button center with `FilterQuality.medium` and anti-aliasing.
* **Behavior Before**:
  - Entire screen shook on validation error; duplicate buttons rendered when UPI skipped; login was dark card on black background; splash click audio was excessively loud; cursor lacked contrast.
* **Behavior After**:
  - Clean white profile setup screen; only the invalid field shakes with red border; single 'Enter UPI' button; balanced splash click sound with smooth ripple; red high-visibility cursor.
* **Tests Performed**:
  - `flutter analyze` completed with `No issues found!`.
  - Release APK built for `android-arm64`.
  - Installed and verified live on OnePlus 12R (`a12e2aa9`): verified status bar icons, UPI skip toggle, single button state, and granular field error shaking.
* **Related Commit**: 5b781e1
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261106-01`
* **Date**: 2026-11-06
* **User Requirement**:
  - Unify settlement modal over-settlement amount highlights into a single clean orange color with improved line spacing.
  - Update cash settle input placeholder to 'Enter cash or settle amount' and animate top button collapse/expansion.
  - Fix bottom bar Settle button: remove red 'S' and restore uniform text styling with settlement SVG icon.
  - Fix delete request vulnerabilities and approval failure:
    - Prevent rapid double-clicking when submitting delete requests.
    - Prevent duplicate delete requests when a request is already pending.
    - Fix approve delete: ensure cascade deletion of split document, atomic ledger balance reversal, and cleanup across participant chats.
    - Elevate delete request approved and declined chat messages from plain text bubbles into themed RequestStatusCard.
  - Fix read receipts and push notifications when the app is closed:
    - Ensure single grey tick on send, double grey tick on delivery, and double green tick on read.
    - Fix notifications and delivery receipts not triggering when the app is killed or in background.
* **Root Causes & Design**:
  - Over-settle explanation used disjoint colors (green, amber, slate, red) that cluttered typography.
  - Delete reason modal had no tap guard, allowing duplicate request creations.
  - approveDeleteRequest queried Firestore splits collection using the chat message ID instead of the underlying splitDocId, causing the split lookup to fail and abort cascade deletion.
  - Delete approval/decline notifications fell back to default generic MessageBubbles.
  - markChatAsDelivered was defined but never invoked upon message receipt.
  - FCM push notifications were dispatched as data-only payloads, which modern Android OEM skins (ColorOS, Realme UI) suppress when apps are closed, and background isolate lacked Firebase initialization to record lastDelivered.
* **Implementation Details**:
  1. chat_screen.dart:
     - Unified over-settle text highlights to Color(0xFFFBBF24) in dark mode and Color(0xFFD97706) in light mode with height: 1.45 line spacing.
     - Added isBusy double-tap prevention in delete reason modal.
     - Added pending duplicate checks querying Firestore type == 'deleteRequest' && targetId == msg.id && status == 'pending'.
     - Fixed approveDeleteRequest: resolves original message, retrieves splitDocId, executes deleteSplitCascade (atomic ledger reversal + cross-chat cascade removal + doc deletion), posts resolution message, and updates request status.
     - Mapped deleteRequestDeclined and text fallback to RequestStatusCard.
  2. request_status_card.dart:
     - Built dedicated status card matching chat card geometry (left border for isMe, right border for !isMe, status icon, timestamp, and read ticks).
  3. delete_request_card.dart:
     - Added Approved and Declined status chips when resolved.
  4. chat_bottom_bar.dart & payment_card.dart:
     - Standardized Settle button typography and SVG icon display.
  5. fcm_service.dart & firestore_service.dart:
     - Initialized Firebase in firebaseMessagingBackgroundHandler and included recipientUid in data payload to reliably record lastDelivered in background.
     - Added top-level notification, PRIORITY_MAX, and PUBLIC visibility in FCM HTTP v1 payload for heads-up display on closed apps.
  6. unread_service.dart:
     - Wired FirestoreService.instance.markChatAsDelivered on incoming message streams.
* **Behavior Before**:
  - Over-settle notes had multi-color text, double-tapping sent duplicate delete requests, approving delete failed to remove splits or reverse ledgers, delete status appeared as raw text, and closed apps did not receive notifications or transition ticks to double grey.
* **Behavior After**:
  - Over-settle notes are cleanly unified in amber/orange; delete requests cannot be duplicated or spammed; approving delete synchronously cascades doc deletion, cleans chat cards, reverses ledger balances atomically, and displays a themed status card; closed apps display push notification banners and transition ticks to double grey, then double green upon opening.
* **Tests Performed**:
  - flutter analyze completed with 0 errors and 0 warnings.
  - Release APK built for android-arm64.
  - Installed and verified live across two connected physical devices: OnePlus 12R and Realme.
  - Confirmed closed-app push notification banner, single-grey to double-grey to double-green tick lifecycle, over-settle calculations, and delete approval cascades.
* **Related Commit**: 2b2efa9
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-08`
* **Date**: 2026-11-05
* **User Requirement**:
  - Resolve remaining backlog bugs (Bugs 5–11) and user refinements across chat, split modal, and expense management:
    - **Bug 5 & Cash Settle Direction**: Fix payment and settlement messages so cash settlement sets the actual user as sender, ensuring "You settled ₹X.XX" appears on sender's phone on the right and "[User Name] settled ₹X.XX" appears on recipient's phone on the left.
    - **Bug 6**: Real-time read receipt double ticks: 1 grey tick for sent, 2 grey ticks for delivered, 2 green ticks for seen.
    - **Bug 7 & Bottom Bar Stylization**: 
      - Dynamic Slot 3 displays **`Settle`** (with stylized red 'S' and no icon, matching brand identity) when friend owes user, and **`Partial Pay`** when user owes friend.
      - Removed duplicate Settle button from the top AppBar.
      - Cash Settle modal includes a 1-tap green **`Settle All (₹X.XX)`** button.
    - **Over-Settlement Support (Add-on)**: Allow users to settle amounts exceeding the pending balance (e.g. paying with a ₹100 note on a ₹78 balance). Real-time helper card with multi-color dynamic amounts (`enteredCashAmt` in vibrant green, `overSettleExtra` in amber, `owedAmount` in slate, and resulting debt in bold red) clearly explains the resulting reverse balance. Ledger symmetry is strictly maintained.
    - **Cash Settlement Modal Layout & Keyboard Avoidance**:
      - Changed input placeholder to `"Enter cash or settle amount"`.
      - Dynamic layout adaptation: While typing with the keyboard open, entering an amount exceeding pending dynamically replaces the "Settle All" button at the top with the multi-colored over-settlement explanation note. Because it replaces rather than expands, the dialog's total height remains unchanged, ensuring the **Cancel** and **Settle** buttons stay 100% visible and tappable directly above the keyboard without dismissing it.
      - When the keyboard is dismissed, the modal reveals the complete card with both "Settle All" and the custom over-settle amount/note, enabling users to settle either if their intent changes.
    - **Settlement SVG Vector Integration**:
      - Created clean standard SVG vector assets (`settlement.svg` and `settlement_light.svg`) with responsive `viewBox="0 0 3030 1608"` without namespace prefix conflicts.
      - Displayed `AppSvgIcon('settlement', size: 36)` on the Cash Settle modal header and `AppSvgIcon('settlement', size: 20)` in `PaymentCard` for cash settlements.
    - **Bug 8**: Smart friend sorting in Split modal by frequency of splits (last 30 days count desc -> total splits count desc -> alphabetical). Hidden numeric split counts from UI per user instruction.
    - **Bugs 9 & 10 & Field Shake Animation**: Form validation warnings in red, physical field shake animation (`ShakeWidget`), haptic vibration feedback (`HapticFeedback.vibrate()`), and ₹999,999 boundary limit across Partial Pay, Money Request, Cash Settle, Split, and Add Expense modals.
    - **Bug 11**: Chat card border accent stripes on the left for sent messages (`isMe`) and on the right for received messages (`!isMe`).
    - **Dark Mode Bubble Contrast (Bug 6 in user list)**: In Dark Mode, sent bubbles render in crisp white with dark text, and received bubbles render in elevated dark charcoal with border, eliminating the lack of contrast where sent and received messages looked identical.
* **Root Causes & Design**:
  - `PaymentCard` cash settle recorded `senderUid: friend.uid`, inverting `isMe` on sender's and receiver's devices.
  - Read receipts only checked `lastRead`, omitting a delivered timestamp check for double grey ticks.
  - Chat bottom bar showed redundant actions, while top AppBar had a duplicate button.
  - Friend selection in `SplitModal` displayed friends unsorted by interaction frequency.
  - Input modals lacked physical visual shake feedback on validation failure.
  - Dark mode message bubbles used near-identical shades (`#1A1A1A` vs `#121212`) on a black background.
* **Implementation Details**:
  1. `spilt_native/lib/core/widgets/shake_widget.dart`:
     - Implemented decaying sine-wave horizontal shake animation widget for form validation errors.
  2. `spilt_native/lib/presentation/screens/chat/chat_screen.dart` & chat card widgets:
     - Cash settle records `senderUid: widget.user.uid` so sender sees "You settled ₹X.XX" on the right, and recipient sees "[User Name] settled ₹X.XX" on the left.
     - Removed duplicate Settle button from `_buildAppBar`.
     - In `_buildCashModal`, enabled settling amounts greater than `owedAmount` with real-time informative feedback explaining the reversed balance.
     - Added `ShakeWidget` to Request Money, Partial Pay, and Cash Settle fields with vibration and red error warnings.
     - `_getMsgStatus`: returns `'seen'` when `sec <= _friendLastRead`, `'delivered'` when `sec <= _friendLastDelivered`, and `'sent'` otherwise.
     - Updated double ticks across `MessageBubble`, `SplitCard`, `PaymentCard`, `MoneyRequestCard`, `PaymentRequestCard`, `PendingPaymentCard`: 2 green ticks (`#22C55E`) for seen, 2 grey ticks (`#999999`) for delivered, 1 grey tick for sent.
     - Updated border styling across all chat cards: left accent border for sent (`isMe`), right accent border for received (`!isMe`).
  3. `spilt_native/lib/presentation/screens/chat/widgets/chat_bottom_bar.dart`:
     - Settle in Slot 3 renders with red 'S' (`RichText`) and no icon, removing emoji/icon per user instruction.
  4. `spilt_native/lib/presentation/screens/chat/widgets/message_bubble.dart`:
     - In Dark Mode, sent messages render in crisp white (`Colors.white`) with black text, while received messages render in dark charcoal (`#1E1E22`) with white text and subtle border.
  5. `spilt_native/lib/presentation/screens/split/split_modal.dart`:
     - Friends sorted by: splits in last 30 days desc -> all-time splits desc -> alphabetical name. Numeric split counts omitted from UI.
     - Added `ShakeWidget` to split name and total amount fields.
  6. `spilt_native/lib/presentation/screens/expense_tab/expense_tab_screen.dart`:
     - Added `ShakeWidget` to expense name and amount fields with vibration and ₹999,999 upper bound.
* **Behavior Before**:
  - Payment cards displayed confusing self-names.
  - Ticks did not distinguish delivered from seen.
  - Bottom bar had redundant buttons; no 1-tap settle all.
  - Friend list in split modal did not prioritize frequent split partners.
  - Modals lacked vibration and upper limit bounds.
  - Border stripes were inconsistent across sent/received cards.
* **Behavior After**:
  - Accurate payment card descriptions with partner names and clean "settled" wording.
  - WhatsApp-grade read receipts (1 grey tick, 2 grey ticks, 2 green ticks).
  - Context-aware bottom bar with 1-tap Settle All.
  - Smart split modal friend sorting by recent and all-time splits.
  - Robust validations with red error text, vibration, and ₹999,999 ceiling.
  - Sender-aligned accent stripes on chat cards (left for sent, right for received).
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 26.2s)`.
  * `flutter build apk --release --target-platform android-arm64`: Succeeded (27.3MB in 195s).
  * Installed via ADB (`adb install -r -d -t`) onto physical OnePlus 12R (`a12e2aa9`) and launched for user verification.
* **Related Commits**: 279798a.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-07`
* **Date**: 2026-11-05
* **Commit**: `545ad0a`
* **User Requirement**:
  - Edit Split must allow reviewing via "Preview →" first, then confirming with "Save Changes" on the preview screen.
  - Fix Edit Split forgetting what was written in "Extra + Equal" mode (`custom+equal`), ensuring all extra personal amounts are remembered when editing.
  - Provide an option to edit a split directly from Chat on long-press of a split card.
* **Root Causes & Design**:
  - In `SplitModal`, `initState()` never populated `_extraControllers` when `init.splitType == 'custom+equal'`, and `extraAmounts` were never persisted to the split document in Firestore.
  - In `ChatScreen`, the options sheet opened on long-pressing a split card only offered `Delete Split` (or `Request to delete split`), omitting an `Edit Split` action.
  - In `FirestoreService.updateSplitCascade`, `allParticipants` inadvertently hardcoded `'You'` instead of preserving the creator's actual name.
* **Implementation Details**:
  1. Updated `SplitModel` (`spilt_native/lib/data/models/split_model.dart`): Added `extraAmounts` map field, parsed from Firestore and serialized in `toMap()`.
  2. Updated `SplitModal` (`spilt_native/lib/presentation/screens/split/split_modal.dart`):
     - `initState()` loads `_extraControllers` from `init.extraAmounts` when `init.splitType == 'custom+equal'`, with automatic reconstruction from `splitDetails` as a fallback for legacy documents.
     - Saved and cascaded `extraAmounts` in both `saveSplit` and `updateSplitCascade`.
     - Form provides `Cancel` and `Preview →` so user previews the calculations first, with `Save Changes` as the primary confirmation action on the preview screen.
  3. Updated `ChatScreen` (`spilt_native/lib/presentation/screens/chat/chat_screen.dart`): Added `Edit Split` to the long-press action sheet for split creators, which fetches the split document and renders `SplitModal` in edit mode directly over the chat.
  4. Wrapped `ChatScreen` with `PopScope` to dismiss the edit modal cleanly on Android system back gestures.
  5. Updated `updateSplitCascade` in `spilt_native/lib/data/services/firestore_service.dart` to preserve the creator's name in `allParticipants` and ensure `splitDocId` and `extraAmounts` are indexed.
  6. Passed `friends: friends` from `MainShell` into `ChatScreen` so participant avatars and names are fully resolved during modal editing.
* **Behavior Before**:
  - Editing an Extra+Equal split reset all extra fields to blank, forgetting what had been entered.
  - Long-pressing a split card in chat only showed delete options without any way to edit the split.
* **Behavior After**:
  - Editing an Extra+Equal split restores the exact extra amounts entered for every participant.
  - Tapping `Preview →` opens the preview breakdown, where tapping `Save Changes` saves and cascades updates to chats and ledgers.
  - Long-pressing a split card in chat shows `Edit Split` for the creator, seamlessly launching the pre-populated editor.
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 15.9s)`.
  * Release APK build.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-06`
* **Date**: 2026-11-05
* **Commit**: `1128219`
* **User Requirement**:
  - Friends list on app launch briefly flashed loading skeletons rather than showing friends immediately when the card splash animation finished.
* **Root Causes & Design**:
  - `SplashScreen` navigated at 1700ms without awaiting the background `prewarmFriends` task. Additionally, `prewarmFriends` attempted to fetch secondary user profile documents sequentially for all friends, taking seconds to complete, and `MainShell` lacked `initialData: cachedFriends` on its friends stream.
* **Implementation Details**:
  1. Updated `prewarmFriends` in `spilt_native/lib/data/services/firestore_service.dart` to immediately cache friends from the primary subcollection in under 150ms, offloading secondary profile enrichment to an asynchronous background task.
  2. Synchronized splash screen navigation in `spilt_native/lib/presentation/screens/splash/splash_screen.dart` to require both animation completion and data pre-warming before transitioning.
  3. Added `initialData: FirestoreService.instance.cachedFriends` in `spilt_native/lib/presentation/navigation/main_shell.dart` to guarantee frame-0 data propagation to Home, Splits, and Expense tabs.
* **Behavior Before**:
  - When the splash animation ended, the Home screen displayed stuck skeleton placeholders for 1–2 seconds.
* **Behavior After**:
  - The Home screen friends list and balances render immediately on frame 0 with zero skeleton delay.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * `flutter build apk --release --target-platform android-arm64`: Built successfully.
  * Tested on physical OnePlus device via cold launch and verified by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-05`
* **Date**: 2026-11-05
* **Commit**: `aec33c4`
* **User Requirement**:
  - Deleting a friend from the Home screen was taking over 10–12 seconds with a frozen loading spinner dialog.
* **Root Causes & Design**:
  - `FirestoreService.removeFriend` blocked the UI awaiting a cross-user delete on `users/{friendUid}/friends/{myUid}`. Because Firestore security rules prohibit writing to another user's document path (`request.auth.uid == userId`), the mobile Firestore SDK hung for the full 10–12 second network timeout before rejecting. In addition, chat message purging was awaited sequentially on the main thread before dismissing the dialog.
* **Implementation Details**:
  1. Refactored `removeFriend` in `spilt_native/lib/data/services/firestore_service.dart` to await the user's primary friend document deletion (`users/{myUid}/friends/{friendUid}`) first, which completes instantaneously (< 150ms) as an authorized write.
  2. Moved reverse friend document cleanup and batched chat message deletion into an asynchronous background task (`unawaited`) guarded by strict 4-second timeouts.
  3. Optimized multi-friend deletion in `spilt_native/lib/presentation/screens/home/home_screen.dart` with `Future.wait` and immediate dialog dismissal.
* **Behavior Before**:
  - Confirming friend deletion resulted in a 10–12 second hang with a loading spinner due to cross-user Firestore security rule timeout.
* **Behavior After**:
  - Confirming friend deletion dismisses the dialog instantly (< 150ms), immediately removes the friend from the UI list, and performs secondary cleanup silently in the background.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * `flutter build apk --release --target-platform android-arm64`: Built successfully.
  * Installed via ADB on physical OnePlus device (`a12e2aa9`) and verified by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-04`
* **Date**: 2026-11-05
* **Commit**: `4a04319`
* **User Requirement**:
  - In Add Friend screen, "People You May Know" recommendations showed users who were already friends, as well as the logged-in user themselves. Suggestions should exclusively show contacts who are not already friends and never show the user themselves.
* **Root Causes & Design**:
  - `ContactsService` and `AddFriendScreen` did not filter device contact suggestions against the current user's UID/phone or existing friends list. Contacts matching friends were displayed with a redundant green "Friends" badge, and self-contacts appeared in discovery lists.
* **Implementation Details**:
  1. Updated `ContactsService` in `spilt_native/lib/data/services/contacts_service.dart` to scope contact caching by active user UID (`_cachedForUid`), exclude the current user's phone, and add a cache reset mechanism.
  2. Implemented `_nonFriendSuggestions` in `spilt_native/lib/presentation/screens/add_friend/add_friend_screen.dart` to filter out users matching current user's UID, normalized phone, and email, as well as all active friend UIDs and normalized phone numbers.
  3. Added self-exclusion guards to `_handleSearch()` so searching by phone/name never returns the logged-in account.
* **Behavior Before**:
  - "People You May Know" displayed existing friends with a "Friends" badge and showed the logged-in user in suggestions.
* **Behavior After**:
  - "People You May Know" strictly displays non-friends and never shows the logged-in user. If all contacts are friends, it renders a clean empty state.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * `flutter build apk --release --target-platform android-arm64`: Built successfully.
  * Installed via ADB on physical OnePlus device (`a12e2aa9`) and verified by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-03`
* **Date**: 2026-11-05
* **Commit**: `55248e7`
* **User Requirement**:
  1. Restore the classic wastebasket (`🗑️`) delete icon across all screens and confirmation dialogs to match the original web app.
  2. Use clean, monochrome outline receipt icons for all rows in Expense tab (remove keyword/category guessing).
  3. Strip redundant icons from chat action dialogs/buttons ("Delete for Me", "Request to Delete Split", etc.).
  4. In Profile tab, place user's name next to the avatar horizontally and center the tap-to-copy UPI ID badge in the card.
  5. In Create Split modal, eliminate the vertical gap between friend search input and friend list.
  6. Refine floating navbar: implement a blended masking shield (smooth upward fade above the pill, 100% solid background below the pill to block scrolled list items from peeking out underneath) and balance "My Splits" icon size by ~5%.
* **Root Causes & Design**:
  - The previous delete SVG diverged from the familiar wastebasket icon (`🗑️`) used in the reference web client.
  - Expense tab attempted keyword-based category guessing (e.g. food vs petrol) without an underlying category data model.
  - Chat action buttons had unnecessary icons that cluttered secondary dialogs.
  - Profile tab placed the name below the picture, taking excessive vertical space, and the UPI badge was uncentered.
  - The floating navbar with transparent bottom padding allowed scrolled list items to show through the gap above the Android navigation bar, while a hard rectangular background block felt disconnected from the floating pill.
* **Implementation Details**:
  1. Replaced delete SVGs with the classic `🗑️` emoji across Home multi-select bar, My Splits card actions, Expense floating delete button, and `ConfirmDialog`.
  2. Applied `Icons.receipt_long_outlined` inside circular border containers for all expense rows in `expense_tab_screen.dart`.
  3. Removed icons from chat modal action sheets in `chat_screen.dart`, rendering clean typographic buttons.
  4. Rebuilt Profile card header using a horizontal `Row` containing avatar, name, and phone, with `Align(alignment: Alignment.center)` for the UPI ID badge.
  5. Compacted friend selection spacing in `split_modal.dart` by removing vertical padding and wrapping in `shrinkWrap: true`.
  6. Added an `IgnorePointer` upward gradient masking shield in `main_shell.dart` behind the navbar that stays 100% solid below the pill to prevent scrolled items from showing underneath, while softly fading into the page content above. Adjusted `splits.svg` viewBox and scaled size to 34 for balanced visual weight.
* **Behavior Before**:
  - Delete buttons used SVG icons different from web client.
  - Expense items guessed icons based on name keywords.
  - Chat modals contained redundant icons.
  - Profile name was stacked beneath the avatar and UPI ID badge was left-aligned.
  - Scrolled items peeked out below the floating navbar pill.
* **Behavior After**:
  - Consistent `🗑️` wastebasket icon across all deletion actions.
  - Uniform monochrome receipt icons across all expenses.
  - Clean typographic chat action menus.
  - Streamlined horizontal Profile header with centered UPI badge.
  - Seamless bottom navbar with zero peeking content below the pill and smooth ambient fade above.
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 12.2s)`.
  * `flutter build apk --release --target-platform android-arm64`: Succeeded (57.1MB).
  * Installed via ADB on physical OnePlus device (`a12e2aa9`) and verified by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-02`
* **Date**: 2026-11-05
* **Commit**: `43314b8`
* **User Requirement**:
  - Re-engineer the floating bottom navbar to match the design reference image: full-width pill navbar with a high-contrast sliding stadium capsule indicator that smoothly glides underneath the active tab with 0 corners.
* **Root Causes & Design**:
  - Static buttons had individual faded backgrounds without fluid sliding animation, and box border radius caused slight corner artifacts instead of a mathematically pure stadium shape.
* **Implementation Details**:
  1. Built a layered `Stack` with `AnimatedPositioned` (260ms, `Curves.easeOutCubic`) and `LayoutBuilder` slot measurements in `spilt_native/lib/presentation/navigation/main_shell.dart`.
  2. Applied `ShapeDecoration(shape: const StadiumBorder())` to both outer navbar and inner indicator for pure semicircular capsule geometry.
  3. Styled active tab with high-contrast inverted icon colors (`forceDark: !isDark`) while keeping unselected icons solid white/dark with signature red accents.
* **Behavior Before**:
  - Buttons individually faded static rectangular backgrounds with corner edges when tapped.
* **Behavior After**:
  - A single seamless pill capsule smoothly slides horizontally across the bar between tabs, rendering crisp contrast in both light and dark themes.
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 12.5s)`.
  * `flutter build apk --release --target-platform android-arm64`: Succeeded (27.2MB).
  * Installed via ADB on physical OnePlus device (`a12e2aa9`) and verified by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-01`
* **Date**: 2026-11-05
* **Commit**: `86a3a87`
* **User Requirement**:
  - Lock application orientation strictly to portrait mode so the screen does not rotate horizontally when the device's system auto-rotate setting is enabled.
* **Root Causes & Design**:
  - `MainActivity` in `AndroidManifest.xml` lacked `android:screenOrientation="portrait"`, and `main.dart` did not invoke `SystemChrome.setPreferredOrientations`.
* **Implementation Details**:
  1. Added `android:screenOrientation="portrait"` to `MainActivity` in `spilt_native/android/app/src/main/AndroidManifest.xml`.
  2. Added `SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])` in `spilt_native/lib/main.dart`.
* **Behavior Before**:
  - Tilting the phone when system auto-rotate was enabled caused the layout to flip horizontally to landscape mode.
* **Behavior After**:
  - App is permanently locked to vertical portrait orientation regardless of phone tilt or system auto-rotate settings.
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 71.3s)`.
  * `flutter build apk --release --target-platform android-arm64`: Succeeded (27.2MB).
  * Installed via ADB on physical OnePlus device (`a12e2aa9`) and verified by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261103-07`
* **Date**: 2026-11-03
* **Commit**: `c822f09`
* **User Requirement**:
  1. Complete app-wide UI and theme overhaul to high-contrast pure black and white styling, with signature red (`#FF2040`) accents and preserved financial indicators (green/orange/yellow).
  2. Implement custom Canva SVG icons across all tabs and screens (Home, Splits, Expenses, Profile, Chat actions, Selection bar).
  3. Replace 3-tab layout with 4-tab bottom navigation shell: Home, My Splits, Expenses, and Profile (with dark mode switch, UPI ID copy, and logout).
  4. Fix Light Mode status bar icons (black icons on light surfaces) and Chat app bar styling.
  5. Refine Home screen spacing: compact gap between UPI badge, summary card, and friends list; enlarge top header buttons (Search & Add).
  6. Fix `CREATE SPLIT` button bottom cutoff above floating pill navbar.
  7. Enlarge bottom navbar icons (42px) and remove redundant active red dot.
  8. Enlarge Chat action buttons (Remind, Request, Partial Pay) to 44px with 20px icons and 13px bold text.
  9. Invert request icon in dark mode (white pouch) and light mode (dark pouch), and deploy `delete_on_red` vector icon for red dialogs and action sheets.
* **Root Causes & Design**:
  1. Legacy UI mixed purple and blue shades across navigation and cards; shifting to clean monochromatic black/white with signature red accents establishes strong brand identity while preserving green/orange transactional clarity.
  2. Emojis and generic Material icons across chat cards and modals lacked design coherence; dedicated dual-theme SVG assets provide sharp, consistent branding.
  3. `SelectionBottomBar` was positioned too low and clipped by the floating navbar background shield; adding 14px vertical clearance and compacting Home section paddings solved both spacing and visibility.
* **Implementation Details**:
  1. Added full suite of dual-mode SVGs (`home`, `splits`, `expense`, `profile`, `pay`, `request`, `remind`, `partial_pay`, `add`, `search`, `delete`, `delete_on_red`, `edit`, `logo`, `upi`) under `assets/icons/`.
  2. Created `AppSvgIcon` widget supporting dual theme switching, custom sizing, and `forceDark` inversion for dark action sheets or colored buttons.
  3. Restructured `MainShell` to 4 tabs (`HomeScreen`, `SplitsTabScreen`, `ExpenseTabScreen`, `ProfileTabScreen`) with 68px floating pill navbar, 42px icons, and dynamic bottom masking.
  4. Built `ProfileTabScreen` featuring user avatar, contact info, authentic UPI ID badge with tap-to-copy, Dark Mode toggle with theme persistence, and Sign Out.
  5. Compacted Home screen vertical paddings in `home_header.dart` (4px), `summary_bar.dart` (4px/6px), and `home_screen.dart` (4px). Enlarged Search and Add action buttons to 44x44px.
  6. Positioned `SelectionBottomBar` with 14px margin above floating navbar and expanded friend list bottom padding to 180px.
  7. Fixed Chat top bar with `PreferredSize` and `SystemUiOverlayStyle` to show dark status icons over light backgrounds while maintaining black header strip.
  8. Replaced emojis in chat payment bubbles with `pay` SVG, request cards with `request` and `remind` SVGs, and dialog buttons with `delete_on_red` SVGs.
* **Behavior Before**:
  - Legacy purple/blue styling; generic emojis in chat and dialogs.
  - Profile settings modal inside header; only 3 bottom tabs.
  - Floating navbar overlapped selection bottom bar; status bar icons blended into light chat app bar.
* **Behavior After**:
  - Elegant monochromatic black & white interface with signature red accents.
  - Dedicated 4th Profile tab with full settings, instant UPI copy, and theme toggle.
  - Custom dual-mode SVG icons throughout the app.
  - Crisp status bar readability in both light and dark modes.
  - Zero button cutoff and smooth scrolling on all screens.
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 28.9s)`.
  * `flutter build apk --release --target-platform android-arm64`: Built successfully (27.2MB).
  * Installed via ADB on physical OnePlus device (`a12e2aa9`) and verified in live execution across light and dark modes.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261103-06`
* **Date**: 2026-11-03
* **Commit**: `9e8afb1` (`feat(splash): refine exponential docking, preload home data, and fix auth navigation`)
* **User Requirement**:
  1. Remove piece rotation in splash startup animation (clean straight-line flight paths from 3 directions).
  2. Implement pronounced exponential slowing deceleration as pieces join into the logo shape.
  3. Add post-click resting pause (~230ms) before navigating.
  4. Pre-warm and preload Home screen friends list during splash so frame 0 renders friends immediately without skeleton/shimmer placeholders.
  5. Fix logout/login regression where logout stayed stuck with zeroed balances and sign-in resulted in an infinite spinner.
  6. Fix sign-in page title: add space ("Split It") and style "Split " in dark text and only "It" in signature bright red (`#FF2040`).
* **Root Causes & Design**:
  1. Clean translation without rotation conveys card assembly more crisply; `Cubic(0.06, 0.94, 0.12, 1.0)` provides an aggressive entry with extended exponential glide into docking.
  2. Bypassing `AuthGate` in `splash_screen.dart` prevented `MainShell` from unmounting upon sign-out and left `LoginScreen` without an auth listener upon Google sign-in.
  3. Restoring `const AuthGate()` as the permanent root route while pre-warming `AuthService.instance.cachedUser` and `FirestoreService.instance.cachedFriends` achieves instantaneous zero-frame rendering AND completely fixes reactive logout/login.
  4. Title on sign-in card previously hardcoded `SplitIt` without spacing or two-tone branding.
* **Implementation Details**:
  1. Removed rotation on all three panels; applied `Cubic(0.06, 0.94, 0.12, 1.0)` curve across 0ms to 950ms; added 230ms post-click resting pause in `splash_screen.dart`.
  2. Implemented `_cachedFriends`, `prewarmFriends(uid)`, and `clearCache()` in `FirestoreService`.
  3. Set `initialData: FirestoreService.instance.cachedFriends` in `HomeScreen` for instantaneous frame-0 rendering.
  4. Added `_cachedUser` to `AuthService`, populated it in `getUser`, `userStream`, and `saveProfile`, and cleared it on `signOut()`.
  5. Supplied `initialData: AuthService.instance.cachedUser` to `AuthGate` in `main.dart`.
  6. Restored `const AuthGate()` as root route destination in `splash_screen.dart` while preheating caches concurrently.
  7. Updated sign-in page title in `login_screen.dart` to `RichText` with "Split " in `Color(0xFF1A1A2E)` and "It" in `Color(0xFFFF2040)`, added friends pre-warming on login, and mounted checks.
* **Behavior Before**:
  - Pieces had rotation; deceleration was less pronounced.
  - Logging out left user stuck on zeroed `MainShell`; signing in resulted in endless spinner.
  - Sign-in title was unstyled `SplitIt` without space or color split.
* **Behavior After**:
  - Smooth exponential card assembly with zero rotation and post-click pause.
  - Home screen friends list renders instantly on startup.
  - Sign out immediately unmounts `MainShell` and displays `LoginScreen`; sign-in smoothly replaces `LoginScreen` with `MainShell`.
  - Sign-in page features two-tone "Split It" branding.
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 25.5s)`.
  * `flutter build apk --release --target-platform android-arm64`: Succeeded (26.5MB in 156.6s).
  * Installed and verified on physical device (`a12e2aa9`) with user confirmation.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261103-05`
* **Date**: 2026-11-03
* **Commit**: `6431c06` (`feat(splash): tune logo centering, visible rotation, mechanical click, and SPLIT IT branding`)
* **User Requirement**:
  1. Find the optical centering sweet spot between previous positions for both the splash logo and the app icon.
  2. Make the red color in the launcher icon bright and vivid against the black background.
  3. Increase logo size slightly for a more confident display.
  4. Make individual piece rotations visibly noticeable from three distinct incoming directions.
  5. Restore the crisp 18ms mechanical click sound.
  6. Add bottom branding with all-caps "SPLIT IT" ("SPLIT " in white, "IT" in red).
  7. Update the app name displayed on the phone to "Split It".
* **Root Causes & Design**:
  1. Centering was previously either too low (0 units) or too high (-40 units); -20 units represents the exact mathematical and visual sweet spot.
  2. Duller crimson `#E5243B` lacked contrast on black; boosting to `#FF2040` provides electric punch.
  3. Decoupling rotation from quartic translation allows rotation to remain active throughout flight instead of dying early.
  4. Restored the exact loved dual-frequency 18ms mechanical click in `MainActivity.kt`.
* **Implementation Details**:
  1. Centered splash card at `dy = -20.0` units; shifted launcher icon up by 1.8%.
  2. Regenerated launcher icons across all mipmaps with `#FF2040` bright red.
  3. Enlarged card to 312dp (~74% screen width).
  4. Set distinct flight origins and prominent rotations:
     - Left: $-43^\circ$ from Far Left.
     - Top-Right: $+49^\circ$ from Far Top.
     - Bottom-Right: $-46^\circ$ from Far Bottom.
  5. Added bottom branding: all-caps `SPLIT IT` with `SPLIT ` in pure white and `IT` in signature bright red (`#FF2040`), `w900`, letter spacing 4.5.
  6. Reverted mechanical click to 18ms impulse at 1.0 volume.
  7. Updated `android:label` to `"Split It"` in `AndroidManifest.xml`.
* **Behavior Before**:
  - Logo felt slightly off-center and small.
  - Rotation was not perceptible during flight.
  - Branding was not present in the requested color split.
* **Behavior After**:
  - Perfect centering, vibrant bright red icon, distinct 3-way rotation, restored crisp click, and premium "SPLIT IT" bottom branding.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * `flutter build apk --release --target-platform android-arm64`: Built successfully (26.5MB in 165s).
  * Installed and verified on physical Android 16 device (`a12e2aa9`) with user confirmation.
* **Remaining Limitations**: Fine-tuning rotation anchor to center and preloading home data.

---

### Task ID: `TASK-20261103-04`
* **Date**: 2026-11-03
* **Commit**: `c2e6693` (`feat(splash): add redesigned app icon and 1s logo assembly launch animation`)
* **User Requirement**:
  1. Set the newly redesigned app logo SVG (`main logo.svg`) as the official Android app icon.
  2. Implement an ultra-fast launch animation from time 0 (cold launch / icon tap):
     - All 3 split pieces fly in rapidly from outside the screen and decelerate exponentially (`Curves.easeOutExpo`) into their exact positions.
     - Once assembled, the red part undergoes a snappy mouse-click / button-press effect (compresses down and springs back) with mechanical click sound and haptic feedback.
     - Entire launch animation takes strictly ~1.0 second, followed by seamless transition into the app.
     - Exact geometry, shapes, colors, and relative positions of all 3 SVG panels must be strictly preserved.
* **Root Causes & Architectural Design**:
  1. Native Android `LaunchTheme` previously defaulted to `Theme.Light.NoTitleBar` with a white window background, causing an unsightly white flash before Flutter frame 0.
  2. `main()` was sequentially awaiting `Firebase.initializeApp()`, `ThemeController.instance.init()`, and `FCMService.instance.init()` prior to `runApp()`, delaying the initial frame.
  3. `AuthGate` displayed a `CircularProgressIndicator` while checking auth state, breaking startup continuity.
  4. Android Gradle build memory was choked by restrictive Metaspace limits (`-XX:MaxMetaspaceSize=256m`), causing Gradle to hang in an OutOfMemory loop during release builds.
* **Implementation Details**:
  1. Extracted exact vector bezier cubic curves from `main logo.svg` into custom-drawn `Path` objects in `splash_screen.dart` with zero third-party dependencies.
  2. Generated crisp high-resolution Android launcher icons across all mipmap densities (`mdpi`, `hdpi`, `xhdpi`, `xxhdpi`, `xxxhdpi`), modern adaptive icon XML (`mipmap-anydpi-v26/ic_launcher.xml`), and updated `assets/icon.png`.
  3. Updated Android `LaunchTheme`, `drawable/launch_background.xml`, and `drawable-v21/launch_background.xml` to pure black (`#000000`) with transparent splash icon for seamless zero-time startup.
  4. Optimized `main()` to launch `_initializeApp()` concurrently with Flutter's first frame, mounting `SplashScreen` instantaneously on frame 0.
  5. Implemented high-performance 1-second staged animation:
     - `0ms – 520ms`: 3 panels fly in from off-screen and decelerate into position using `Curves.easeOutExpo`.
     - `550ms – 800ms`: Red panel compresses down (scale 0.88, +4px displacement) and springs back (`Curves.easeOutBack`) with synthesized mechanical click audio via Android `AudioTrack`, system click sound, tactile haptic feedback, and expanding radial click wave.
     - `850ms – 1000ms`: Smooth zoom/fade transition directly into `AuthGate` / `MainShell`.
  6. Optimized Gradle memory (`-Xmx2048m -XX:MaxMetaspaceSize=768m`, parallel workers) and disabled slow release lint checks.
* **Behavior Before**:
  - Legacy app icon displayed on launcher.
  - Cold startup showed white flash, initialization delay, and a circular loader before opening the app.
* **Behavior After**:
  - Crisp redesigned vector logo icon on home screen.
  - Zero-lag instant dark launch from time 0, ultra-smooth 1.0s logo assembly animation with physical button click feedback, and seamless transition into the app.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * `flutter build apk --release --target-platform android-arm64`: Built successfully (26.5MB in 109s).
  * Installed and verified on physical Android 16 device (`a12e2aa9`) with user confirmation.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261103-03`
* **Date**: 2026-11-03
* **Commit**: `f7a24e2` (`fix(expense): memoize streams, prevent scroll jumps, and convert floating button on selection`)
* **User Requirement**:
  1. Fix auto-scroll and jump to top on long-press in Splits and Expense tabs.
  2. Fix infinite spinning loader when toggling between My Expense and Transactions tabs.
  3. Improve delete action UX on Expense tab: convert the floating Add Expense button into Delete Expense on selection instead of in-card expansion and auto-scroll.
* **Root Causes Identified**:
  1. Firestore streams were created directly inside `build()`, recreating new streams on every `setState()`. `StreamBuilder` reset to `ConnectionState.waiting`, rendering a spinner and unmounting the `ListView`, resetting scroll offset to 0.
  2. In `ExpenseTabScreen`, `_expensesStream` was being listened to by two separate `StreamBuilder` widgets, throwing single-subscription collision errors (`Bad state: Stream has already been listened to`).
  3. In `transactionsStream`, stream subscriptions were cancelled on unmount and not recreated on subsequent listens.
  4. In `ExpenseTabScreen`, sub-tabs unmounted when switching, killing single-subscription listeners.
  5. In-card delete expansion at the bottom of the list caused cards to partially hide behind the floating button.
* **Implementation Details**:
  * Memoized Firestore streams in `initState()` across Splits and Expense screens, updating only on month/year changes.
  * Used `PageStorageKey` to retain list scroll positions across rebuilds.
  * Replaced sub-tab conditional rendering with `IndexedStack` in `ExpenseTabScreen`, keeping both tabs alive in memory.
  * Replaced duplicate `StreamBuilder` in `ExpenseTabScreen` with a single unified stream builder.
  * Converted the floating "+ Add Expense" button to "🗑️ Delete Expense" on card selection, removing in-card expansion and artificial auto-scroll.
* **Behavior Before**:
  * Long-pressing a card in Splits or Expense caused list rebuild and scroll reset to the top.
  * Toggling between My Expense and Transactions produced infinite spinners or gray error bars.
  * Deleting the last expense was obscured by the floating Add button.
* **Behavior After**:
  * Long-pressing cards retains the exact scroll position with zero jumps.
  * Switching between My Expense and Transactions is instant and persistent.
  * Long-pressing an expense selects it with a highlighted border and converts the floating button to Delete Expense.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * `flutter build apk --release --target-platform android-arm64`: Successful build.
  * Verified on physical Android 16 device with user confirmation.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261103-02`
* **Date**: 2026-11-03
* **Commit**: `6910288` (`fix(ui): resolve state persistence across tabs and remove stuck chat action buttons`)
* **User Requirement**:
  1. Fix search bar persistence: when search icon is clicked on Home, switching to other tabs and returning should not keep the search bar open; tapping outside should close it.
  2. Fix card menus on Splits and Expense tabs: long-pressing a card opens action buttons, but switching tabs or tapping outside did not close it, requiring tapping the card again.
  3. Fix duplicate and stuck buttons in chat: long-pressing a split or money request card sent by another user rendered an inline "Request Delete" button on the card while also opening a bottom sheet. Closing the bottom sheet left the button stuck on the card until exiting chat.
* **Root Causes Identified**:
  1. `IndexedStack` kept tabs alive in memory without informing children when active tab switched.
  2. `splits_tab_screen.dart` and `expense_tab_screen.dart` only checked taps on the card item itself, without outer tap detection.
  3. `split_card.dart` and `money_request_card.dart` maintained internal boolean states (`_showActions`, `_showActionBtn`) triggered on long press in parallel with the modal bottom sheet, with no reset mechanism on sheet dismissal.
* **Implementation Details**:
  * Passed active tab status (`isActive`) from `MainShell` to `HomeScreen`, `SplitsTabScreen`, and `ExpenseTabScreen`.
  * In `HomeScreen`, reset search bar and selection in `didUpdateWidget` when switching tabs; added `onTapOutside` to search field and enhanced clear button to close search.
  * In `SplitsTabScreen` and `ExpenseTabScreen`, wrapped scaffolds in `GestureDetector` to dismiss menus on outside taps, and reset active menus in `didUpdateWidget` when tab switches.
  * Removed internal stuck buttons from `SplitCard` and `MoneyRequestCard`; unified all actions under the modal bottom sheet.
  * Added "Request to delete request" option in money request options bottom sheet.
* **Behavior Before**:
  * Home search remained open after tab switches.
  * Long-press menus on Splits and Expense cards stayed open across tab switches and could only be closed by re-tapping the card.
  * Long-pressing chat cards created duplicate actions and left stuck buttons on cards.
* **Behavior After**:
  * Search and card menus automatically dismiss on tab switch or outside tap.
  * Chat cards cleanly open a single modal bottom sheet with zero stuck buttons.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * `flutter build apk --release --target-platform android-arm64`: Successful build.
  * ADB install on physical phone `a12e2aa9`: Verified live on device by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261103-01`
* **Date**: 2026-11-03
* **Commit**: `ba676e6` (`fix(split): isolate personal expense deletions from group splits`)
* **User Requirement**: Deleting an expense from the Expense tab should never delete or hide the corresponding group split from the My Splits tab. Group split deletion from My Splits must still cascade to chats, ledgers, and expenses.
* **Root Causes Identified**: `mySplitsStream` in `firestore_service.dart` filtered out splits where `hiddenForExpenses.contains(myUid)`. As a result, deleting an expense locally in the Expense tab inadvertently hid the split from My Splits tab.
* **Implementation Details**:
  * Removed `hiddenForExpenses` filtering from `mySplitsStream` in `firestore_service.dart`.
  * Preserved `hiddenForExpenses` in `expensesStream` and `yearlyExpensesStream`.
* **Behavior Before**: Deleting an expense in Expense tab hid the split in My Splits tab.
* **Behavior After**: Deleting an expense only hides it from the personal Expense tab, leaving My Splits tab intact.
* **Tests Executed**:
  * `flutter analyze`: `No issues found!`.
  * Physical device testing on Android 16 (CPH2585): verified by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261102-03`
* **Date**: 2026-11-02
* **Commit**: `448b531` (`fix(chat): resolve line item split loading, balance flashing, and scroll jump`)
* **User Requirement**:
  1. Fix the chat screen bug where "By Items" / line-item splits do not show their items in chat messages.
  2. Fix the initial chat loading bug where upon opening a chat, a delayed refresh / flicker occurred, flashing top transactions/messages and jumping down.
* **Root Causes Identified**:
  1. `SplitItem.fromMap` rigidly cast prices with `(map['price'] as num?)?.toDouble()`. Web or older splits stored prices as `String` (e.g. `'250'`), causing Dart to throw an unhandled `TypeError: type 'String' is not a subtype of type 'num?'`. The enclosing `catch` block turned the split message into an error text message (`[Error loading message]`), hiding the split card entirely.
  2. `MessageModel.toMap` omitted `'splitDocId'`, losing the parent split reference upon serialization.
  3. `ChatScreen` balance bar defaulted `balance` to `0.0` while `ledgerStream` was loading, causing the top bar to flash green with `SETTLED ₹0.00` before jumping to the actual balance.
  4. `ListView.builder` used `reverse: false`. Offset `0.0` was the top (oldest messages), which rendered first before a `PostFrameCallback` called `jumpTo(maxScrollExtent)`, causing a visible top-to-bottom scroll jump on cold start.
* **Implementation Details**:
  * Made `SplitItem.fromMap` in `message_model.dart` and `split_model.dart` resilient: safely parses `num`, `String` via `double.tryParse`, handles alternate keys (`item`, `title`, `price`, `amount`, `cost`), and supports both List and Map raw item payloads.
  * Added `splitDocId` to `MessageModel.toMap()` and added lazy-load fallback to `SplitCard` to fetch items from `/splits/{splitDocId}` if missing on the message.
  * Passed `initialBalance` from `HomeScreen` through `MainShell` directly into `ChatScreen`, eliminating the `SETTLED ₹0.00` balance flash on initial render.
  * Switched `ListView.builder` in `ChatScreen` to `reverse: true` with `.reversed` grouped items, anchoring the viewport to the newest messages at offset `0.0` instantly with zero layout shifts or jump callbacks.
  * Memoized `_ledgerStream` and `_messagesStream` in `initState()`, eliminating stream recreation and removing the duplicate second `StreamBuilder` in `ChatBottomBar`.
* **Behavior Before**:
  * Itemized splits failed to render or displayed error messages in chat when prices were strings.
  * Opening a chat flashed `SETTLED ₹0.00`, flashed older messages at the top, and jumped down ~500ms later.
* **Behavior After**:
  * "By Items" splits display all item names and prices cleanly.
  * Chats open instantly anchored to the bottom with the correct pending balance on frame 0.
* **Tests Executed**:
  * `flutter analyze`: `No issues found! (ran in 25.1s)`.
  * `flutter build apk --release --target-platform android-arm64`: Successful APK build.
  * Physical device testing on Android 16 (CPH2585) over ADB: verified itemized split visibility and instant chat rendering confirmed by user.
* **Remaining Limitations**: Very large historical chat histories will benefit from cursor-based pagination in future iterations.

---

### Task ID: `TASK-20261102-02`
* **Date**: 2026-11-02
* **Commit**: `bab4558` (`feat(skills): install ui-ux-pro-max, claude-mem, graphify, and flutter-performance agent skills`)
* **User Requirement**: Install tangible AI skills in the codebase, specifically `claude-mem`, `ui-ux-pro-max`, `graphify`, and other specialized skills, so AI agents can actively use them to write cleaner, bug-free, and higher-quality code.
* **Root Causes Identified**: The previous session registered the tools conceptually in documentation (`docs/ai/installed-skills.md`), but did not physically create their dedicated skill directories and `SKILL.md` packages inside `.agents/skills/`. Without `.agents/skills/<skill>/SKILL.md`, agent frameworks (like Antigravity) cannot expose them in `<skills>` for progressive disclosure.
* **Implementation Details**:
  * Created `.agents/skills/ui-ux-pro-max/SKILL.md` with complete design intelligence, Fintech color tokens, WCAG AAA/AA dark mode contrast, touch targets, and interaction rules.
  * Created `.agents/skills/claude-mem/SKILL.md` with persistent cross-session memory retrieval, audit recording, and ADR synchronization protocols.
  * Created `.agents/skills/graphify/SKILL.md` with AST knowledge graph mapping, upward/downward dependency tracing, and blast radius impact analysis.
  * Created `.agents/skills/flutter-performance/SKILL.md` with stream memoization in `initState()`, 60fps scrolling, and double-tap prevention patterns.
  * Updated `docs/ai/installed-skills.md` registering all 10 active skills.
* **Behavior Before**: Only 6 basic skills existed in `.agents/skills/`; `claude-mem`, `ui-ux-pro-max`, `graphify`, and `flutter-performance` were missing from the agent skills directory.
* **Behavior After**: All 10 skills are physically installed in `.agents/skills/` with valid YAML frontmatter, automatically discovered by agent environments, and ready for progressive disclosure.
* **Tests Executed**: Static analysis verified 0 errors across the project; git status inspected.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261101-01`
* **Date**: 2026-11-01
* **Commit**: `08ba1be` (`Fix split cascade deletion and ledger sync, add split edit, remove settings refresh, and polish UI`)
* **User Requirement**:
  1. Remove the refresh button in settings (redundant with real-time Firestore sync).
  2. Remove participants row from expense card (expenses are personal items, not group views).
  3. Major bug: Fix split deletion and double ledger reversals. In the old app, deleting a split from My Splits reversed the ledger, but didn't delete the split from the chat, so deleting it in chat reversed the ledger a second time. Also, allow editing splits from My Splits tab (creator only) and update ledgers/chats/expenses with deltas.
  4. Ensure expense deletion remains purely personal (`hideSplitExpense`) without altering group splits.
  5. Polish dark mode styling and text contrast across modals.
* **Root Causes Identified**:
  1. In `splits_tab_screen.dart`, deleting a split reversed the ledger and deleted the `splits` document, but failed to delete the corresponding `type: 'split'` messages from `chats/{chatId}/messages`. Opening the chat showed an orphaned split card; clicking delete in chat subtracted the friend's share a second time.
  2. In `expense_tab_screen.dart`, expense cards rendered `👥 Participants: ...`, cluttering a personal expenditure view with group participant lists.
  3. In `settings_modal.dart`, an explicit "Refresh" button row was displayed despite all collections updating automatically via real-time Firestore snapshot streams.
* **Implementation Details**:
  * Added `FirestoreService.instance.deleteSplitCascade`: reverses ledger for each friend, deletes matching chat cards by `splitDocId` and `splitName`, and deletes the split document.
  * Updated `ChatScreen`: Deleting a split from chat now looks up the parent split doc and runs `deleteSplitCascade`, preventing duplicate reversals.
  * Added `_editTarget` and in-card action menu in `splits_tab_screen.dart` showing `✏️ Edit` and `🗑️ Delete` side by side for creators.
  * Updated `SplitModal` with `isEdit: true`, `initialSplit`, pre-populating fields and executing `updateSplitCascade` (calculating deltas and updating ledgers/chats/split doc).
  * Removed `👥 Participants` block from `expense_tab_screen.dart`.
  * Removed "Refresh" action row from `settings_modal.dart` and cleaned up `home_screen.dart`.
  * Fixed dark mode contrast in `split_modal.dart`, `expense_tab_screen.dart`, and `splits_tab_screen.dart`.
* **Behavior Before**:
  * Deleting a split in My Splits tab left an orphaned card in chat. Deleting it in chat reversed money twice.
  * Long-pressing a split only gave Delete, not Edit.
  * Expense cards displayed all group participants.
  * Settings modal contained an unnecessary Refresh row.
* **Behavior After**:
  * Deleting a split cleanly cascades across chats, ledger, and splits collection with zero double-reversal risk.
  * Long-pressing a split provides both Edit and Delete. Editing adjusts ledgers by delta and updates all chats and expense views.
  * Expense cards focus strictly on personal details.
  * Settings modal has a clean profile, mode toggle, and logout flow.
* **Tests Executed**:
  * Static analysis: `flutter analyze` passed with 0 errors.
  * Release APK compiled (`app-release.apk`, 25.1MB).
  * Installed to physical phone `a12e2aa9` via ADB. Verified foreground launch.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261031-01`
* **Date**: 2026-10-31
* **Commit**: `613e706` (`fix try to make as current in flutter native`)
* **User Requirement**:
  * Restore `SplitModal` bottom sheet sticking to bottom edge without side/bottom gaps.
  * Fix friend selection in `HomeScreen` resetting scroll position to top and flickering.
  * Transform floating corner pills in `splits_tab_screen.dart` and `expense_tab_screen.dart` into in-card bottom extensions on long press.
  * Gray out / fade Remind button during active 30-min cooldown while maintaining toast feedback on tap.
* **Root Causes Identified**:
  * `HomeScreen` re-instantiated `friendsStream` and `friendRequestsStream` on every `setState` call during friend selection, causing stream tear-down, reconstruction, and list scroll reset.
  * `SplitModal` had container margins and border radius that caused detached floating appearance.
* **Implementation Details**:
  * Memoized `_friendsStream` and `_friendRequestsStream` in `initState()` of `_HomeScreenState`.
  * Updated `SplitModal` container layout: `alignment: Alignment.bottomCenter`, `width: double.infinity`, zero side/bottom margin.
  * Converted floating action badges in splits and expense tabs into in-card bottom expanded rows.
  * Updated `ChatBottomBar` with visual opacity fading when `_isRemindCooldown` is true.
* **Tests Executed**:
  * Physical device validation over ADB. Confirmed friend selection scroll position remains stable.

---

### Task ID: `TASK-20261103-01`
* **Date**: 2026-11-03
* **User Requirement**:
  * Eliminate the brief loading spinner flash/flicker when opening chats with existing cached messages.
* **Root Causes Identified**:
  * While Firestore offline disk cache returns documents in 15–30ms, `StreamBuilder` initializes in `ConnectionState.waiting` before emitting the cached snapshot, briefly triggering an unconstrained `CircularProgressIndicator` that appeared for a split-second before vanishing.
* **Implementation Details**:
  * Implemented `_DelayedSpinner` widget with a 200ms threshold in the chat screen.
  * Fast local storage / cache reads resolve within the threshold, rendering the message feed instantly without any spinner flash. Genuinely slow network loads exceeding 200ms display the indicator smoothly.
* **Behavior Before**:
  * Opening a chat flashed a circular spinner for 20–50ms before displaying messages, creating a jarring flicker on cold opening.
* **Behavior After**:
  * Opening a chat renders cached messages immediately with zero spinner flicker.
* **Tests Executed**:
  * Static analysis: `flutter analyze` completed with 0 errors and 0 warnings.
  * Release APK built and installed on connected physical device (`a12e2aa9`).
  * Verified and confirmed by user on device.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261103-02`
* **Date**: 2026-11-03
* **User Requirement**:
  * Push notifications were not delivering in the app when messages, splits, or money requests were sent.
  * Resolve double notifications received on older prototype clients and ensure cross-client notification delivery.
* **Root Causes Identified**:
  * Firebase Cloud Functions trigger (`onNewMessage`) was not active/deployed on Firebase Spark tier.
  * Flutter native client only listened for incoming notifications but lacked an FCM dispatch pipeline when sending messages.
  * FCM device tokens were previously written to a flat array rather than the expected subcollection document `users/{uid}/tokens/fcm`.
  * The legacy prototype dispatched data-only FCM messages, which the new native client ignored because it only inspected `message.notification`.
  * When sending with both notification and data blocks, legacy clients displayed duplicate alerts due to redundant OS and background handler presentations.
* **Implementation Details**:
  * Implemented direct Google FCM HTTP v1 dispatch in `FCMService` using Google OAuth2 RSA service account authorization and cached Bearer tokens.
  * Hooked automatic notification dispatch into `FirestoreService.addMessage` for all financial and communication types (text, splits, money requests, payment confirmations, and reminders).
  * Persisted device tokens to both `users/{uid}/tokens/fcm` and the `fcmTokens` array with automatic token refresh listeners.
  * Unified foreground and background message handlers in `FCMService` to parse both `message.notification` and data-only payloads (`message.data['title']`, `message.data['body']`).
  * Dispatched clean high-priority data payloads to ensure exactly one notification is presented across both legacy and native clients without duplicates.
  * Registered the `messages` high-importance notification channel and wired notification tap deep-linking in `MainShell`.
* **Behavior Before**:
  * No push notifications were delivered upon sending messages or splits.
  * Testing with legacy clients resulted in either zero notifications or duplicate alerts.
* **Behavior After**:
  * Instant, reliable push notifications deliver across all financial actions with sound, heads-up banners, and single-alert presentation across clients.
* **Tests Executed**:
  * Static analysis: `flutter analyze` passed with 0 errors and 0 warnings.
  * Direct FCM HTTP v1 token generation and dispatch verification via ADB and node script.
  * Physical device testing on phone `a12e2aa9` with both foreground and background notification delivery.
  * Verified and confirmed by user on device.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-01`
* **Date**: 2026-11-05
* **User Requirement**:
  * Lock app orientation strictly to portrait mode so rotating the device with system auto-rotate enabled does not turn the screen horizontal.
  * Rebuild the floating bottom navigation bar with an animated sliding stadium pill indicator matching user's design reference with zero sharp corners.
* **Root Causes Identified**:
  * `AndroidManifest.xml` lacked `android:screenOrientation="portrait"` on MainActivity, and `SystemChrome.setPreferredOrientations` was not configured in `main.dart`.
  * The bottom navbar rendered static tab buttons without an active background slider, and initial prototypes had subtle border radius clipping issues on fractional-DPI displays.
* **Implementation Details**:
  * Added `android:screenOrientation="portrait"` to `MainActivity` in `AndroidManifest.xml` and locked `DeviceOrientation.portraitUp` in `main.dart`.
  * Re-architected `MainShell` floating navbar with `LayoutBuilder`, `Stack`, and `AnimatedPositioned` using `StadiumBorder()` for both outer container and active indicator with `Curves.easeOutCubic` 260ms animation.
* **Behavior Before**:
  * Rotating the device rotated the app into landscape mode.
  * Bottom navbar had static selected states without sliding pill animation.
* **Behavior After**:
  * App is strictly locked to portrait mode.
  * Bottom navbar features a smooth, mathematically perfect stadium pill sliding between tabs.
* **Tests Executed**:
  * Static analysis: `flutter analyze` passed with 0 issues.
  * Release APK installed and verified on physical device `a12e2aa9` by user.
* **Related Commits**: `0454424`, `f433aac`.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261105-02`
* **Date**: 2026-11-05
* **User Requirement**:
  * Home Screen Search: When searching friends, top summary/UPI cards and keyboard consume all screen clearance, leaving no room to see search results.
  * Dark Mode Skeletons: Loading placeholder cards on Home Screen flashed white on app startup.
  * Chat Header in Dark Mode: Top bar remained dark; user requested white header with black text in dark mode.
  * Chat Modals & UPI Copy: Request Money, Partial Pay, Cash settle modals had invisible inputs/text in dark mode; UPI Copy button had white icon and text on a white button.
* **Root Causes Identified**:
  * Home screen layout did not conditionally collapse `HomeHeader` and `SummaryBar` when search was active, and floating split bar overlapped keyboard.
  * Skeletons in `_buildLoadingSkeletons` used hardcoded light colors (`#F0F0F0`).
  * Chat app bar background was fixed dark in both modes.
  * Modal input fields used hardcoded `fillColor: Color(0xFFF7F8FC)` with dark text, clashing with dark backgrounds. `PaymentAppSheet` had white text/icon hardcoded on an ElevatedButton that turned white in dark mode.
* **Implementation Details**:
  * Collapsed `HomeHeader`, `SummaryBar`, and floating `SelectionBottomBar` when `_showSearch` is active. Added dedicated top search bar under safe area with AutoFocus and Cancel button. Hidden floating navbar when keyboard is open (`viewInsets.bottom == 0`).
  * Updated home skeletons to theme-aware styling (`0xFF141416` with dark border in dark mode).
  * Inverted chat top app bar in dark mode to pure white with black typography, black back button, and high-contrast Settle action button.
  * Re-themed all chat modals (Request Money, Partial Pay, Cash Settle, Split Delete Reason) with dark containers, `0xFF1E1E24` input fills, white text, and high-contrast primary buttons. Fixed UPI Copy button text/icon to be visible in dark mode.
* **Behavior Before**:
  * Searching friends left <100dp visible space due to headers, keyboard, and bottom bars.
  * Dark mode flashed white skeleton cards on launch.
  * Chat header was dark in dark mode.
  * Chat modal inputs and UPI copy button had unreadable or invisible text in dark mode.
* **Behavior After**:
  * Searching friends collapses all headers and floating bars, providing full screen height for search results.
  * Skeletons smoothly load with dark placeholder containers.
  * Chat header is clean white in dark mode.
  * All chat modals and UPI copy buttons have high-contrast text, borders, and controls in both themes.
* **Tests Executed**:
  * Static analysis: `flutter analyze` completed with 0 errors and 0 warnings.
  * Release APK built and installed on connected phone `a12e2aa9`.
  * Verified and confirmed by user on device.
* **Remaining Limitations**: None.


---

### Task ID: `TASK-20261111-01`
* **Date**: 2026-11-11
* **User Requirement**:
  - Adjust the clearance of the floating `+ EXPENSE` pill button above the bottom navbar in the Expense tab to match the `CREATE SPLIT` button clearance (8px).
  - Replace the generic circular receipt icons with custom detailed SVGs for both light and dark modes, preserving original red top and stamp fills without background circles, scaled to 70% size (~27px).
  - Integrate custom SVG logout icons into settings and profile screens.
  - Fix uneven expense card heights caused by creator name and date wrapping; move date to a dedicated third row with ellipsis truncation for creator names.
  - Convert expense card expansion to a single-card accordion that automatically collapses when tapping outside, switching tabs/sub-tabs, or navigating months.
  - Fix the bottom masking gradient shield in `MainShell` so that `CREATE SPLIT` and `+ EXPENSE` buttons sit 100% on top of the gradient with zero transparent bleed or haziness.
* **Root Causes & Design**:
  - `ExpenseTabScreen`'s Scaffold body was wrapped in `SafeArea` without `bottom: false`, which caused `MediaQuery.of(context).padding.bottom` to be double-counted in floating button positioning.
  - Previous receipt icon rendering wrapped generic Material icons inside circular containers; custom SVGs were missing crisp mode-specific styling.
  - The creator name and date shared the same row (`by [Name] · [Date]`), forcing cards with longer names onto two wrapped lines and causing irregular card heights.
  - The bottom masking shield in `MainShell` had `height = navbar_bottom + 64 + 16`, extending 16px above the navbar and 8px over the bottom of the floating buttons in the layer stack.
* **Implementation Details**:
  - Added `bottom: false` to `SafeArea` in `ExpenseTabScreen` and positioned `+ EXPENSE` at `(padding.bottom > 0 ? padding.bottom + 6 : 10) + 64 + 8`.
  - Added custom vector SVGs (`receipt.svg` & `receipt_light.svg`, `logout.svg` & `logout_light.svg`) with original fills. Sized receipt icon directly on expense cards to 27px without enclosing circular containers.
  - Restructured expense card text into 3 clean rows: 1) Split Name, 2) Creator Name with ellipsis, 3) Date.
  - Replaced multi-card expansion with single `_expandedExpenseId` string and auto-collapse handlers on background tap, tab switch, and month change.
  - Removed the `+ 16` overhang from the bottom masking shield height in `MainShell` so it stops precisely at the top edge of the navbar, placing floating buttons 100% cleanly above the gradient.
* **Behavior Before**:
  - `+ EXPENSE` button had excessive clearance above navbar.
  - Expense cards had uneven heights and generic icons inside circular containers.
  - Bottom edge of floating buttons had transparent gradient haze.
* **Behavior After**:
  - Floating buttons have uniform 8px clearance and sit 100% above the gradient.
  - All expense cards have identical compact heights with custom receipt SVGs.
* **Tests Executed**:
  - Static analysis: `flutter analyze` completed with 0 errors and 0 warnings.
  - Release APK built and installed on connected phone `a12e2aa9`.
  - Verified and confirmed by user on device.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261111-02`
* **Date**: 2026-11-11
* **User Requirement**:
  - In Payment App Sheet, reduce excessive vertical height: move payment amount to the top header, reduce button heights, reduce padding around QR code without changing QR size, reduce inter-button gaps, and display the Save QR button cleanly.
  - In Personal Receive Payment QR sheet, fix bug where selecting "Custom Amount" and typing hid the input field under the soft keyboard.
  - Update UPI transaction note message from "SplitPay" to "Split Payment" when scanning QR codes in Google Pay, PhonePe, Paytm, etc.
* **Root Causes & Design**:
  - `PaymentAppSheet` stacked payment amount, Save QR pill, UPI ID, Google Pay button, and Copy UPI button vertically with large padding and gaps, pushing the bottom button into the system gesture bar.
  - `UserQrSheet` bottom sheet padding lacked `MediaQuery.of(context).viewInsets.bottom`, causing the soft keyboard to cover the custom amount input field at the bottom of the sheet.
  - UPI payment URI string had hardcoded `&tn=SplitPay`.
* **Implementation Details**:
  - In `PaymentAppSheet`: moved amount into header row below friend name, reduced `SplitQrView` vertical padding to `EdgeInsets.symmetric(horizontal: 10, vertical: 6)` while preserving 180px QR size, paired UPI ID and Save QR button side-by-side in a symmetrical twin-pill row, reduced button vertical padding from 14 to 10px, reduced button icon sizes from 36 to 30px, and reduced gaps between buttons.
  - In `UserQrSheet`: added `MediaQuery.of(context).viewInsets.bottom` to bottom padding so the modal automatically shifts above the software keyboard, added `_scrollController` to auto-scroll to the custom amount field when selected, and mirrored typing in real-time in the large amount display above the QR.
  - In `PaymentAppSheet` and `UserQrSheet`: updated UPI note parameter (`&tn=...`) to URL-encoded `"Split Payment"`.
* **Behavior Before**:
  - Payment modal sheet had tall vertical dimensions crowding the screen.
  - Typing custom amounts in personal QR sheet was obscured by the keyboard.
  - QR scan in UPI apps showed note "SplitPay".
* **Behavior After**:
  - Payment modal sheet has ~100px reduced vertical height with symmetrical twin utility pills.
  - Custom amount input field is immediately visible above keyboard with auto-scroll and real-time amount mirroring.
  - QR scan displays note "Split Payment".
* **Tests Executed**:
  - Static analysis: `flutter analyze` passed with 0 issues.
  - Release APK compiled (`flutter build apk --release`) and stream-installed to device `a12e2aa9`.
  - Verified and confirmed by user on device.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261111-03`
* **Date**: 2026-11-11
* **User Requirement**:
  - Fix "Did you pay?" confirmation dialog bug: When user opens payment sheet and leaves the app (to copy UPI, scan QR directly with another phone, save QR, or switch to an external UPI app) and then returns to SpiltPay, the app must ask for confirmation: "Did you send the payment? ₹[amount] to [friendName]".
  - Fix Google Pay QR sharing failure: When sharing QR code to Google Pay, Google Pay was failing with "Can't recognize QR code" for longer UPI IDs.
* **Root Causes & Design**:
  - `pendingPayConfirm` flag was previously only written in `onPaymentDispatched` when specific buttons were tapped, but never when tapping the UPI ID pill directly, when scanning QR from screen, or when switching away from the open sheet.
  - In `MainShell._checkPendingConfirm()`, open modal bottom sheets or dialogs remained on top of the root navigator, visually occluding the confirmation dialog beneath them.
  - For Google Pay sharing, `_generateQrBase64()` previously generated a 300x300 PNG with a 100% transparent background and 0px quiet zone (margin). Google Pay's image decoding pipeline treated transparent pixels as dark/indeterminate. For longer UPI IDs with higher module density, outer finder pattern modules touched image edges, preventing ML Kit corner detection. Additionally, passing `EXTRA_TEXT` alongside `EXTRA_STREAM` confused Google Pay's receiver.
* **Implementation Details**:
  - In `chat_screen.dart`: Immediately writes `pendingPayConfirm` to `SharedPreferences` with timestamp as soon as `_openPaymentSheet()` opens.
  - In `payment_app_sheet.dart`: Implemented `WidgetsBindingObserver` lifecycle tracking. Added `_markActionTaken()` callback on UPI ID copy and picker opening; only removes `pendingPayConfirm` if sheet was explicitly dismissed without any action and without ever leaving the app.
  - In `main_shell.dart`: In `_checkPendingConfirm()`, calls `rootNav.popUntil((route) => route.isFirst)` so all open modal sheets or dialogs are cleanly dismissed and the confirmation dialog is immediately visible in the foreground. Added backdrop and Android back-button tap handlers to gracefully dismiss with `_handleConfirmAnswer(false)`. Added `_openChatForFriendUid(friendUid)` when confirming payment.
  - In `payment_app_sheet.dart` (`_generateSimpleQrBase64`): Generates a pure 600x600 ISO/IEC standard black square QR code on a 100% solid white canvas with a 48px Quiet Zone margin and error correction level `M` (no center logo, no circular dots, no red styling) dedicated for Google Pay scanner.
  - In `MainActivity.kt`: Updated `shareQRToApp` to use `type = "image/*"`, sets `ClipData.newUri(contentResolver, "QR Code", uri)`, grants URI read permissions across all matching intent receiver activities, and suppresses `EXTRA_TEXT` when sharing directly to Google Pay.
* **Behavior Before**:
  - Leaving app from payment sheet did not prompt "Did you pay?" on return.
  - Sharing to Google Pay produced "Can't recognize QR code" on longer UPI IDs.
* **Behavior After**:
  - Any payment action or app switch from payment sheet prompts "Did you send the payment?" on return.
  - Sharing to Google Pay opens scanner directly and recognizes standard QR code instantaneously.
* **Tests Executed**:
  - Static analysis: `flutter analyze` passed with `No issues found!`.
  - Release APK built and installed on OnePlus 12R (`a12e2aa9`).
  - Physical device testing confirmed both "Did you pay?" confirmation prompt and Google Pay QR sharing. Approved by user.
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261111-04`
* **Date**: 2026-11-11
* **User Requirement**:
  - Implement a new Home screen sorting algorithm: friends with pending balances (`to pay` or `gets back`) must always stay at the top. Settled friends (`₹0.00`) should only appear in the top group if their last message or read interaction was within the last 2 hours (TTL); after 2 hours of inactivity with zero balance, settled friends must automatically drop below all pending payment friends.
  - Ensure the sorting algorithm works seamlessly when notifications arrive in the background or foreground, displaying sorted data with zero shuffling.
* **Root Causes & Design**:
  - `FirestoreService.sortHomeFriends()` previously sorted friends strictly by unread status, then latest message timestamp descending, and then alphabetically. A friend who was fully settled (₹0.00) but had messaged more recently than friends with pending balances (such as Aakash Dobariya who had ₹0.00 and was inactive for 7 days) stayed near the top of the Home screen, pushing friends with actionable pending money (Darshit, Marveen, Prince) further down.
  - Furthermore, `UnreadService` did not track when a chat was last read (`lastReadSeconds`), did not expose its broadcast stream controller for real-time notification push updates, and `MainShell` did not reload preferences on `AppLifecycleState.resumed`, which could cause list order delay when resuming after background notifications.
* **Implementation Details**:
  - In `unread_service.dart`: Added `lastReadSeconds` to `UnreadState` and persisted it in SharedPreferences (`last_read_map_cache`). In `loadFromPrefs()`, added `await prefs.reload()`, updated `_cachedState`, and notified the active watcher stream controller. In `updateFromNotification()`, added immediate broadcast emission to `watchUnread` and in-memory cache update.
  - In `firestore_service.dart`: Updated `sortHomeFriends(friends, [unreadState, ledgerMap])` with the 2-group priority comparator:
    1. Unread incoming messages (highest priority, always at top).
    2. Top Group: Friends with pending balance (`|balance| >= 0.009`) OR active within the last 2 hours (`(nowSec - activeSec) < 7200` where `activeSec = max(lastMsgSec, lastReadSec)`).
    3. Bottom Group: Settled friends (`|balance| < 0.009`) whose last interaction was older than 2 hours.
    4. Within each group: Sorted by latest message timestamp descending, then alphabetically.
  - In `home_screen.dart`: Connected `ledger` from `_ledgerStream` into `sortHomeFriends(friends, unreadState, ledger)`.
  - In `main.dart`: Reordered `loadLedgerFromPrefs()` before `loadFriendsFromPrefs()` to ensure memory cache is primed on cold start frame 0.
  - In `main_shell.dart`: Added `UnreadService.instance.loadFromPrefs()` on `AppLifecycleState.resumed` to synchronize any background notifications upon resuming.
  - In `fcm_service.dart`: Added `await prefs.reload()` in `firebaseMessagingBackgroundHandler`, and hooked `updateFromNotification` in `onMessageOpenedApp`, `getInitialMessage`, and `onDidReceiveNotificationResponse`.
* **Behavior Before**:
  - Settled friends with zero balance remained above pending money friends indefinitely if their latest message was newer.
  - Resuming the app could experience delayed re-sorting until network sockets reconnected.
* **Behavior After**:
  - Pending payment friends always remain at the top. Settled friends drop down after 2 hours of inactivity.
  - Incoming background/foreground notifications update the order instantly with zero shuffling on frame 0 or resume.
* **Tests Executed**:
  - Static analysis: `flutter analyze` passed with `No issues found!`.
  - Release APK built and installed on OnePlus 12R (`a12e2aa9`).
  - Physical device screen capture confirmed live sorting: Aakash Dobariya moved down to position #6 below all pending friends (tester 1, Darshit Poshiya, Marveen Bhuva, Prince Gaudani).
  - Verified and confirmed by user on device.
* **Related Git Commit**: `980c091`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261111-05`
* **Date**: 2026-11-12
* **User Requirement**:
  - Overhaul the Expense tab architecture: replace the legacy transactions list with a dedicated two-way segmented toggle between "Expenses" (clean personal spending feed) and "Statistics" (monthly/yearly analytics and category breakdown).
  - Add category management with 9 predefined categories (Food & Dining, Fuel & Travel, Rent & Living, Entertainment, Shopping, Study & Work, Bills & Utilities, Health & Medical, General / Others) plus custom categories.
  - Ensure group splits can have personal custom names and categories without altering the group split or other friends' views.
  - Card icon rules: Uncategorized expenses display the themed `receipt` icon; categorized expenses display their category icon at the start.
  - Prevent accidental touches: Category tags inside the card must be non-clickable display chips.
  - Fresh split prompts: Splits arriving within 3 days without a category display a clean, red-bordered "Set Category" button.
  - Statistics tab: Classic two-column summary card (Month Total | Divider | Year Total) with 4px red left border, expense count with themed receipt icon, multi-segment progress bar, and category breakdown.
  - Toggle switch: Native sliding segmented control with a visible tray, animated sliding indicator pill, and high-contrast text.
  - Splitting animation: Long-pressing an expense card stretches the floating button horizontally like clay, non-linear hourglass waist thins into a neck, snaps into two separate pills ([EDIT] and [DELETE] with bucket emoji and full red background), and bounces far apart with damped spring physics before settling.
  - Normalization: Deselecting, switching tabs, changing dates, or tapping outside must immediately normalize the button back to `+ EXPENSE`.
* **Root Causes & Design**:
  - Previously, `_combineLatest2` in `FirestoreService` used a single-subscription stream controller. Navigating between Expenses and Statistics tabs unmounted the StreamBuilder, cancelled the subscription, and re-subscribed, triggering `Bad state: Stream has already been listened to` and rendering a blank gray screen.
  - Switching tabs changed `_activeTab` and reset `_selectedExpense = null`, but did not reset `_splitController`, leaving the button in a split state until tapped.
  - Category tags in expense cards were wrapped in `GestureDetector`, causing accidental popups when users tapped cards to expand.
  - The splitting animation had linear notch corners with sharp vertex entries, and lacked tactile spring physics and clay-stretching anticipation.
* **Implementation Details**:
  - In `expense_category.dart`: Created `ExpenseCategory` data model with 9 predefined categories, colors, icons, and emojis.
  - In `expense_model.dart`: Added category and custom name support for personal expense tracking.
  - In `firestore_service.dart`: Converted `_combineLatest2` to `StreamController<R>.broadcast(...)` and cleanly managed cancellation to eliminate single-subscription re-listen collisions.
  - In `main.dart`: Configured global error logging and custom ErrorWidget to prevent unhandled gray screen states.
  - In `expense_tab_screen.dart`:
    - Lifted `StreamBuilder<List<ExpenseModel>>` to the parent level to share stream data seamlessly across Expenses and Statistics.
    - Implemented `FluidSplitPainter` with $C^1/C^2$ continuous cubic beziers (horizontal entry/exit tangents `dy = 0` / `dy = h`) simulating clay stretch, neck thinning, snap, and damped spring recoil bounce (`currentGap` overshoots up to 24px and settles at 12px).
    - Reduced controller duration to 440ms (15% faster).
    - Built `_buildToggleSwitch`: visible tray (`#1E1E24` dark, `#E5E5EB` light), `AnimatedAlign` sliding indicator pill, and crisp off-white text (`#DDDDDD` in dark mode).
    - Formatted "Set Category" button with red border (`AppColors.brandRed`), subtle tint, and centered bold text without subtitle clutter.
    - Set leading card icon to category emoji for categorized items and themed `receipt` icon for uncategorized items.
    - Connected `_splitController.reset()` on tab switches, MonthYearNav date changes, and tap-outside gestures to guarantee immediate button normalization.
* **Behavior Before**:
  - Expense tab contained a redundant transactions feed.
  - Switching between Expenses and Statistics caused stream subscription crashes.
  - Long-press button split was abrupt and persisted when navigating between tabs.
  - Category tags intercepted card taps accidentally.
* **Behavior After**:
  - Expenses tab provides clean personal expense tracking with custom names and categories.
  - Statistics tab provides monthly/yearly spending analytics and category breakdown with 0 crashes.
  - Floating action button features a clay stretch, snap, and spring-bounce animation with zero sharp corners.
  - Toggle switch has a visible tray with an animated sliding indicator pill.
  - Button state normalizes immediately on tab switches, date changes, or tapping outside.
* **Tests Executed**:
  - Static analysis: `flutter analyze` completed with `No issues found!`.
  - Release APK built and installed on OnePlus 12R (`a12e2aa9`).
  - Physical device screen captures and video analysis verified:
    1. Clay stretch, snap, and spring-bounce animation.
    2. Button normalization on tab switch.
    3. Sliding toggle switch in dark and light modes.
    4. Unclickable category display chip.
    5. Red-bordered "Set Category" button.
    6. Category icon and receipt icon assignments.
  - Approved and confirmed by user.
* **Related Git Commit**: `96d3aa8`
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261125-01`
* **Date**: 2026-11-25
* **User Requirement**:
  - Implement Split Color Identifiers in Split Creation wizard and My Splits tab:
    - In split preview: add an Identifier selector with an `Identifier (Optional)` header and `ⓘ` info button on line 1, and 6 vibrant selectable color dots on line 2 (no text around colors). Tapping a dot toggles selection.
    - In My Splits tab: render the selected identifier color as a circular dot at the bottom right corner of each split card.
    - Interactive Guide Sheet: Tapping `ⓘ` opens an animated guide sheet with a live demo showing 4 split cards, selecting matching yellow splits, and having the floating `TOTAL (2)` pill appear after selection.
    - Fix guide sheet safe area / camera notch overlap: prevent the sheet from extending under the phone camera punch-hole and status bar icons.
    - Fix card corner radius: ensure mini split cards in the demo have genuinely rounded corners (`16px`) instead of sharp rectangles.
    - Total button behavior: floating TOTAL button appears with bounce animation only after the matching yellow splits are selected.
* **Root Causes & Design**:
  - In Flutter, `BoxDecoration` cannot round corners when `border: Border(...)` has non-uniform side widths (e.g. `left: 3.5, top: 0.5`), causing the card to draw sharp 90-degree corners. Resolved by applying uniform `Border.all` on the card container with `clipBehavior: Clip.antiAlias` and rendering the left accent bar via an internal child widget.
  - `showModalBottomSheet` with unconstrained height pushed the sheet up to `y=0`, colliding with the device status bar clock, network icons, and camera punch hole. Resolved by setting `maxHeight: screenHeight * 0.86` and enabling `useSafeArea: true`.
  - Floating TOTAL button needed to dynamically pop in only after yellow split selection occurred to clearly communicate the multi-select calculation workflow to the user.
* **Implementation Details**:
  - In `split_model.dart`: Added `identifierColor` field (String, default `''`) with Firestore serialization/deserialization and backwards compatibility.
  - In `firestore_service.dart`: Updated `updateSplitCascade` to accept and persist `identifierColor` in split documents.
  - In `split_modal.dart`:
    - Created `_buildIdentifierSection`: `Identifier (Optional)` on the left with `ⓘ` info button on the right; horizontal row of 6 vibrant color dots (Coral Red, Amber Gold, Emerald Green, Ocean Cyan, Royal Blue, Violet Purple).
    - Added `_IdentifierGuideSheet` with `maxHeight: screenHeight * 0.86`, `useSafeArea: true`, drag handle, and structured 3-step explanation.
    - Built `_buildAnimatedDemo` with a 5000ms loop: idle state -> Card 1 (Yellow) selects -> Card 3 (Yellow) selects -> floating `TOTAL (2)` pill animates in with `Curves.easeOutBack` -> reset.
    - Updated `_buildDemoMiniCard` to use uniform `Border.all`, `Clip.antiAlias`, and an inner `3.5px` red indicator strip to guarantee smooth rounded corners.
  - In `splits_tab_screen.dart`: Added `_buildIdentifierDot` rendering the identifier color dot at the bottom-right of split cards.
* **Behavior Before**:
  - Splits had no visual color categorization.
  - Users had to manually scan and remember which splits belonged to a specific trip or event to calculate totals.
* **Behavior After**:
  - Users can assign an optional color identifier to any split during creation.
  - Split cards in My Splits display the colored dot at the bottom right.
  - Interactive animated guide clearly demonstrates how to spot and calculate totals for color-coded splits.
* **Tests Executed**:
  - Static analysis: `flutter analyze` completed with `No issues found!`.
  - Release APK built and installed on OnePlus 12R (`a12e2aa9`).
  - Tested on device: verified safe area clearance below camera cutout, rounded corners on demo cards, animated TOTAL button pop-in after selection, color dot selection during split creation, and dot rendering in My Splits tab.
  - User confirmed and verified.
* **Related Git Commit**: `6857893`
* **Remaining Limitations**: None.


---

### Task ID: `TASK-20261127-01`
* **Date**: 2026-11-27
* **User Requirement**:
  - Plan and execute a production-grade CI/CD and release distribution architecture suitable for DevOps career applications.
  - Resolve cloud billing concerns, establishing a strict $0.00 footprint with bank-side and Google Cloud budget safety controls.
  - Avoid Google Play Store $25 fee and 14-day closed testing hurdles by establishing a self-hosted Over-The-Air (OTA) distribution pipeline:
    - Build an isolated, minimalist, high-converting download landing page ready for 1-click Vercel deployment.
    - Rebrand entirely to SplitIt with official app icon and signature Red (`#FF2040`), Crisp White, and Obsidian Black palette.
    - Implement an in-app OTA update service in Flutter (`spilt_native`) supporting both soft and forced update dialogs with direct APK download.
    - Create a multi-stage GitHub Actions CI/CD workflow with automated quality gates (`flutter analyze`), release compilation, and gated Continuous Delivery with human approval.
* **Root Causes & Architectural Design**:
  - Commercial app stores introduce unnecessary annual fees, testing friction, and delays for peer/college internal distribution. An OTA release pipeline gives instant distribution control.
  - Binary updates in Android outside of Google Play Archive Patcher require full APK downloads; for a 22MB native Flutter binary on 4G/5G, this downloads in 2-4 seconds cleanly without session loss.
  - Decoupling landing page assets into an isolated `landing-page/` directory allows zero-config Vercel hosting with permanent asset links directly to GitHub Releases.
* **Implementation Details**:
  - In `landing-page/`:
    - Created `index.html`, `style.css`, and `script.js` featuring single-card hero, SplitIt official branding, dynamic version telemetry, permanent direct download button, and mobile QR code.
    - Added `vercel.json` and `version.json` for remote manifest querying and Vercel routing.
  - In `spilt_native/lib/data/services/update_service.dart`:
    - Implemented `UpdateService` singleton querying remote `version.json` and GitHub Releases API with 2-hour throttling.
    - Added semantic version comparison and dark-mode `_showUpdateModal` supporting both soft (`Later` + `Update Now`) and forced updates (`PopScope(canPop: false)`).
  - In `spilt_native/lib/presentation/navigation/main_shell.dart`:
    - Integrated post-frame background update check in `initState()`.
  - In `.github/workflows/release.yml`:
    - Built 3-stage GitHub Actions workflow: CI quality gate (`flutter analyze`), ARM64 release compilation, and gated production release publication.
* **Behavior Before**:
  - App had no automated release distribution or update detection mechanism outside manual APK sharing.
  - No public web presence or permanent download URL for onboarding new users.
* **Behavior After**:
  - New users download the latest APK directly from a dedicated Vercel landing page via web or QR scan.
  - Existing users automatically receive non-intrusive update dialogs on app launch whenever a newer build is released.
  - Entire release lifecycle is governed by an automated, gated GitHub Actions CI/CD pipeline.
* **Tests Executed**:
  - Static analysis: `flutter analyze` completed with `No issues found! (ran in 111.0s)`.
  - Compiled release APK (`assembleRelease`, 28.5MB).
  - Physical Device Validation: Stream-installed via ADB to connected OnePlus 12R (`a12e2aa9`) and verified execution.
  - Web & Responsiveness: Validated on `http://localhost:8080` with browser subagent across desktop (1280x800) and mobile (390x844) viewports with 0 layout overflow and 0 console errors.
* **Related Git Commit**: (Pending)
* **Remaining Limitations**: None.

---

### Task ID: `TASK-20261128-01`
* **Date**: 2026-11-28
* **User Requirement**:
  - Refine the landing page typography (`Split It` spacing and red accents), disable accidental mobile pinch-zoom, remove the desktop QR code box, and point downloads directly to `SplitIt.apk`.
  - Simplify the Flutter in-app OTA update modal (`UpdateService`) to show concise messaging, soft vs. forced update handling, live downloaded/remaining MB progress, and a reliable `"Install Now"` button.
  - Resolve Android / OxygenOS installer failures (`INSTALL_FAILED_VERIFICATION_FAILURE`, `AppLock` fingerprint collision, infinite loading / unresponsive `"Install Now"` button) and post-update recurring update prompt loops.
  - Separate CI quality checks from manual CD release triggers in GitHub Actions, rename release assets to `SplitIt.apk`, and bump app/manifest version to `1.0.3+7` for OTA testing.
* **Root Causes & Architectural Design**:
  - `UpdateService` previously hardcoded `currentVersion = '1.0.0'` instead of reading the installed package version dynamically from Android's `PackageManager`, causing already-updated builds to keep showing the update prompt and leave stale APKs cached.
  - `Directory.systemTemp` on Android maps to `code_cache/`, outside standard `<cache-path>` `FileProvider` scopes unless explicitly routed through `cacheDir` and configured in `qr_file_paths.xml`.
  - Automatically invoking `startActivity` immediately on download completion collided with OxygenOS App Lock (`AppUnlockPasswordActivity`) and security verifiers, causing `"App not installed."` errors; stalled `PackageInstaller` tasks in Recents also blocked retries without `FLAG_ACTIVITY_CLEAR_TASK`.
  - Launching `InstallApk` with `versionCode <= installedVersionCode` triggered OS verification rejection (`statusCode=-22`); pre-validating APK archive metadata on the native side prevents invalid OS prompts.
  - `.github/workflows/release.yml` previously gated `build-release-apk` on `ci-quality-gate` during `workflow_dispatch` and used `github.ref_name` unconditionally for tag naming, while naming the asset `app-release.apk`.
* **Implementation Details**:
  - In `landing-page/`: Updated `index.html`, `style.css`, `script.js`, and `version.json` for **`Split It`** rebranding, red hero headline specificity fix (`.hero-title.highlight-red`), locked zoom viewport, direct `SplitIt.apk` download link, and `v1.0.3` (`versionCode: 7`) manifest prep.
  - In `spilt_native/android/`: Updated `AndroidManifest.xml`, `qr_file_paths.xml`, `SplitItFileProvider.kt`, and `MainActivity.kt` with `REQUEST_INSTALL_PACKAGES` queries, `.apk` MIME mapping, native version/permission handlers (`getAppVersion`, `getApkVersion`, `canInstallPackages`, `cleanUpUpdateApk`), world-readable APK staging under `cacheDir/updates/`, explicit URI grants + `ClipData`, pre-launch archive/versionCode validation, and `FLAG_ACTIVITY_NEW_TASK | FLAG_ACTIVITY_CLEAR_TASK`.
  - In `spilt_native/lib/data/services/update_service.dart` & `main_shell.dart`: Replaced static version string with live OS package version lookup, relative download URL resolution with local/release fallbacks, throttled chunked progress UI, versioned cached APK cleanup, lifecycle observer (`WidgetsBindingObserver`) permission/state refresh, and removed auto-launch after download so installation triggers strictly on `"Install Now"`.
  - In `spilt_native/pubspec.yaml`: Bumped build version to `1.0.3+7` for OTA testing against devices on `1.0.2+6`.
  - In `.github/workflows/release.yml`: Restricted `ci-quality-gate` to branch pushes/PRs, removed redundant CI dependency from CD jobs, fixed `workflow_dispatch` `tag_name` evaluation, and renamed uploaded/published release artifact to `SplitIt.apk`.
* **Behavior Before**:
  - App kept prompting to update after installation due to hardcoded `currentVersion`; automatic post-download launch clashed with device biometric lock and stalled on retry; manual workflow runs re-ran CI analysis and published `app-release.apk`.
* **Behavior After**:
  - Client compares against native installed `versionName`/`versionCode` and deletes old cached APKs when current; downloads complete cleanly and wait for manual `"Install Now"` tap with valid pre-checked APK intent flags; CD dispatches compile and publish `SplitIt.apk` directly.
* **Tests Performed**:
  - Static analysis: `flutter analyze` passed with `No issues found!`.
  - Release compilation: `flutter build apk --release --target-platform android-arm64` built `app-release.apk` (`28.5MB`).
  - Physical device validation: Installed `1.0.2+6` via ADB on OnePlus 12R (`a12e2aa9`) and confirmed clean launch to Home screen with zero recurring update dialog; live `1.0.2 → 1.0.3` CI/CD release verification pending user test after push.
* **Related Git Commit**: `190e1c4` (landing page), `28d2452` (OTA & native installer fixes, `v1.0.3+7`), `4b38323` (CI/CD release pipeline)
* **Remaining Limitations**: Live `1.0.3+7` OTA download check requires pushing the release or serving `version.json` / `SplitIt.apk` from a publicly reachable host if the GitHub repository remains private.
