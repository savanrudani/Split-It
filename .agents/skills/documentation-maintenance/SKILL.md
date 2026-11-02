---
name: documentation-maintenance
description: >-
  Use this skill after completing any code change to keep SpiltPay's technical documentation,
  task history, and architecture decision records synchronized with the implementation.
---

# Documentation Maintenance Skill

This skill enforces documentation discipline so that future AI sessions have 100% accurate context.

---

## Maintenance Protocol

1. **Identify Affected Documentation**:
   * Changed UI, card states, or chat rules? Update [`docs/features/chat.md`](file:///d:/ALL/SpiltPay_v3/docs/features/chat.md).
   * Changed expense logic or hiding rules? Update [`docs/features/expenses.md`](file:///d:/ALL/SpiltPay_v3/docs/features/expenses.md).
   * Changed split math, items, or modes? Update [`docs/features/split-payments.md`](file:///d:/ALL/SpiltPay_v3/docs/features/split-payments.md).
   * Changed payments or QR intent flow? Update [`docs/features/personal-payments.md`](file:///d:/ALL/SpiltPay_v3/docs/features/personal-payments.md).
   * Changed Firestore collections or fields? Update [`docs/architecture/database.md`](file:///d:/ALL/SpiltPay_v3/docs/architecture/database.md).

2. **Log Task in `docs/ai/task-history.md`**:
   Add a structured entry including:
   * **Task ID & Date**: e.g. `TASK-YYYYMMDD-XX`.
   * **User Requirement**: Faithful summary of the request.
   * **Root Cause**: Identified technical cause.
   * **Implementation Details**: Summary of changes made.
   * **Before vs. After**: Comparison of functionality.
   * **Tests Executed**: Static analysis output and device tests.
   * **Commit Hash**: Commit ID where changes were recorded.

3. **Record Architecture Decision (If Applicable)**:
   * If a new architectural pattern, external integration, or structural trade-off was made, record a new ADR in [`docs/ai/technical-decisions.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/technical-decisions.md).

4. **Stage Documentation with Code**:
   * Include the updated documentation files in the exact same Git commit as the code changes.
