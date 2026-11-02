---
name: debugging
description: >-
  Use this skill to systematically diagnose and resolve bugs in SpiltPay by identifying
  the root cause instead of applying speculative surface-level patches.
---

# Systematic Debugging Skill

This skill enforces root-cause investigation across UI, Firestore streams, and native platform interactions.

---

## 4-Phase Diagnostic Method

### Phase 1: Problem Characterization
* Reproduce or trace the exact user action: Which screen, which button, what input?
* Identify expected behavior vs. actual behavior.
* Determine whether the issue is:
  * **Visual / UI**: Layout padding, missing dark mode color, flickering widget.
  * **Reactive Stream**: Stream recreation on `setState`, stale cache, missing stream transformer.
  * **Data Layer**: Incorrect Firestore query, missing field, schema mismatch.
  * **Algorithmic**: Incorrect ledger delta calculation, missing cascade delete.

### Phase 2: Root Cause Investigation
* Inspect source code lines executing during the action.
* Check runtime logs if a physical phone is connected:
  ```powershell
  adb logcat -v time -s flutter:* AndroidRuntime:*
  ```
* For UI focus and screen checks:
  ```powershell
  adb shell "dumpsys window | grep -E 'mCurrentFocus|mFocusedApp'"
  adb exec-out screencap -p > "device_debug_screen.png"
  ```

### Phase 3: Surgical Resolution
* Address the underlying cause at the source (e.g. memoize the stream in `initState`, fix the delta arithmetic in `FirestoreService`, cascade the deletion).
* Never apply "band-aid" fixes (like arbitrary timers, hiding broken UI elements, or hardcoded overrides).

### Phase 4: Verification & Regression Check
* Re-run static analysis: `cd spilt_native; & "D:\ALL\app\flutter\bin\flutter.bat" analyze`.
* Verify that fixing this bug did not break related flows (check the regression checklist in `docs/development/testing.md`).
