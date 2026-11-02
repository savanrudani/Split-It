---
trigger: always_on
description: Coding standards, conventions, and Ponytail minimalist development principles for SpiltPay
---

# Coding Standards & Ponytail Principles

All code written for SpiltPay must adhere to clean, production-grade coding standards and the **Ponytail Minimalist Development Principles** (`DietrichGebert/ponytail`).

---

## 1. The Ponytail Priority Ladder
*"The best code is the code you never wrote."* Before writing any new function, class, or dependency:

1. **Does this task/feature even need to exist?** Skip unasked-for flexibility, speculative abstractions, and premature optimizations.
2. **Is it already in the codebase?** Reuse existing helpers:
   * Chat IDs: `getChatId(a, b)` in [`core/utils/chat_id.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/utils/chat_id.dart).
   * Formatters: `Formatters.currency(amt)` in [`core/utils/formatters.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/utils/formatters.dart).
   * Dialogs: `ConfirmDialog` in [`core/widgets/confirm_dialog.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/widgets/confirm_dialog.dart).
   * Firestore operations: `FirestoreService.instance` in [`data/services/firestore_service.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/data/services/firestore_service.dart).
3. **Can the standard library do it?** Use built-in Dart/JS collections and math functions before writing utility code.
4. **Is there a native platform feature?** Use Android native intents (`Intent.ACTION_SEND`, `DatePickerDialog`) instead of third-party libraries.
5. **Is there an already-installed dependency?** **Never install new `pubspec.yaml` or `package.json` packages without explicit discussion.**
6. **Can it be done in fewer lines?** Keep logic direct and readable.
7. **Only then**: Write the absolute minimum clean code that works.

---

## 2. Naming & File Conventions
* **Dart Classes & Widgets**: `UpperCamelCase` (e.g. `HomeScreen`, `ExpenseModel`, `FirestoreService`).
* **Dart Variables & Functions**: `lowerCamelCase` (e.g. `updateLedgerAfterSplit`, `isCreator`, `friendShare`).
* **Dart File Names**: `snake_case.dart` (e.g. `expense_tab_screen.dart`, `chat_bottom_bar.dart`).
* **Private Members**: Prefix with an underscore `_` (e.g. `_handleSaveExpense`, `_isDeleting`).

---

## 3. Flutter Reactive Patterns & Performance
* **Stream Memoization**: When listening to Firestore `.snapshots()`, memoize streams in `initState()` or cache them to prevent widget rebuilds and scroll-position resets during selection modes.
* **Double-Tap Protection**: Every financial or mutating action button (Pay, Settle, Delete, Remind, Save) must be guarded with an `_isProcessing` boolean check or `ProcessingOverlay` to reject accidental double-clicks.
* **Preserve Documentation Integrity**: Preserve all existing comments and docstrings that are unrelated to your changes.

---

## 4. Dark Mode & Visual Styling
* **High-Contrast Enforcement**: Never render unstyled `Text` widgets inside dark-mode containers. Explicitly specify:
  ```dart
  color: isDark ? Colors.white : const Color(0xFF1A1A2E)
  ```
* **Color Tokens**: Always reference `AppColors` (`app_colors.dart`) for standard gradients, card backgrounds, and text shades.
