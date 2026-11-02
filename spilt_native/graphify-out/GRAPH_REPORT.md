# Graph Report - spilt_native  (2026-11-02)

## Corpus Check
- 81 files · ~49,580 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 50 file(s) not represented in the graph (top: .xml 8, .xcconfig 8, .plist 7)

## Summary
- 1056 nodes · 1400 edges · 50 communities (39 shown, 11 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 17 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `5baf03db`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- chat_screen.dart
- win32_window.cpp
- main_shell.dart
- firestore_service.dart
- month_year_nav.dart
- split_modal.dart
- GeneratedPluginRegistrant.swift
- message_model.dart
- home_screen.dart
- user_model.dart
- payment_app_sheet.dart
- edit_profile_screen.dart
- split_card.dart
- my_application.cc
- app_colors.dart
- login_screen.dart
- expense_tab_screen.dart
- utils.cpp
- spilt_flutter/MainActivity.kt
- auth_service.dart
- add_friend_screen.dart
- splits_tab_screen.dart
- StatelessWidget
- split_model.dart
- settings_modal.dart
- unread_service.dart
- VoidCallback
- payment_card.dart
- expense_model.dart
- ../../../core/theme/app_colors.dart
- friend_request_model.dart
- fcm_service.dart
- money_request_card.dart
- pending_payment_card.dart
- general_calculator.dart
- windows/flutter/generated_plugin_registrant.cc
- package:cloud_firestore/cloud_firestore.dart
- State
- payment_request_card.dart
- package:flutter/material.dart
- widget_test.dart
- chat_id.dart
- splitit
- LaunchImage.imageset/README.md
- _IterableExt

## God Nodes (most connected - your core abstractions)
1. `Win32Window` - 21 edges
2. `UserModel` - 13 edges
3. `FlutterWindow` - 10 edges
4. `MessageModel` - 9 edges
5. `WindowClassRegistrar` - 7 edges
6. `FriendModel` - 6 edges
7. `_MyApplication` - 6 edges
8. `MainActivity` - 5 edges
9. `MainActivity` - 5 edges
10. `wWinMain()` - 5 edges

## Surprising Connections (you probably didn't know these)
- `wWinMain()` --calls--> `CreateAndAttachConsole()`  [INFERRED]
  windows/runner/main.cpp → windows/runner/utils.cpp
- `my_application_activate()` --calls--> `fl_register_plugins()`  [INFERRED]
  linux/runner/my_application.cc → linux/flutter/generated_plugin_registrant.cc
- `main()` --calls--> `my_application_new()`  [INFERRED]
  linux/runner/main.cc → linux/runner/my_application.cc
- `wWinMain()` --calls--> `GetCommandLineArguments()`  [INFERRED]
  windows/runner/main.cpp → windows/runner/utils.cpp
- `FlutterWindow` --inherits--> `Win32Window`  [EXTRACTED]
  windows/runner/flutter_window.h → windows/runner/win32_window.h

## Import Cycles
- None detected.

## Communities (50 total, 11 thin omitted)

### Community 0 - "chat_screen.dart"
Cohesion: 0.03
Nodes (60): _approveDeleteRequest, build, _buildAppBar, _buildCashModal, _buildGroupedChatItems, _buildPartialPayModal, _buildPendingBar, _buildRequestMoneyModal (+52 more)

### Community 1 - "win32_window.cpp"
Cohesion: 0.05
Nodes (20): FlutterWindow, flutter_controller_, FlutterWindow::FlutterWindow(), project_, EnableFullDpiSupportIfAvailable(), Point, x, y (+12 more)

### Community 2 - "main_shell.dart"
Cohesion: 0.04
Nodes (32): AppTheme, darkTheme, init, instance, _isDark, lightTheme, setDark, ThemeController (+24 more)

### Community 3 - "firestore_service.dart"
Cohesion: 0.05
Nodes (37): acceptFriendRequest, addFriend, addMessage, checkPendingRequest, clearPendingPayments, _db, declineFriendRequest, deleteCustomExpense (+29 more)

### Community 4 - "month_year_nav.dart"
Cohesion: 0.05
Nodes (35): build, _buildFallback, name, onTap, photo, showBorder, size, UserAvatar (+27 more)

### Community 5 - "split_modal.dart"
Cohesion: 0.05
Nodes (40): build, _buildModeChip, _buildParticipantInputs, _buildStepForm, _buildStepFriends, _buildStepPreview, createState, _customControllers (+32 more)

### Community 6 - "GeneratedPluginRegistrant.swift"
Cohesion: 0.06
Nodes (20): cloud_firestore, Cocoa, firebase_auth, firebase_core, firebase_messaging, Flutter, flutter_local_notifications, FlutterMacOS (+12 more)

### Community 7 - "message_model.dart"
Cohesion: 0.05
Nodes (38): allParticipants, amount, confirmedByName, confirmedByUid, createdAt, creatorShare, deletedFor, disputed (+30 more)

### Community 8 - "home_screen.dart"
Cohesion: 0.05
Nodes (30): build, _buildDeleteDialog, _buildEmptyState, _buildLoadingSkeletons, _cachedFriendUidKey, _clearSelection, createState, _deleteConfirmFriends (+22 more)

### Community 9 - "user_model.dart"
Cohesion: 0.05
Nodes (29): active, askEachTime, copyWith, createdAt, defaultApp, email, fromFirestore, fromMap (+21 more)

### Community 10 - "payment_app_sheet.dart"
Cohesion: 0.06
Nodes (29): _channel, fromJson, getInstalledUPIApps, iconAsset, name, package, shareQRToApp, shareToGPay (+21 more)

### Community 11 - "edit_profile_screen.dart"
Cohesion: 0.06
Nodes (32): balance, build, _buildActionButton, hasPendingPayment, isBusy, isRemindCooldown, onPartialPayTap, onPayTap (+24 more)

### Community 12 - "split_card.dart"
Cohesion: 0.06
Nodes (29): addedAt, copyWith, FriendModel, fromFirestore, name, phone, photo, toMap (+21 more)

### Community 13 - "my_application.cc"
Cohesion: 0.09
Nodes (13): fl_register_plugins(), main(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line(), my_application_new() (+5 more)

### Community 14 - "app_colors.dart"
Cohesion: 0.07
Nodes (25): accentPurple, AppColors, avatarColors, bgDark, bgLight, borderDark, borderLight, cardDark (+17 more)

### Community 15 - "login_screen.dart"
Cohesion: 0.07
Nodes (26): build, _buildErrorBox, _buildFeatureItem, _buildGoogleIcon, _buildProfileSetupCard, _buildSignInCard, createState, dispose (+18 more)

### Community 16 - "expense_tab_screen.dart"
Cohesion: 0.07
Nodes (25): _activeMenuExpenseId, _activeTab, _amountController, build, _buildAddExpenseModal, _buildDetailRow, _buildExpenseContent, _buildToggleBtn (+17 more)

### Community 17 - "utils.cpp"
Cohesion: 0.12
Nodes (4): wWinMain(), CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16()

### Community 19 - "auth_service.dart"
Cohesion: 0.10
Nodes (13): _auth, AuthService, authStateChanges, currentUser, _db, getUser, _googleSignIn, instance (+5 more)

### Community 20 - "add_friend_screen.dart"
Cohesion: 0.10
Nodes (18): build, _buildUserRow, _contactSuggestions, createState, dispose, existingFriends, _handleSearch, initState (+10 more)

### Community 21 - "splits_tab_screen.dart"
Cohesion: 0.11
Nodes (12): _activeMenuSplitId, build, _buildParticipantAvatar, createState, _deleteTarget, _editTarget, friends, initState (+4 more)

### Community 22 - "StatelessWidget"
Cohesion: 0.12
Nodes (10): MonthYearNav, _NavButton, AuthGate, build, initializeApp, main, SplitItApp, ChatBottomBar (+2 more)

### Community 23 - "split_model.dart"
Cohesion: 0.12
Nodes (15): createdAt, createdBy, createdByName, fromFirestore, hiddenForExpenses, id, items, note (+7 more)

### Community 24 - "settings_modal.dart"
Cohesion: 0.13
Nodes (11): build, HomeHeader, onProfileTap, onSettingsTap, user, build, _buildRow, onEditProfile (+3 more)

### Community 25 - "unread_service.dart"
Cohesion: 0.12
Nodes (9): copyWith, _db, instance, lastMsgSeconds, loaded, unread, UnreadService, UnreadState (+1 more)

### Community 26 - "VoidCallback"
Cohesion: 0.13
Nodes (12): balance, build, friend, FriendCard, hasUnread, isSelected, onLongPress, onTap (+4 more)

### Community 27 - "payment_card.dart"
Cohesion: 0.13
Nodes (13): MessageModel, build, isMe, message, MessageBubble, onLongPress, build, isMe (+5 more)

### Community 28 - "expense_model.dart"
Cohesion: 0.12
Nodes (14): allParticipants, createdAt, createdByName, ExpenseModel, fromCustomExpense, fromSplit, id, isCustom (+6 more)

### Community 29 - "../../../core/theme/app_colors.dart"
Cohesion: 0.14
Nodes (11): build, DeleteRequestCard, isMe, message, onApprove, onDecline, onLongPress, build (+3 more)

### Community 30 - "friend_request_model.dart"
Cohesion: 0.15
Nodes (11): createdAt, FriendRequestModel, fromFirestore, fromName, fromPhone, fromPhoto, fromUid, id (+3 more)

### Community 31 - "fcm_service.dart"
Cohesion: 0.15
Nodes (7): deleteToken, _fcm, FCMService, init, instance, _localNotifs, registerToken

### Community 32 - "money_request_card.dart"
Cohesion: 0.18
Nodes (11): build, createState, isMe, message, MoneyRequestCard, _MoneyRequestCardState, onLongPress, onRequestDelete (+3 more)

### Community 33 - "pending_payment_card.dart"
Cohesion: 0.18
Nodes (10): build, isLatestPending, isMe, isProcessing, message, onLongPress, onNotReceived, onReceived (+2 more)

### Community 34 - "general_calculator.dart"
Cohesion: 0.20
Nodes (10): build, createState, _display, _evalMath, _expr, GeneralCalculator, _GeneralCalculatorState, _justEvaled (+2 more)

### Community 36 - "package:cloud_firestore/cloud_firestore.dart"
Cohesion: 0.20
Nodes (7): currency, formatDate, Formatters, formatTime, normalizePhone, parseDate, toTitleCase

### Community 37 - "State"
Cohesion: 0.27
Nodes (8): AddFriendScreen, _AddFriendScreenState, ChatScreen, _ChatScreenState, ExpenseTabScreen, _ExpenseTabScreenState, SplitsTabScreen, _SplitsTabScreenState

### Community 38 - "payment_request_card.dart"
Cohesion: 0.25
Nodes (7): build, isMe, message, onLongPress, PaymentRequestCard, status, timeStr

### Community 39 - "package:flutter/material.dart"
Cohesion: 0.33
Nodes (4): build, FloatingToast, icon, text

### Community 41 - "chat_id.dart"
Cohesion: 0.50
Nodes (3): getChatId, join, list

## Knowledge Gaps
- **651 isolated node(s):** `AppColors`, `gradientStart`, `gradientMiddle`, `gradientEnd`, `accentPurple` (+646 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 789 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **11 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `UserModel` connect `user_model.dart` to `chat_screen.dart`, `main_shell.dart`, `split_modal.dart`, `home_screen.dart`, `edit_profile_screen.dart`, `split_card.dart`, `expense_tab_screen.dart`, `add_friend_screen.dart`, `splits_tab_screen.dart`, `settings_modal.dart`?**
  _High betweenness centrality (0.027) - this node is a cross-community bridge._
- **What connects `AppColors`, `gradientStart`, `gradientMiddle` to the rest of the system?**
  _651 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `chat_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._
- **Why does `MessageModel` connect `payment_card.dart` to `chat_screen.dart`, `money_request_card.dart`, `pending_payment_card.dart`, `payment_request_card.dart`, `message_model.dart`, `split_card.dart`, `../../../core/theme/app_colors.dart`?**
  _High betweenness centrality (0.015) - this node is a cross-community bridge._
- **Should `win32_window.cpp` be split into smaller, more focused modules?**
  _Cohesion score 0.05268065268065268 - nodes in this community are weakly interconnected._
- **Why does `FriendModel` connect `split_card.dart` to `chat_screen.dart`, `VoidCallback`, `main_shell.dart`, `payment_app_sheet.dart`?**
  _High betweenness centrality (0.010) - this node is a cross-community bridge._
- **Should `main_shell.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0425531914893617 - nodes in this community are weakly interconnected._