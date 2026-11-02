---
name: project-understanding
description: >-
  Use this skill before starting any feature or bug fix to understand the architecture,
  data flow, and relevant code files in SpiltPay.
---

# Project Understanding Skill

This skill guides an AI coding agent through understanding the SpiltPay codebase before touching any code.

---

## Execution Checklist

1. **Identify the Active Target Application**:
   * Mobile feature/bug? Target `spilt_native/lib/` (package `com.spiltapp.splitit`).
   * Backend notification trigger? Target `functions/index.js`.
   * Web client reference? Target `money-manager/src/`.
   * *Ignore `spilt_flutter/` (deprecated prototype).*

2. **Read High-Density Architecture & Decisions**:
   * Read [`docs/ai/project-context.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/project-context.md).
   * Read [`docs/ai/technical-decisions.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/technical-decisions.md) to understand why previous choices were made.
   * Read [`docs/ai/task-history.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/task-history.md) to ensure you do not repeat a previously solved bug.

3. **Locate Target Files**:
   * Ledger or split math? [`spilt_native/lib/data/services/firestore_service.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/data/services/firestore_service.dart).
   * Chat messages or payment cards? [`spilt_native/lib/presentation/screens/chat/`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/chat/).
   * Expense tracker? [`spilt_native/lib/presentation/screens/expense_tab/`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/expense_tab/).
   * Split creation / editing? [`spilt_native/lib/presentation/screens/split/split_modal.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/split/split_modal.dart).
   * Splits archive tab? [`spilt_native/lib/presentation/screens/splits_tab/splits_tab_screen.dart`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/presentation/screens/splits_tab/splits_tab_screen.dart).

4. **Trace the Data Flow**:
   * Trace: User UI Action → Event Handler → Firestore Operation (`_db`) → Snapshot Stream → Reactive Widget Rebuild.
   * Check if any ledger updates are involved. If so, verify symmetrical delta handling.
