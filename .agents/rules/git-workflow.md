---
trigger: always_on
description: Mandatory Git and commit rules for SpiltPay
---

# Git Workflow & Commit Rules

These rules are permanent and mandatory for all AI coding agents.

---

## 1. Bug-by-Bug Workflow & User Review Gate (Never Auto-Commit)
When multiple bugs or tasks are provided:
* **Work on One Bug at a Time**:
  1. Diagnose and fix Bug 1 only.
  2. Run static analysis (`flutter analyze`) to guarantee 0 errors.
  3. **STOP and present the fix to the user**: Detail what changed, which screen to inspect, and how to verify it.
  4. **Wait for explicit user confirmation**:
     - The AI must ask: *"Please test this on your device. Is this bug completely solved?"*
     - If the user reports issues: iterate and fix the code directly in the working tree.
     - **Only after the user confirms it is solved**: Create the local commit for Bug 1.
  5. Move to Bug 2 and repeat.
* **Never Auto-Commit Unverified Fixes**: Never create a commit immediately after modifying code without user review and confirmation.
* **Independent Commits**:
  * **Bug 1 → Review & Approval → Commit 1**
  * **Bug 2 → Review & Approval → Commit 2**
  * **Bug 3 → Review & Approval → Commit 3**
  * Never combine unrelated bug fixes into a single commit.
  * Never commit speculative or half-tested fixes that would require rewriting or deleting commits later.

---

## 2. Conventional Commit Format
Format commit titles using the Conventional Commits standard:
* `fix(scope): concise description` (e.g. `fix(chat): resolve missing chat messages`)
* `feat(scope): concise description` (e.g. `feat(split): implement partial payment support`)
* `docs(scope): concise description` (e.g. `docs(architecture): update database schema`)
* `refactor(scope): concise description`

---

## 3. Commit Description Requirements
Every commit message must contain a meaningful structured description:
1. **Original Problem / Requirement**: What was requested or what broke.
2. **Root Cause**: What underlying code or data issue caused it.
3. **Implementation**: What was changed or created.
4. **Previous vs. New Behavior**: Contrast between previous flawed state and new working state.
5. **Tests Performed**: Static analysis, unit tests, physical device validations.
6. **Remaining Limitations**: Any known follow-ups or constraints.

### Absolute Rule on File Lists
> **DO NOT manually list modified file names in commit descriptions.**
> Git and GitHub automatically provide full diffs and changed-files lists. Duplicating file names in the commit body is strictly forbidden.

---

## 4. Git Safety Rules
* Run `git status` before starting any work.
* Check the current branch and inspect existing uncommitted changes.
* **Never overwrite, discard, or commit existing uncommitted user changes.**
* Stage only files belonging to the current task (`git add <specific-files>`).
* Never run destructive commands (`git reset --hard`, `git clean -fd`, `git stash drop`) without explicit permission.
* Never amend or rewrite existing published commits.
* **Never push automatically.** Only create local commits. Pushing requires explicit user authorization.
* Verify `git status` after every commit.
