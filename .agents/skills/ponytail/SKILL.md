---
name: ponytail
description: >-
  Use this skill to enforce the 'lazy senior developer' mindset: the best code is
  the code you never wrote. Prioritizes YAGNI, reusing existing code, standard libraries,
  and minimal lines of clean code.
---

# Ponytail Skill (Minimalist Senior Developer Framework)

Based on the open-source **Ponytail** project (`DietrichGebert/ponytail`).

---

## Core Philosophy
**"The best code is the code you never wrote."**

Before writing any new function, class, package dependency, or abstraction, walk down the **Priority Ladder**:

```mermaid
graph TD
    A[Task / Feature Request] --> B{1. Does this feature need to exist?}
    B -->|No / YAGNI| C[Skip / Reject unasked complexity]
    B -->|Yes| D{2. Is it already in the codebase?}
    D -->|Yes| E[Reuse existing helper, util, or widget]
    D -->|No| F{3. Can the standard library do it?}
    F -->|Yes| G[Use standard Dart / JS built-in methods]
    F -->|No| H{4. Is there a native platform feature?}
    H -->|Yes| I[Use native Android intent or OS dialog]
    H -->|No| J{5. Already installed dependency?}
    J -->|Yes| K[Use existing pubspec/npm packages]
    J -->|No| L[Write minimal, clean, robust code]
```

---

## The Priority Ladder

1. **Does this task/feature even need to exist?**
   * Reject speculative future-proofing.
   * Do not add options, configuration flags, or extension points that were not asked for.
2. **Is it already in the codebase?**
   * Before writing a format function, check `Formatters` in `core/utils/formatters.dart`.
   * Before generating a chat ID, check `getChatId()` in `core/utils/chat_id.dart`.
   * Before creating an alert or dialog, check `ConfirmDialog` in `core/widgets/confirm_dialog.dart`.
   * Before writing a Firestore query, check `FirestoreService.instance` in `data/services/firestore_service.dart`.
3. **Can the standard library do it?**
   * Use built-in Dart `List`, `Map`, `Set`, and `math` methods.
4. **Is there a native platform feature?**
   * Use native Android intents (`Intent.ACTION_SEND`, `DatePickerDialog`) instead of heavy UI libraries.
5. **Is there an already-installed dependency?**
   * Never add new packages to `pubspec.yaml` or `package.json` for a few lines of functionality.
6. **Can it be done in one line?**
   * Keep implementations concise and direct.
7. **Only then:**
   * Write the absolute minimum clean, well-tested code that works.
