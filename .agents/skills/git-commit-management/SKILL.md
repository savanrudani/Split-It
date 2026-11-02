---
name: git-commit-management
description: >-
  Use this skill whenever creating Git commits for SpiltPay to enforce independent commits,
  Conventional Commit formatting, safety checks, and structured commit descriptions.
---

# Git Commit Management Skill

This skill enforces strict Git rules for creating clean, independent, and safe commits.

---

## Commit Execution Steps

1. **Verify Task Independence**:
   * If working on multiple bugs or features, commit each one independently:
     * Task A → Commit A.
     * Task B → Commit B.
   * Never bundle unrelated changes into one commit.

2. **Stage Specific Files Only**:
   * Run `git status`.
   * Stage only files belonging to this specific task:
     ```powershell
     git add <path/to/code_file.dart> <path/to/relevant_doc.md>
     ```
   * Do not use `git add .` if unrelated or user-owned changes are present in the working tree.

3. **Format Conventional Commit Message**:
   Use standard Conventional Commit types:
   * `fix(scope): concise title`
   * `feat(scope): concise title`
   * `docs(scope): concise title`
   * `refactor(scope): concise title`

4. **Structure the Commit Description**:
   Include:
   * **Problem / Requirement**: Clear statement of the goal.
   * **Root Cause**: Identified cause (for bug fixes).
   * **Implementation**: Summary of what was modified or added.
   * **Previous vs. New Behavior**: Contrast.
   * **Tests Performed**: Analysis and device test verification.
   * **Remaining Limitations**: If any.
   * **CRITICAL INSTRUCTION**: **Do NOT manually list modified file names in the commit description.**

5. **Commit Locally**:
   ```powershell
   git commit -m "fix(chat): resolve split card double reversal" -m "Problem: Deleting a split from My Splits left an orphaned card in chat, causing double ledger reversals when deleted from chat.

Root Cause: deleteSplitDoc did not delete split messages from chats/{cid}/messages.

Implementation: Added deleteSplitCascade in FirestoreService to delete matching chat messages, reverse ledger once, and delete the split document. Updated chat split deletion to invoke the same cascade.

Previous vs. New Behavior: Previously, deleting from My Splits left cards in chat that could be deleted again to reverse money twice. Now, deleting from either location cleanly removes cards everywhere and reverses ledger once.

Tests: flutter analyze passed with 0 issues. Tested on physical device."
   ```

6. **Post-Commit Verification**:
   * Run `git status` to verify commit success and working tree state.
   * **Never run `git push` without explicit user permission.**
