---
trigger: always_on
description: Mandatory Git and commit rules for SpiltPay
---

# Git Workflow & Commit Rules

These rules are permanent and mandatory for all AI coding agents.

---

## 1. Independent Commits
Whenever multiple bugs or feature requests are provided, handle each independently:
* **Bug 1 → Commit 1**
* **Bug 2 → Commit 2**
* **Bug 3 → Commit 3**
* **Never combine unrelated bug fixes or features into a single commit.**
* Multiple files can belong to one commit if they are required for that specific task.
* Complete, test, review, and document each task before committing.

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
