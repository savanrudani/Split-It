# SpiltPay — Master Agent Instructions & Operating Manual

> **Scope**: Universal instruction file for AI coding agents (Google Antigravity, Claude Code, Cursor, Codex, Windsurf, Copilot).
> **Single Source of Truth**: This file defines mandatory operating protocols for pair-programming on SpiltPay.

---

## 1. Project Overview & Architecture

**SpiltPay** (native package `com.spiltapp.splitit`, app title **SplitIt**) is a peer-to-peer shared expense manager and running balance ledger built for college students, hostel roommates, and peers.

### 1.1 Monorepo Structure
* **`spilt_native/`** — **Active Production App**: 100% pure native Flutter application (Dart 3.7.0, Flutter SDK). Direct Firestore streams, native Google Sign-In, contact matching, and NPCI UPI QR image force-sharing.
* **`money-manager/`** — **Reference & Web Client**: React 18 web application. Acts as the behavioral benchmark for Flutter native features.
* **`functions/`** — **Backend Triggers**: Firebase Cloud Functions v2 (Node.js 20) executing `onNewMessage` push notification triggers with 3-second debounce.
* **`spilt_flutter/`** — **Deprecated Prototype**: Earlier WebView container (retained for reference; do not deploy).
* **`docs/`** — **Single Source of Truth Documentation**: Comprehensive architecture, feature specs, and AI history.
* **`.agents/`** — **AI Rules and Skills**: Standardized guidelines and procedural runbooks.

---

## 2. Mandatory Protocol for Every Session & Task

Whenever starting a conversation or assigned a task:

1. **Read Relevant Documentation First**:
   * For architecture: Read [`docs/architecture/`](file:///d:/ALL/SpiltPay_v3/docs/architecture/).
   * For feature logic: Read [`docs/features/`](file:///d:/ALL/SpiltPay_v3/docs/features/).
   * For task history & decisions: Read [`docs/ai/task-history.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/task-history.md) and [`docs/ai/technical-decisions.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/technical-decisions.md).
2. **Execute the 18-Step Workflow**: Follow the step-by-step workflow detailed in [`docs/ai/ai-session-guide.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/ai-session-guide.md).
3. **Check Git Status**: Run `git status`. Inspect the branch and uncommitted changes. Preserve all existing uncommitted user files.

---

## 3. Non-Negotiable Invariants & Safety Directives

* **Never Break Running Ledgers**: For any friend pair `(A, B)`, `balance_A == -balance_B`. Ledger updates are atomic transactions.
* **Never Delete Group Splits from Personal Expense Deletions**: Deleting an expense in the **Expense** tab only hides it locally (`hiddenForExpenses`) and must NEVER delete the group split or touch ledgers.
* **Always Cascade Group Split Deletions**: Deleting a split from **My Splits** tab or **Chat** must reverse the ledger for all participants, delete matching split cards from all chats, and delete the split document.
* **Never Show Pay on "You Requested" Cards**: Money request cards sent by the user must never show a Pay button to the sender.
* **Never Force-Push or Auto-Push**: Local commits only! The user will explicitly authorize pushing to GitHub.
* **Never Auto-Commit Unreviewed Bug Fixes**: Always work on one bug at a time, present the fix, ask the user to verify on their device, and only commit after the user explicitly confirms it is solved.
* **Independent Commits**: One commit per distinct bug fix or feature. Never combine unrelated changes.
* **Conventional Commits**: Format commit titles as `fix(...)`, `feat(...)`, `docs(...)`, etc. Include root causes, implementations, and test results in descriptions. **Do not list file names in commit messages.**

---

## 4. Key Rules & Skills Locations

* **Git Workflow Rules**: [`.agents/rules/git-workflow.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/git-workflow.md)
* **Coding Standards**: [`.agents/rules/coding-standards.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/coding-standards.md)
* **Documentation Rules**: [`.agents/rules/documentation-rules.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/documentation-rules.md)
* **Security Rules**: [`.agents/rules/security-rules.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/security-rules.md)
* **Testing Rules**: [`.agents/rules/testing-rules.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/testing-rules.md)
* **Architecture Rules**: [`.agents/rules/architecture-rules.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/architecture-rules.md)
* **Project Skills**: [`.agents/skills/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/)

---

## 5. Verification Commands

Before reporting any task complete:
* **Static Analysis**:
  ```powershell
  cd d:\ALL\SpiltPay_v3\spilt_native
  & "D:\ALL\app\flutter\bin\flutter.bat" analyze
  ```
  *(Must return `No issues found!`)*
* **Release Build**:
  ```powershell
  cd d:\ALL\SpiltPay_v3\spilt_native
  & "D:\ALL\app\flutter\bin\flutter.bat" build apk --release --target-platform android-arm64
  ```
