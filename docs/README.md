# SpiltPay Project Documentation

Welcome to the comprehensive technical and operational documentation for **SpiltPay** (native package: `com.spiltapp.splitit`, branded as **SplitIt** / **SpiltPay**).

This directory serves as the **single source of truth** for human engineers and AI coding agents (Antigravity, Claude Code, Cursor, Codex, Windsurf) working on this codebase.

---

## 📚 Documentation Index

### 1. [AI & Developer Knowledge Base (`docs/ai/`)](./ai/README.md)
Essential knowledge, persistent context, technical decisions, and operational guides for AI agents and human developers.
* [**AI Session Guide**](./ai/ai-session-guide.md) — Mandatory protocol for every new AI session.
* [**Project Context**](./ai/project-context.md) — Quick-reference architecture and codebase roadmap.
* [**Task History**](./ai/task-history.md) — Verified chronological record of implemented tasks, bug fixes, and commit references.
* [**Technical Decisions**](./ai/technical-decisions.md) — Rationale behind architectural choices, trade-offs, and rejected alternatives.
* [**Installed Skills & Tools**](./ai/installed-skills.md) — Registry of installed and investigated AI tools (Graphify, Ponytail, Claude-Mem, UI UX Pro Max).
* [**Known Issues**](./ai/known-issues.md) — Active edge cases, device caveats, and pending technical considerations.

---

### 2. [System Architecture (`docs/architecture/`)](./architecture/README.md)
Detailed internal implementation guides explaining how the system functions behind the UI.
* [**System Overview**](./architecture/system-overview.md) — Monorepo structure, high-level components, and technology verification.
* [**Frontend Architecture**](./architecture/frontend.md) — Native Flutter (`spilt_native`) architecture, state patterns, and UI hierarchy.
* [**Backend Architecture**](./architecture/backend.md) — Firebase Cloud Functions v2, Node.js triggers, and notification dispatch.
* [**Database Schema**](./architecture/database.md) — Complete Firestore collections, schemas, indexes, and document lifecycles.
* [**Authentication**](./architecture/authentication.md) — Google Sign-In, Email/Password, and local profile caching.
* [**Notifications**](./architecture/notifications.md) — FCM HTTP v1, background isolate, channels, and debounce mechanics.
* [**External Integrations**](./architecture/integrations.md) — NPCI-standard UPI QR generation and native Android intent sharing.
* [**Data Flow & Ledgers**](./architecture/data-flow.md) — Two-way balance ledger math, atomic updates, and cascade consistency.
* [**Security & Privacy**](./architecture/security.md) — Non-custodial model, data isolation, and validation rules.

---

### 3. [Feature Business Logic (`docs/features/`)](./features/README.md)
Exhaustive feature-by-feature specifications covering data structures, user flows, and edge cases.
* [**In-App Chat**](./features/chat.md) — Real-time messaging, settlement cards, read receipts, and 30-minute cooldowns.
* [**Expense Tracker**](./features/expenses.md) — Personal monthly/yearly analytics, custom expenses, and isolated hiding.
* [**Split Payments Engine**](./features/split-payments.md) — Equal, Custom, and Extra+Equal splitting math, calculator, edit deltas, and cascade deletion.
* [**Personal Payments & Settlements**](./features/personal-payments.md) — UPI app picker, QR force-sharing, cash settlements, and overpayment auto-inversion.
* [**Friend Discovery & Requests**](./features/authentication.md) — Phone search, device contacts matching, and mutual request lifecycles.

---

### 4. [Development & Operations (`docs/development/`)](./development/README.md)
Practical guides for setting up, testing, debugging, and compiling the application.
* [**Environment Setup**](./development/setup.md) — Flutter SDK, Android Studio, Firebase CLI, and device ADB prerequisites.
* [**Testing Guide**](./development/testing.md) — Static analysis, unit verification, and physical device test matrices.
* [**Debugging Runbook**](./development/debugging.md) — ADB logcat, window dumps, Firestore stream inspection, and UI troubleshooting.
* [**Deployment Guide**](./development/deployment.md) — Release APK compilation, signing, platform targets, and Firebase deployment.

---

## ⚡ Golden Rules for Contributors & AI Agents
1. **Source Code is Ground Truth**: If documentation contradicts verified source code, investigate, test, and update the documentation.
2. **Never Break Financial Ledgers**: Always verify that running ledger balances (`ledger/{cid}`) add and subtract symmetrically.
3. **Keep Deletions Isolated**: Deleting a personal expense must never delete a group split; deleting a split must cascade cleanly across all chats to prevent double-reversal.
4. **Local Commits Only**: Follow the Conventional Commits specification and commit independently per task. Never push without explicit authorization.
