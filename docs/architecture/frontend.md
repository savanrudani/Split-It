# Frontend Architecture (Flutter Native)

The production mobile client is located in `spilt_native/`. It is structured according to **Clean Architecture** principles, maintaining strict separation between presentation, domain models, and data services.

---

## 1. Directory Structure

```text
spilt_native/lib/
├── main.dart                          # Application entry point, Firebase init, theme bootstrapping
│
├── core/                              # Shared foundation layer
│   ├── theme/
│   │   ├── app_colors.dart            # Standard colors, gradients, light/dark palette
│   │   └── app_theme.dart             # ThemeData configs & ThemeController (light/dark mode toggle)
│   ├── utils/
│   │   ├── avatar_utils.dart          # Deterministic avatar color generation from names
│   │   ├── chat_id.dart               # Symmetrical pair hash: [uid1, uid2].sort().join('_')
│   │   ├── formatters.dart            # Currency (₹), date, and relative timestamp formatters
│   │   └── upi_apps.dart              # Installed UPI app package names & intent builders
│   └── widgets/
│       ├── confirm_dialog.dart        # Reusable modal confirmation (centered stack overlay)
│       ├── month_year_nav.dart        # Month/year selector used in Splits and Expense tabs
│       ├── processing_overlay.dart    # Full-screen action lock to prevent double-taps
│       └── toast.dart                 # Temporary floating toast notifications
│
├── data/                              # Data access, models, and external services
│   ├── models/
│   │   ├── expense_model.dart         # Unified expense model (from custom expense or split doc)
│   │   ├── friend_model.dart          # Friend profile & connection state
│   │   ├── friend_request_model.dart  # Pending/accepted friend invitations
│   │   ├── message_model.dart         # Multi-type chat message structure
│   │   ├── split_model.dart           # Group split document entity
│   │   └── user_model.dart            # User profile, contact info, and multiple UPI VPAs
│   └── services/
│       ├── auth_service.dart          # Firebase Auth, Google Sign-In, and user profile creation
│       ├── contacts_service.dart      # Device contacts reader & 10-digit phone normalization
│       ├── fcm_service.dart           # FCM token registration & background push handling
│       ├── firestore_service.dart     # Comprehensive Firestore data access object (DAO)
│       └── unread_service.dart        # Real-time unread message counts & read receipts
│
└── presentation/                      # UI layer
    ├── navigation/
    │   └── main_shell.dart            # Bottom navigation container (Home, Splits, Expense)
    └── screens/
        ├── login/login_screen.dart    # Google One-Tap & Email login UI
        ├── home/                      # Dashboard: friend list, running balances, settings
        ├── chat/                      # P2P settlement chat, payment cards, actions
        ├── split/                     # Group split modal, items list, calculator
        ├── splits_tab/                # Monthly splits history, in-card edit & delete
        ├── expense_tab/               # Personal monthly expenses & transaction logs
        ├── add_friend/                # Phone search & contact discovery
        └── edit_profile/              # Name, photo, phone, and multi-UPI VPA manager
```

---

## 2. State Management & Reactivity

### 2.1 Reactive Stream Architecture
SpiltPay uses a **Stream-based reactive architecture** powered directly by Cloud Firestore real-time listeners (`.snapshots()`).
* There is no heavy external state container (like Redux or Bloc); instead, screens consume fine-grained Dart `Stream`s via `StreamBuilder`.
* State mutations directly write to Firestore; Firestore emits the updated snapshot; the UI reactively rebuilds.

### 2.2 Stream Memoization Pattern
To prevent UI flickering, scroll reset, or duplicate network queries when local state changes (e.g. selecting multiple friends on the Home Screen):
* Streams are initialized and cached inside `State.initState()` or memoized via unique composite keys.
* Example in `HomeScreen`:
  ```dart
  late Stream<List<FriendModel>> _friendsStream;
  late Stream<List<FriendRequestModel>> _friendRequestsStream;

  @override
  void initState() {
    super.initState();
    _friendsStream = FirestoreService.instance.friendsStream(widget.user.uid);
    _friendRequestsStream = FirestoreService.instance.friendRequestsStream(widget.user.uid);
  }
  ```

---

## 3. UI Component Patterns

### 3.1 Dialogs & Modals: Centered Stack Overlay vs. Bottom Sheet
* **ConfirmDialog**: Modals that require explicit confirmation (e.g., delete confirmation, logout confirmation) are rendered as **centered overlays inside a `Stack`** (`ConfirmDialog`), rather than native bottom sheets, preventing unwanted sheet dragging and providing focused modal UX.
* **SplitModal**: Rendered as an aligned bottom sheet inside a full-screen `GestureDetector` with custom rounded top borders, matching the bottom-edge design of the original web application.
* **Double-Tap Prevention**: Action buttons (like Delete, Pay, Settle, Remind) in `ChatScreen` and other screens are guarded by `_isBusy` / `_isProcessing` boolean flags and `ConfirmDialog(isLoading: ...)` / button-level spinners to reject concurrent taps while asynchronous operations are pending. Note: `ProcessingOverlay` (`core/widgets/processing_overlay.dart`) was ported from the React reference app's `global-processing-overlay` in the initial `flutter native` commit (`85a3b7f`), but was never wired into `ChatScreen` or other screens.

### 3.2 Theme System (Light & Dark Mode)
* Managed by `ThemeController.instance` (`app_theme.dart`).
* Persisted across app restarts via `shared_preferences`.
* The entire color system is defined in `AppColors` (`app_colors.dart`, updated in the monochrome overhaul):
  * Light background: `#FFFFFF`, Card: `#F7F7F8`, Muted: `#EEEEF0`, Border: `#E5E5E8`.
  * Dark background: `#000000`, Card: `#121212`, Elevated Card: `#1A1A1A`, Muted: `#1C1C1E`, Border: `#262626`.
  * Brand Accent: `#FF2040` (`brandRed`).
