---
name: safe-code-modification
description: >-
  Use this skill whenever modifying existing code in SpiltPay to guarantee changes
  are strictly scoped, preserve existing functionality, and protect financial invariants.
---

# Safe Code Modification Skill

This skill enforces surgical precision when editing SpiltPay code to prevent collateral damage.

---

## Operating Procedure

1. **Pre-Change Verification**:
   * Inspect existing uncommitted files via `git status`. Ensure you do not touch or overwrite files being worked on by the user.
   * Read the target file's surrounding lines (at least 30 lines before and after).

2. **Scope Limiting**:
   * Implement strictly the requested change.
   * Do not "refactor" surrounding code, reorder imports, or change variable names unless directly required for the task.
   * Preserve all existing comments, docstrings, and helper methods.

3. **Check Financial Invariants**:
   * If modifying splits: Does it cascade across `splits/`, `chats/{cid}/messages`, and `ledger/{cid}`?
   * If modifying expense deletion: Does it preserve the group split via `hiddenForExpenses` without touching ledgers?
   * If modifying chat cards: Does it ensure the sender's money request card never shows a Pay button?

4. **Verify Clean Compilation**:
   * Run static analysis:
     ```powershell
     cd d:\ALL\SpiltPay_v3\spilt_native
     & "D:\ALL\app\flutter\bin\flutter.bat" analyze
     ```
   * Inspect the exact diff via `git diff <modified-file>` to verify no unintentional edits occurred.
