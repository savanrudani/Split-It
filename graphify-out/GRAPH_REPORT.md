# Graph Report - SpiltPay_v3  (2026-11-02)

## Corpus Check
- 175 files · ~128,667 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 82 file(s) not represented in the graph (top: .xml 20, (none) 11, .css 10)

## Summary
- 1861 nodes · 2513 edges · 133 communities (110 shown, 23 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 32 edges (avg confidence: 0.9)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `bf6ecb5e`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- spilt_flutter/lib/main.dart
- chat_screen.dart
- money-manager/package.json
- firestore_service.dart
- split_modal.dart
- GeneratedPluginRegistrant.swift
- message_model.dart
- home_screen.dart
- spilt_flutter/android/app/src/main/kotlin/com/spiltapp/spilt_flutter/MainActivity.kt
- expense_tab_screen.dart
- my_application.cc
- main_shell.dart
- app_colors.dart
- login_screen.dart
- App.js
- confirm_dialog.dart
- 💸 SplitPay
- record.dart
- payment_app_sheet.dart
- StatelessWidget
- splits_tab_screen.dart
- State
- add_friend_screen.dart
- auth_service.dart
- Win32Window
- splash_screen.dart
- FlutterWindow
- sync_service.dart
- user_model.dart
- hive_service.dart
- win32_window.cpp
- chat_bottom_bar.dart
- split_card.dart
- edit_profile_screen.dart
- app_theme.dart
- unread_service.dart
- payment_request_card.dart
- expense_model.dart
- firebase.js
- split_model.dart
- UserModel
- ai/README.md
- Feature Specification: In-App Chat & Financial Settlement Cards
- SplitModal
- ../../../core/utils/formatters.dart
- upi_apps.dart
- api_service.dart
- Chat.js
- TransactionsTab.js
- month_year_nav.dart
- UI UX Pro Max Skill (Design Intelligence Engine)
- example_integration.dart
- List
- friend_model.dart
- docs/README.md
- Feature Specification: Group Expense Splitting Engine
- fcm_service.dart
- utils.cpp
- functions/package.json
- Feature Specification: Personal Expense Tracker & Transaction Logs
- Home.js
- react
- friend_request_model.dart
- pending_payment_card.dart
- md5
- contacts_service.dart
- friend_card.dart
- windows/flutter/generated_plugin_registrant.cc
- ../../../core/theme/app_colors.dart
- Known Issues, Caveats & Platform Quirks
- Authentication & User Profile Management
- Data Flow, Ledger Calculations & State Synchronization
- 2. Detailed Collection Schemas
- 2. Toolchains & SDK Paths
- Feature Specification: User Identity, Friend Discovery & Connections
- Feature Specification: Notifications & Real-Time Sync
- package:cloud_firestore/cloud_firestore.dart
- money_request_card.dart
- .MessageHandler
- Frontend Architecture (Flutter Native)
- External Integrations: UPI Settlements & QR Force-Sharing
- Security, Privacy & Permission Architecture
- System Architecture Overview
- 2. Regression Testing Checklist (Mandatory for Financial Features)
- AddFriend.js
- package:flutter/material.dart
- VoidCallback
- onNewMessage
- Claude-Mem Skill (Persistent Cross-Session Memory Engine)
- 2. Deep Dive: Key Specialized Skills
- 2. Function Implementation: `onNewMessage`
- 2. Client-Side Implementation (`spilt_native/lib/data/services/fcm_service.dart`)
- Debugging Runbook (Physical Android Device & ADB)
- manifest.json
- payment_card.dart
- Git Workflow & Commit Rules
- 4-Phase Diagnostic Method
- Flutter Performance & Optimization Skill
- architecture/README.md
- 1. Native Android Release Build (`spilt_native`)
- Feature Specification: Personal Payments & Settlements
- 📚 Documentation Index
- SpiltPay — Master Agent Instructions & Operating Manual
- Coding Standards & Ponytail Principles
- Security & Privacy Rules
- Task Audit Log
- functions/index.js
- Architecture Rules & System Constraints
- Documentation Maintenance Rules
- Testing & Quality Assurance Rules
- Ponytail Skill (Minimalist Senior Developer Framework)
- @pragma
- chat_id.dart
- Documentation Maintenance Skill
- Git Commit Management Skill
- Project Understanding Skill
- Safe Code Modification Skill
- spilt_flutter
- splitit
- _IterableExt
- vercel.json
- LaunchImage.imageset/README.md
- ChatScreen

## God Nodes (most connected - your core abstractions)
1. `App()` - 33 edges
2. `Win32Window` - 21 edges
3. `chatId()` - 20 edges
4. `SplitModal()` - 19 edges
5. `react` - 18 edges
6. `firebase` - 15 edges
7. `Chat()` - 14 edges
8. `UserModel` - 13 edges
9. `FlutterWindow` - 10 edges
10. `db` - 9 edges

## Surprising Connections (you probably didn't know these)
- `2. Monorepo Structure & Technology Verification` --references--> `onNewMessage()`  [INFERRED]
  docs/architecture/system-overview.md → functions/index.js
- `2. Firebase Cloud Functions Deployment (`functions`)` --references--> `onNewMessage()`  [INFERRED]
  docs/development/deployment.md → functions/index.js
- `3.2 Modal Bottom Sheets` --references--> `SplitModal()`  [INFERRED]
  .agents/skills/ui-ux-pro-max/SKILL.md → money-manager/src/components/SplitModal/SplitModal.js
- `Task ID: `TASK-20261031-01`` --references--> `SplitModal()`  [INFERRED]
  docs/ai/task-history.md → money-manager/src/components/SplitModal/SplitModal.js
- `Task ID: `TASK-20261101-01`` --references--> `SplitModal()`  [INFERRED]
  docs/ai/task-history.md → money-manager/src/components/SplitModal/SplitModal.js

## Import Cycles
- None detected.

## Communities (133 total, 23 thin omitted)

### Community 0 - "spilt_flutter/lib/main.dart"
Cohesion: 0.03
Nodes (68): _accessToken, actionId, androidDetails, androidPlugin, body, build, _chatId, _controller (+60 more)

### Community 1 - "chat_screen.dart"
Cohesion: 0.03
Nodes (60): _approveDeleteRequest, build, _buildAppBar, _buildCashModal, _buildGroupedChatItems, _buildPartialPayModal, _buildPendingBar, _buildRequestMoneyModal (+52 more)

### Community 2 - "money-manager/package.json"
Cohesion: 0.04
Nodes (45): browserslist, development, production, dependencies, firebase, google-auth-library, qrcode, qrcode.react (+37 more)

### Community 3 - "firestore_service.dart"
Cohesion: 0.05
Nodes (37): acceptFriendRequest, addFriend, addMessage, checkPendingRequest, clearPendingPayments, _db, declineFriendRequest, deleteCustomExpense (+29 more)

### Community 4 - "split_modal.dart"
Cohesion: 0.05
Nodes (40): build, _buildModeChip, _buildParticipantInputs, _buildStepForm, _buildStepFriends, _buildStepPreview, createState, _customControllers (+32 more)

### Community 5 - "GeneratedPluginRegistrant.swift"
Cohesion: 0.06
Nodes (20): cloud_firestore, Cocoa, firebase_auth, firebase_core, firebase_messaging, Flutter, flutter_local_notifications, FlutterMacOS (+12 more)

### Community 6 - "message_model.dart"
Cohesion: 0.05
Nodes (38): allParticipants, amount, confirmedByName, confirmedByUid, createdAt, creatorShare, deletedFor, disputed (+30 more)

### Community 7 - "home_screen.dart"
Cohesion: 0.05
Nodes (30): build, _buildDeleteDialog, _buildEmptyState, _buildLoadingSkeletons, _cachedFriendUidKey, _clearSelection, createState, _deleteConfirmFriends (+22 more)

### Community 8 - "spilt_flutter/android/app/src/main/kotlin/com/spiltapp/spilt_flutter/MainActivity.kt"
Cohesion: 0.10
Nodes (3): MainActivity, MainActivity, MainActivity

### Community 9 - "expense_tab_screen.dart"
Cohesion: 0.07
Nodes (27): _activeMenuExpenseId, _activeTab, _amountController, build, _buildAddExpenseModal, _buildDetailRow, _buildExpenseContent, _buildToggleBtn (+19 more)

### Community 10 - "my_application.cc"
Cohesion: 0.09
Nodes (13): fl_register_plugins(), main(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line(), my_application_new() (+5 more)

### Community 11 - "main_shell.dart"
Cohesion: 0.07
Nodes (21): _activeChatFriend, _activeTab, build, _buildGlassBottomNav, _buildNavBtn, _checkPendingConfirm, _confirmLoading, createState (+13 more)

### Community 12 - "app_colors.dart"
Cohesion: 0.07
Nodes (25): accentPurple, AppColors, avatarColors, bgDark, bgLight, borderDark, borderLight, cardDark (+17 more)

### Community 13 - "login_screen.dart"
Cohesion: 0.07
Nodes (26): build, _buildErrorBox, _buildFeatureItem, _buildGoogleIcon, _buildProfileSetupCard, _buildSignInCard, createState, dispose (+18 more)

### Community 14 - "App.js"
Cohesion: 0.22
Nodes (21): App(), normalizePhone(), useChat(), sendPushNotification(), acceptFriendRequest(), addFriend(), chatId(), declineFriendRequest() (+13 more)

### Community 15 - "confirm_dialog.dart"
Cohesion: 0.08
Nodes (19): build, cancelText, ConfirmDialog, confirmText, iconEmoji, isDanger, isLoading, onCancel (+11 more)

### Community 16 - "💸 SplitPay"
Cohesion: 0.08
Nodes (24): 1. Authentication & Onboarding, 1. The Splitwise Problem, 2. The Google Pay / PhonePe Problem, 2. Why We Ask for Your UPI ID & How Payments Work, 3. How to Connect & Add Friends, 3. The SplitPay Solution, Architecture Diagram, Built-in Calculator (+16 more)

### Community 17 - "record.dart"
Cohesion: 0.11
Nodes (16): hashCode, operator, read, RecordAdapter, typeId, write, copyWith, createdAt (+8 more)

### Community 18 - "payment_app_sheet.dart"
Cohesion: 0.10
Nodes (19): amount, build, _buildAppPickerView, _buildManualPayView, _copied, createState, _fetchingUpi, _fetchLiveFriendUpi (+11 more)

### Community 19 - "StatelessWidget"
Cohesion: 0.10
Nodes (12): ExampleApp, RecordsScreen, SpiltApp, UserAvatar, MonthYearNav, _NavButton, AuthGate, build (+4 more)

### Community 20 - "splits_tab_screen.dart"
Cohesion: 0.10
Nodes (14): _activeMenuSplitId, build, _buildParticipantAvatar, createState, _deleteTarget, _editTarget, friends, initState (+6 more)

### Community 21 - "State"
Cohesion: 0.14
Nodes (16): _KeepAliveShell, _KeepAliveShellState, WebViewPage, _WebViewPageState, MainShell, _MainShellState, AddFriendScreen, _AddFriendScreenState (+8 more)

### Community 22 - "add_friend_screen.dart"
Cohesion: 0.10
Nodes (18): build, _buildUserRow, _contactSuggestions, createState, dispose, existingFriends, _handleSearch, initState (+10 more)

### Community 23 - "auth_service.dart"
Cohesion: 0.10
Nodes (13): _auth, AuthService, authStateChanges, currentUser, _db, getUser, _googleSignIn, instance (+5 more)

### Community 24 - "Win32Window"
Cohesion: 0.12
Nodes (10): Point, x, y, Size, height, width, Win32Window, child_content_ (+2 more)

### Community 25 - "splash_screen.dart"
Cohesion: 0.11
Nodes (14): build, _checkReady, createState, dispose, _exit, _exitCtrl, initState, _introCtrl (+6 more)

### Community 26 - "FlutterWindow"
Cohesion: 0.11
Nodes (4): FlutterWindow, flutter_controller_, FlutterWindow::FlutterWindow(), project_

### Community 27 - "sync_service.dart"
Cohesion: 0.11
Nodes (10): api, dispose, _emit, hive, _pull, _push, _status, _statusController (+2 more)

### Community 28 - "user_model.dart"
Cohesion: 0.11
Nodes (18): active, askEachTime, copyWith, createdAt, defaultApp, email, fromFirestore, fromMap (+10 more)

### Community 29 - "hive_service.dart"
Cohesion: 0.11
Nodes (15): _box, _boxName, delete, getByType, getUnsynced, init, listenable, markAllSynced (+7 more)

### Community 30 - "win32_window.cpp"
Cohesion: 0.18
Nodes (5): Scale(), Win32Window::Win32Window(), WindowClassRegistrar, class_registered_, instance_

### Community 31 - "chat_bottom_bar.dart"
Cohesion: 0.12
Nodes (14): balance, build, _buildActionButton, hasPendingPayment, isBusy, isRemindCooldown, onPartialPayTap, onPayTap (+6 more)

### Community 32 - "split_card.dart"
Cohesion: 0.12
Nodes (16): build, _buildParticipantAvatars, createState, _findPhoto, friends, isMe, message, onEdit (+8 more)

### Community 33 - "edit_profile_screen.dart"
Cohesion: 0.12
Nodes (16): _addUpiId, build, createState, dispose, _error, _handleSave, initState, _nameController (+8 more)

### Community 34 - "app_theme.dart"
Cohesion: 0.12
Nodes (9): AppTheme, darkTheme, init, instance, _isDark, lightTheme, setDark, ThemeController (+1 more)

### Community 35 - "unread_service.dart"
Cohesion: 0.12
Nodes (9): copyWith, _db, instance, lastMsgSeconds, loaded, unread, UnreadService, UnreadState (+1 more)

### Community 36 - "payment_request_card.dart"
Cohesion: 0.13
Nodes (13): MessageModel, build, isMe, message, MessageBubble, onLongPress, build, isMe (+5 more)

### Community 37 - "expense_model.dart"
Cohesion: 0.12
Nodes (14): allParticipants, createdAt, createdByName, ExpenseModel, fromCustomExpense, fromSplit, id, isCustom (+6 more)

### Community 38 - "firebase.js"
Cohesion: 0.22
Nodes (13): app, auth, firebaseConfig, isFirebaseConfigured, friendlyError(), googleProvider, isWebView(), useAuth() (+5 more)

### Community 39 - "split_model.dart"
Cohesion: 0.12
Nodes (15): createdAt, createdBy, createdByName, fromFirestore, hiddenForExpenses, id, items, note (+7 more)

### Community 40 - "UserModel"
Cohesion: 0.14
Nodes (12): UserModel, build, HomeHeader, onProfileTap, onSettingsTap, user, build, _buildRow (+4 more)

### Community 41 - "ai/README.md"
Cohesion: 0.13
Nodes (12): 1. Golden Directives, 2. The Mandatory 18-Step Workflow, AI Session Protocol & Mandatory Development Workflow, Detailed Step Requirements, AI Agent Knowledge Base & Persistent Memory, AI Documentation Index, ADR 1: Native Flutter Client (`spilt_native`) vs. WebView Hybrid Wrapper (`spilt_flutter`), ADR 2: Dynamic NPCI QR Image Force-Sharing vs. Payment Gateways / Deep Links (+4 more)

### Community 42 - "Feature Specification: In-App Chat & Financial Settlement Cards"
Cohesion: 0.13
Nodes (14): 1. Feature Purpose, 2.1 Viewing Chat & Ledger Status, 2.2 Dynamic Bottom Action Bar, 2. Complete User Flows, 3.1 Split Card (`split`), 3.2 Pending Payment Card (`pendingPayment`), 3.3 Money Request Card (`moneyRequest`), 3.4 30-Minute Reminder Cooldown (`paymentRequest`) (+6 more)

### Community 43 - "SplitModal"
Cohesion: 0.24
Nodes (12): avatarColor(), FriendAvatar(), GeneralCalc(), SplitModal(), useCalcLogic(), UserAvatar(), MONTHS, MONTHS_SHORT (+4 more)

### Community 44 - "../../../core/utils/formatters.dart"
Cohesion: 0.14
Nodes (11): build, DeleteRequestCard, isMe, message, onApprove, onDecline, onLongPress, build (+3 more)

### Community 45 - "upi_apps.dart"
Cohesion: 0.14
Nodes (10): _channel, fromJson, getInstalledUPIApps, iconAsset, name, package, shareQRToApp, shareToGPay (+2 more)

### Community 46 - "api_service.dart"
Cohesion: 0.14
Nodes (10): ApiException, ApiService, _assertOk, baseUrl, body, _headers, pullRecords, pushRecords (+2 more)

### Community 47 - "Chat.js"
Cohesion: 0.27
Nodes (12): avatarColor(), Chat(), DeleteMenu(), FriendAvatar(), MoneyRequestCard(), MsgTick(), ParticipantAvatars(), PaymentRequestCard() (+4 more)

### Community 48 - "TransactionsTab.js"
Cohesion: 0.27
Nodes (12): DatePickerField(), ExpenseItem(), ExpenseTracker(), MONTHS, MONTHS_SHORT, TransactionsTab(), useTap(), db (+4 more)

### Community 49 - "month_year_nav.dart"
Cohesion: 0.14
Nodes (12): bgColor, build, disabled, icon, kMonthsFull, kMonthsShort, month, onMonthChanged (+4 more)

### Community 50 - "UI UX Pro Max Skill (Design Intelligence Engine)"
Cohesion: 0.15
Nodes (12): 1. Core Philosophy & Design Identity, 2.1 Semantic Financial Color Tokens, 2.2 Dark Mode High-Contrast Enforcement, 2. Design Tokens & Color Palettes, 3.1 Button States & Double-Tap Prevention, 3.2 Modal Bottom Sheets, 3.3 Long-Press In-Card Actions, 3.4 Touch Targets & Ergonomics (+4 more)

### Community 51 - "example_integration.dart"
Cohesion: 0.15
Nodes (9): apiService, build, exampleMain, hiveService, init, syncService, HiveService, SyncService (+1 more)

### Community 52 - "List"
Cohesion: 0.17
Nodes (7): build, FriendRequestsSection, requests, build, onCreateSplit, selectedFriends, SelectionBottomBar

### Community 53 - "friend_model.dart"
Cohesion: 0.15
Nodes (10): addedAt, copyWith, fromFirestore, name, phone, photo, toMap, uid (+2 more)

### Community 54 - "docs/README.md"
Cohesion: 0.23
Nodes (4): Development & Operational Runbooks, Operational Index, Feature Index, SpiltPay Feature Business Logic Specifications

### Community 55 - "Feature Specification: Group Expense Splitting Engine"
Cohesion: 0.15
Nodes (12): 1. Feature Purpose, 2. Three Flexible Split Modes, 3.1 Total Only vs. By Items, 3.2 Collapsible Embedded Calculator, 3. Bill Input Options & Built-in Calculator, 4.1 Persistence & Atomicity, 4. Split Creation Flow (Step-by-Step), 5.1 In-Card Action Menu (Long-Press) (+4 more)

### Community 56 - "fcm_service.dart"
Cohesion: 0.15
Nodes (7): deleteToken, _fcm, FCMService, init, instance, _localNotifs, registerToken

### Community 57 - "utils.cpp"
Cohesion: 0.19
Nodes (4): wWinMain(), CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16()

### Community 58 - "functions/package.json"
Cohesion: 0.15
Nodes (12): dependencies, firebase-admin, firebase-functions, description, engines, node, main, name (+4 more)

### Community 59 - "Feature Specification: Personal Expense Tracker & Transaction Logs"
Cohesion: 0.17
Nodes (12): 1. Feature Purpose, 2.1 Two-Way Sub-Navigation, 2.2 Month & Year Navigation, 2. Core Capabilities, 3.1 Personal Focus (No Group Participants Display), 3. Expense Composition & Data Sources, 4. Adding Personal Expenses (`customExpenses`), 5.1 Custom Expense Deletion (+4 more)

### Community 60 - "Home.js"
Cohesion: 0.32
Nodes (10): avatarColor(), EditProfile(), EpAvatar(), UPI_APP_META, avatarColor(), FriendAvatar(), FriendCard(), Home() (+2 more)

### Community 61 - "react"
Cohesion: 0.21
Nodes (5): GoogleIcon(), Login(), ErrorBoundary, root, react

### Community 62 - "friend_request_model.dart"
Cohesion: 0.17
Nodes (11): createdAt, FriendRequestModel, fromFirestore, fromName, fromPhone, fromPhoto, fromUid, id (+3 more)

### Community 63 - "pending_payment_card.dart"
Cohesion: 0.17
Nodes (11): build, isLatestPending, isMe, isProcessing, message, onLongPress, onNotReceived, onReceived (+3 more)

### Community 65 - "md5"
Cohesion: 0.31
Nodes (10): RFC-1321, gravatarUrl(), md5(), bitRotateLeft(), md5cmn(), md5ff(), md5gg(), md5hh() (+2 more)

### Community 66 - "contacts_service.dart"
Cohesion: 0.18
Nodes (7): _cache, contactName, ContactsService, DeviceContactUser, fetchContactUsers, instance, user

### Community 67 - "friend_card.dart"
Cohesion: 0.18
Nodes (10): FriendModel, balance, build, friend, FriendCard, hasUnread, isSelected, onLongPress (+2 more)

### Community 69 - "../../../core/theme/app_colors.dart"
Cohesion: 0.20
Nodes (8): build, createState, _display, _evalMath, _expr, _justEvaled, _open, _press

### Community 70 - "Known Issues, Caveats & Platform Quirks"
Cohesion: 0.20
Nodes (9): 1.1 Keystore Fingerprint Synchronization, 1. Authentication & Google Sign-In, 2.1 Post-Notification Permission, 2.2 Contacts Permission, 2. Android 13+ (API 33+) Runtime Permissions, 3.1 Non-Creator Split Deletion, 3.2 Offline Ledger Synchronization, 3. Financial & Ledger Edge Cases (+1 more)

### Community 71 - "Authentication & User Profile Management"
Cohesion: 0.20
Nodes (9): 1.1 Native Google Sign-In, 1.2 Email & Password, 1. Authentication Providers, 2.1 First-Time Onboarding, 2.2 Multiple UPI ID Support, 2. Profile Setup & Multi-UPI Management, 3. Local Profile Caching & Instant Cold Start, 4. Sign-Out Lifecycle (+1 more)

### Community 72 - "Data Flow, Ledger Calculations & State Synchronization"
Cohesion: 0.20
Nodes (9): 1.1 Balance Symmetry Invariant, 1. The Bidirectional Running Ledger Model, 2.1 Overpayment Auto-Inversion, 2. Ledger Update Mechanics, 3.1 Chat Screen Deletion Guard, 3. Split Deletion Cascade Flow, 4. Split Edit Delta Flow, 5. Personal Expense Hiding (Strict Isolation) (+1 more)

### Community 73 - "2. Detailed Collection Schemas"
Cohesion: 0.20
Nodes (10): 2.1 `users/{uid}`, 2.2 `chats/{chatId}/messages/{msgId}`, 2.3 `splits/{splitId}`, 2.4 `ledger/{chatId}`, 2.5 `friendRequests/{requestId}`, 2.6 `customExpenses/{expenseId}`, 2.7 `chatReads/{chatId_uid}`, 2. Detailed Collection Schemas (+2 more)

### Community 74 - "2. Toolchains & SDK Paths"
Cohesion: 0.20
Nodes (10): 1. Workstation & System Specifications, 2.1 Flutter & Dart SDK, 2.2 Android SDK & ADB, 2.3 Node.js & Firebase CLI, 2. Toolchains & SDK Paths, 3.1 Flutter Native Client, 3.2 Cloud Functions, 3.3 React Web Client (Reference) (+2 more)

### Community 75 - "Feature Specification: User Identity, Friend Discovery & Connections"
Cohesion: 0.20
Nodes (9): 1. Feature Purpose, 2.1 Sign-In Methods, 2.2 Profile Initialization, 2. Authentication & Profile Flow, 3.1 Privacy Guarantee, 3. Friend Discovery Channels ([`AddFriendScreen`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/add_friend/add_friend_screen.dart)), 4. Mutual Friend Request Lifecycle, 5. Friend Deletion & Balance Safety Check (+1 more)

### Community 76 - "Feature Specification: Notifications & Real-Time Sync"
Cohesion: 0.20
Nodes (9): 1. Feature Purpose, 2. Notification Triggers & Message Matrix, 3.1 App in Foreground, 3.2 App in Background or Terminated, 3. Client-Side Lifecycle & Direct Routing, 4.1 In-App Unread Counter, 4.2 Clearing Unread Status, 4. Unread Badges & Read Receipts (+1 more)

### Community 77 - "package:cloud_firestore/cloud_firestore.dart"
Cohesion: 0.20
Nodes (7): currency, formatDate, Formatters, formatTime, normalizePhone, parseDate, toTitleCase

### Community 78 - "money_request_card.dart"
Cohesion: 0.20
Nodes (9): build, createState, isMe, message, onLongPress, onRequestDelete, _showActionBtn, status (+1 more)

### Community 80 - "Frontend Architecture (Flutter Native)"
Cohesion: 0.22
Nodes (8): 1. Directory Structure, 2.1 Reactive Stream Architecture, 2.2 Stream Memoization Pattern, 2. State Management & Reactivity, 3.1 Dialogs & Modals: Centered Stack Overlay vs. Bottom Sheet, 3.2 Theme System (Light & Dark Mode), 3. UI Component Patterns, Frontend Architecture (Flutter Native)

### Community 81 - "External Integrations: UPI Settlements & QR Force-Sharing"
Cohesion: 0.22
Nodes (8): 1.1 The Payment Gateway Problem, 1.2 The UPI Deep Link (`upi://pay`) Problem on Modern Android, 1. Why Traditional Methods Fail, 2.1 The NPCI-Standard URI Structure, 2.2 Native Intent Dispatch, 2. The SpiltPay Solution: Dynamic QR Image Force-Sharing, 3. Manual Copy Fallback, External Integrations: UPI Settlements & QR Force-Sharing

### Community 82 - "Security, Privacy & Permission Architecture"
Cohesion: 0.22
Nodes (8): 1. Non-Custodial Architecture (Zero Financial Liability), 2.1 User Data Isolation, 2.2 Chat & Ledger Authorization, 2.3 Group Splits Protection, 2. Cloud Firestore Security Model, 3. Contact Discovery & Privacy, 4. Secret Prevention & Repository Hygiene, Security, Privacy & Permission Architecture

### Community 83 - "System Architecture Overview"
Cohesion: 0.22
Nodes (8): 1. High-Level Architecture, 2. Monorepo Structure & Technology Verification, 3.1 Active Production Stack, 3.2 Backend Infrastructure, 3. Technology Verification Details, 4. Subsystem Interactions, 5. Architectural Invariants (Must Never Be Violated), System Architecture Overview

### Community 84 - "2. Regression Testing Checklist (Mandatory for Financial Features)"
Cohesion: 0.22
Nodes (9): 1. Static Analysis (Zero-Tolerance Policy), 2.1 Running Ledger Balance Symmetry, 2.2 Split Cascade Deletion Integrity, 2.3 Split Deletion from Chat Screen, 2.4 Personal Expense Isolation Guarantee, 2.5 30-Minute Reminder Cooldown, 2.6 Dark Mode High-Contrast Verification, 2. Regression Testing Checklist (Mandatory for Financial Features) (+1 more)

### Community 85 - "AddFriend.js"
Cohesion: 0.42
Nodes (8): AddButton(), AddFriend(), avatarColor(), SearchAvatar(), checkPendingRequest(), searchUsersByName(), searchUsersByPhone(), sendFriendRequest()

### Community 87 - "VoidCallback"
Cohesion: 0.22
Nodes (7): build, _buildFallback, name, onTap, photo, showBorder, size

### Community 88 - "onNewMessage"
Cohesion: 0.25
Nodes (7): 1.1 Monorepo Structure, 1. Project Overview & Architecture, 1. Project Identity & Active Applications, 2. Key Source Code File Map, 3. High-Priority Invariants, Project Context & Quick-Reference Roadmap, onNewMessage()

### Community 89 - "Claude-Mem Skill (Persistent Cross-Session Memory Engine)"
Cohesion: 0.25
Nodes (7): 1. Problem Statement & Architecture, 2. Memory Retrieval Protocol (Read First), 3. Observation & Memory Recording Protocol (Write Back), 4. Context Compression Rules, Claude-Mem Skill (Persistent Cross-Session Memory Engine), The Claude-Mem Solution for SpiltPay, The Context Decay Problem

### Community 90 - "2. Deep Dive: Key Specialized Skills"
Cohesion: 0.25
Nodes (7): 1. Installed Skills Overview, 2.1 UI UX Pro Max (`ui-ux-pro-max`), 2.2 Claude-Mem (`claude-mem`), 2.3 Graphify (`graphify`), 2.4 Flutter Performance (`flutter-performance`), 2. Deep Dive: Key Specialized Skills, Installed & Active AI Skills Registry

### Community 91 - "2. Function Implementation: `onNewMessage`"
Cohesion: 0.25
Nodes (7): 1. Architectural Role, 2.1 Trigger Execution Lifecycle, 2.2 The 3-Second Notification Debounce, 2. Function Implementation: `onNewMessage`, 3.1 FCM Android Config, 3. Push Notification Message Types & Payloads, Backend Architecture (Cloud Functions & Server Triggers)

### Community 92 - "2. Client-Side Implementation (`spilt_native/lib/data/services/fcm_service.dart`)"
Cohesion: 0.25
Nodes (7): 1. Notification Subsystem Components, 2.1 FCM Token Lifecycle, 2.2 Android Notification Channel, 2.3 Handling Notification States, 2. Client-Side Implementation (`spilt_native/lib/data/services/fcm_service.dart`), 3. Server-Side Debounce & Ghost Notification Prevention, Push Notification Infrastructure

### Community 93 - "Debugging Runbook (Physical Android Device & ADB)"
Cohesion: 0.25
Nodes (8): 1. ADB Connection Diagnostics, 2. Inspecting Foreground Window & Activity State, 3. Capturing Device Screen State, 4. Reading Runtime Logs (Logcat), 5.1 Google Sign-In Fails with `ApiException: 10`, 5.2 UPI QR Image Intent Does Not Open Payment App, 5. Debugging Common Issues, Debugging Runbook (Physical Android Device & ADB)

### Community 94 - "manifest.json"
Cohesion: 0.25
Nodes (7): background_color, display, icons, name, short_name, start_url, theme_color

### Community 95 - "payment_card.dart"
Cohesion: 0.25
Nodes (7): build, isMe, message, onLongPress, PaymentCard, status, timeStr

### Community 96 - "Git Workflow & Commit Rules"
Cohesion: 0.29
Nodes (6): 1. Independent Commits, 2. Conventional Commit Format, 3. Commit Description Requirements, 4. Git Safety Rules, Absolute Rule on File Lists, Git Workflow & Commit Rules

### Community 97 - "4-Phase Diagnostic Method"
Cohesion: 0.29
Nodes (6): 4-Phase Diagnostic Method, Phase 1: Problem Characterization, Phase 2: Root Cause Investigation, Phase 3: Surgical Resolution, Phase 4: Verification & Regression Check, Systematic Debugging Skill

### Community 98 - "Flutter Performance & Optimization Skill"
Cohesion: 0.29
Nodes (6): 1. Stream Memoization (Preventing Flickering & Rebuilds), 2. Double-Tap Prevention (Mutating Action Guards), 3. List Performance & Virtualization, Flutter Performance & Optimization Skill, The Anti-Pattern, The Production Pattern

### Community 99 - "architecture/README.md"
Cohesion: 0.29
Nodes (5): 1. Collections & Document Hierarchy, 3. Query & Indexing Strategy, Database Schema & Data Models (Cloud Firestore), Architecture Documentation, Documents in this Section

### Community 100 - "1. Native Android Release Build (`spilt_native`)"
Cohesion: 0.29
Nodes (7): 1.1 Compilation, 1.2 Installing to Connected Physical Device, 1.3 Launching the Application, 1. Native Android Release Build (`spilt_native`), 2. Firebase Cloud Functions Deployment (`functions`), 3. React Web Client Build (`money-manager`), Deployment & Release Runbook

### Community 101 - "Feature Specification: Personal Payments & Settlements"
Cohesion: 0.29
Nodes (7): 1. Feature Purpose, 2. Settlement Triggers, 3.1 Payer & Receiver Card States, 3. Digital UPI Settlement Flow, 4. Cash Settlement Flow, 5. Overpayment Auto-Inversion, Feature Specification: Personal Payments & Settlements

### Community 102 - "📚 Documentation Index"
Cohesion: 0.29
Nodes (7): 1. [AI & Developer Knowledge Base (`docs/ai/`)](./ai/README.md), 2. [System Architecture (`docs/architecture/`)](./architecture/README.md), 3. [Feature Business Logic (`docs/features/`)](./features/README.md), 4. [Development & Operations (`docs/development/`)](./development/README.md), 📚 Documentation Index, ⚡ Golden Rules for Contributors & AI Agents, SpiltPay Project Documentation

### Community 103 - "SpiltPay — Master Agent Instructions & Operating Manual"
Cohesion: 0.33
Nodes (5): 2. Mandatory Protocol for Every Session & Task, 3. Non-Negotiable Invariants & Safety Directives, 4. Key Rules & Skills Locations, 5. Verification Commands, SpiltPay — Master Agent Instructions & Operating Manual

### Community 104 - "Coding Standards & Ponytail Principles"
Cohesion: 0.33
Nodes (5): 1. The Ponytail Priority Ladder, 2. Naming & File Conventions, 3. Flutter Reactive Patterns & Performance, 4. Dark Mode & Visual Styling, Coding Standards & Ponytail Principles

### Community 105 - "Security & Privacy Rules"
Cohesion: 0.33
Nodes (5): 1. Non-Custodial Architecture (Zero Financial Liability), 2. Secrets & Repository Hygiene, 3. Cloud Firestore Security & Access Rules, 4. User Privacy & Contacts Safety, Security & Privacy Rules

### Community 106 - "Task Audit Log"
Cohesion: 0.33
Nodes (5): Task Audit Log, Task ID: `TASK-20261031-01`, Task ID: `TASK-20261101-01`, Task ID: `TASK-20261102-02`, Verified Task & Bug Fix History

### Community 107 - "functions/index.js"
Cohesion: 0.33
Nodes (5): { getFirestore }, { getMessaging }, { initializeApp }, { onDocumentCreated }, firebase-admin

### Community 108 - "Architecture Rules & System Constraints"
Cohesion: 0.40
Nodes (4): 1. Core Technology Boundaries, 2. Clean Architecture Layer Separation, 3. Financial Data Integrity Invariants, Architecture Rules & System Constraints

### Community 109 - "Documentation Maintenance Rules"
Cohesion: 0.40
Nodes (4): 1. Ground Truth Directive, 2. Synchronization Requirements, 3. Mandatory Task History Logging, Documentation Maintenance Rules

### Community 110 - "Testing & Quality Assurance Rules"
Cohesion: 0.40
Nodes (4): 1. Absolute Rule on Testing Claims, 2. Static Analysis Requirement, 3. Financial Regression Checklist, Testing & Quality Assurance Rules

### Community 112 - "Ponytail Skill (Minimalist Senior Developer Framework)"
Cohesion: 0.50
Nodes (3): Core Philosophy, Ponytail Skill (Minimalist Senior Developer Framework), The Priority Ladder

### Community 113 - "@pragma"
Cohesion: 0.50
Nodes (3): _firebaseMessagingBackgroundHandler, _onBackgroundNotificationResponse, _onForegroundNotificationResponse

### Community 114 - "chat_id.dart"
Cohesion: 0.50
Nodes (3): getChatId, join, list

## Knowledge Gaps
- **789 isolated node(s):** `@testing-library/dom`, `@testing-library/user-event`, `google-auth-library`, `qrcode.react`, `react-scripts` (+784 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1245 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **23 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `SplitModal()` connect `SplitModal` to `money-manager/package.json`, `Task Audit Log`, `App.js`, `Chat.js`, `UI UX Pro Max Skill (Design Intelligence Engine)`, `2. Regression Testing Checklist (Mandatory for Financial Features)`, `Feature Specification: Group Expense Splitting Engine`?**
  _High betweenness centrality (0.036) - this node is a cross-community bridge._
- **What connects `@testing-library/dom`, `@testing-library/user-event`, `google-auth-library` to the rest of the system?**
  _789 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `spilt_flutter/lib/main.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.025 - nodes in this community are weakly interconnected._
- **Why does `1. Feature Purpose` connect `Feature Specification: Group Expense Splitting Engine` to `SplitModal`?**
  _High betweenness centrality (0.027) - this node is a cross-community bridge._
- **Should `chat_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._
- **Should `money-manager/package.json` be split into smaller, more focused modules?**
  _Cohesion score 0.04081632653061224 - nodes in this community are weakly interconnected._
- **Should `firestore_service.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.045454545454545456 - nodes in this community are weakly interconnected._