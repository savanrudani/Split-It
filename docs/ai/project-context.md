# Project Context & Quick-Reference Roadmap

This document serves as the high-density cheat sheet for new AI coding sessions.

---

## 1. Project Identity & Active Applications

* **Project Name**: SpiltPay (Branded in app as **SplitIt** / **SpiltPay**).
* **Target Audience**: College students, hostel roommates, and young adults splitting daily micro-expenses (chai, meals, groceries, rides).
* **Active Production Client**: Pure native Flutter app in `spilt_native/` (Android package `com.spiltapp.splitit`).
* **Reference Web Client**: React 18 SPA in `money-manager/`.
* **Backend**: Google Cloud Functions v2 in `functions/` + Cloud Firestore (`spiltapp-b3f9c`).
* **Deprecated Prototype**: `spilt_flutter/` (WebView shell, retained for historical reference only).

---

## 2. Key Source Code File Map

| System Area | File Path | Responsibilities & Purpose |
| :--- | :--- | :--- |
| **App Entry Point** | [`spilt_native/lib/main.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/main.dart) | Firebase init, theme bootstrapping, silent session restore, cached user cold start. |
| **Login Screen** | [`spilt_native/lib/presentation/screens/login/login_screen.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/login/login_screen.dart) | Theme-aware minimal Google Sign-In, `SplitLogoLoader` Z-axis animation, onboarding profile setup. |
| **Main Shell** | [`spilt_native/lib/presentation/navigation/main_shell.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/navigation/main_shell.dart) | Bottom navigation bar switching between Home, Splits, Expense, and Profile tabs, plus OTA update prompt checks. |
| **Home Dashboard** | [`spilt_native/lib/presentation/screens/home/home_screen.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/home/home_screen.dart) | Friend list, running balance summaries, multi-selection mode, friend requests. |
| **Chat & Settlements** | [`spilt_native/lib/presentation/screens/chat/chat_screen.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/chat/chat_screen.dart) | Real-time messaging, split cards, payment cards, 30-min remind cooldown, cash settle, payment rewind/cancel. |
| **Split Modal** | [`spilt_native/lib/presentation/screens/split/split_modal.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/split/split_modal.dart) | 3-step split wizard (Friends → Details → Preview), calculator, category picker, color identifiers, edit mode. |
| **My Splits Tab** | [`spilt_native/lib/presentation/screens/splits_tab/splits_tab_screen.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/splits_tab/splits_tab_screen.dart) | Monthly archive, in-card Edit and Delete buttons for creator, cascade operations, color identifier totals. |
| **Expense Tab** | [`spilt_native/lib/presentation/screens/expense_tab/expense_tab_screen.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/expense_tab/expense_tab_screen.dart) | Personal monthly/annual tracker, personal custom expenses, normalized category statistics & drill-down. |
| **Firestore DAO** | [`spilt_native/lib/data/services/firestore_service.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/data/services/firestore_service.dart) | Core data access object: streams, transactions, `deleteSplitCascade`, `updateSplitCascade`. |
| **Auth Service** | [`spilt_native/lib/data/services/auth_service.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/data/services/auth_service.dart) | Google Sign-In, silent session restore, Email auth, user profile creation. |
| **Avatar Cache** | [`spilt_native/lib/data/services/avatar_cache_service.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/data/services/avatar_cache_service.dart) | Dual-layer RAM + local disk avatar caching for 0ms offline profile picture loading. |
| **FCM Service** | [`spilt_native/lib/data/services/fcm_service.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/data/services/fcm_service.dart) | FCM push tokens, heads-up foreground banners, notification deep links. |
| **Cloud Functions** | [`functions/index.js`](file:///d:/ALL/SpiltPay_v3/functions/index.js) | v2 `onNewMessage` trigger with 3s debounce check and FCM dispatch. |

---

## 3. High-Priority Invariants

1. **Ledger Symmetry**: For any friend pair `(A, B)`, `balance_A == -balance_B`. Modifying balance of A by $+X$ must modify balance of B by $-X$.
2. **Cascade Delete Rule**: Deleting a split from **My Splits** tab or **Chat** must reverse the ledger for all participants, delete all participants' chat cards, and delete the split doc.
3. **Expense Deletion Isolation**: Deleting an expense from **Expense Tab** only hides it locally (`hiddenForExpenses`) and must NEVER delete the group split or alter ledgers.
4. **Sender Card Rule**: A "You Requested" money card in chat must NEVER have a Pay button displayed to the sender.
5. **No File Lists in Git Commit Descriptions**: Never manually list modified files in commit messages.
