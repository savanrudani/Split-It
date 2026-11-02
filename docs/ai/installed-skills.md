# Installed & Active AI Skills Registry

This document records the official installation status, location, and operational roles of all AI development skills configured for SpiltPay.

---

## 1. Installed Skills Overview

Every skill is installed as a first-class agent skill inside `.agents/skills/` with standard YAML frontmatter (`name` and `description`). They are automatically discovered by Antigravity and multi-agent systems via progressive disclosure.

| Skill Name | Directory Location | Core Capability & Role | Source / Basis |
| :--- | :--- | :--- | :--- |
| **`ui-ux-pro-max`** | [`.agents/skills/ui-ux-pro-max/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/ui-ux-pro-max/SKILL.md) | Design intelligence engine: Fintech palettes, WCAG AAA/AA dark mode contrast, touch targets, button states, modal sheets, and layout anti-patterns. | `nextlevelbuilder/ui-ux-pro-max-skill` |
| **`claude-mem`** | [`.agents/skills/claude-mem/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/claude-mem/SKILL.md) | Persistent cross-session memory engine: queries past fixes in `task-history.md`, enforces ADRs in `technical-decisions.md`, and prevents context decay. | `thedotmack/claude-mem` |
| **`graphify`** | [`.agents/skills/graphify/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/graphify/SKILL.md) | AST code knowledge graph & dependency impact analysis: blast radius tracing across screens, models, and Firestore DAOs before refactoring. | `Graphify-Labs/graphify` |
| **`ponytail`** | [`.agents/skills/ponytail/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/ponytail/SKILL.md) | Minimalist senior developer framework: YAGNI, code reuse first, standard library second, minimum lines of clean code. | `DietrichGebert/ponytail` |
| **`flutter-performance`** | [`.agents/skills/flutter-performance/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/flutter-performance/SKILL.md) | Flutter reactive rendering, stream memoization in `initState()`, 60fps scrolling, and double-tap prevention on mutating financial actions. | Flutter & Dart best practices |
| **`project-understanding`** | [`.agents/skills/project-understanding/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/project-understanding/SKILL.md) | Fast architecture and domain orientation before touching any subsystem in SpiltPay. | SpiltPay Core Docs |
| **`safe-code-modification`** | [`.agents/skills/safe-code-modification/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/safe-code-modification/SKILL.md) | Scope-locking and preservation of financial invariants (ledger symmetry, non-custodial privacy). | SpiltPay Safety Rules |
| **`debugging`** | [`.agents/skills/debugging/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/debugging/SKILL.md) | Systematic 4-phase root-cause diagnosis across UI, Firestore streams, and native Android platform channels. | SpiltPay QA |
| **`documentation-maintenance`** | [`.agents/skills/documentation-maintenance/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/documentation-maintenance/SKILL.md) | Automatic synchronization of `docs/` and task audit logs upon every code modification. | SpiltPay Docs Rules |
| **`git-commit-management`** | [`.agents/skills/git-commit-management/`](file:///d:/ALL/SpiltPay_v3/.agents/skills/git-commit-management/SKILL.md) | Conventional Commits formatting, independent commits per task, and automated pre-commit static analysis checks. | SpiltPay Git Workflow |

---

## 2. Deep Dive: Key Specialized Skills

### 2.1 UI UX Pro Max (`ui-ux-pro-max`)
* **Purpose**: Prevents ugly, misaligned, low-contrast, or unresponsive UI implementations.
* **Key Guidelines Enforced**:
  * Semantic financial colors (Emerald for lent/positive, Rose for owed/negative, Indigo/Violet for primary CTAs).
  * Dark mode high contrast: No dark text on dark surfaces; minimum 4.5:1 for body and 7:1 for headings.
  * Ergonomic touch targets (minimum 48x48 dp).
  * Edge-to-edge modal sheets sticking to screen bottom.
  * In-card inline action bars for long-press rather than screen-blocking overlays.

### 2.2 Claude-Mem (`claude-mem`)
* **Purpose**: Solves the context loss problem between different AI conversations and models.
* **Key Guidelines Enforced**:
  * **Memory Retrieval**: Before modifying code, read `docs/ai/task-history.md` to see what was previously done and `docs/ai/technical-decisions.md` to avoid violating architectural decisions.
  * **Memory Recording**: After finishing a task, record an audit entry detailing Task ID, user request, root cause, implementation, tests, and commit reference.
  * **Ground Truth**: Real source code is always the single source of truth over documentation.

### 2.3 Graphify (`graphify`)
* **Purpose**: Maps caller-callee graphs and prevents breaking changes when editing shared files.
* **Key Guidelines Enforced**:
  * Upward tracing: Find every screen or widget calling a modified method.
  * Downward tracing: Find every Firestore collection, subcollection, or document modified.
  * Structural verification: Ensure `fromMap` and `toMap` serialization match across chat cards, split sheets, and expense records.

### 2.4 Flutter Performance (`flutter-performance`)
* **Purpose**: Eliminates flickering, unwanted scroll-position jumps, and accidental duplicate financial submissions.
* **Key Guidelines Enforced**:
  * Stream memoization: Firestore streams must be created in `initState()`, never in `build()` or inline `setState()`.
  * Double-tap guards: Every button that mutates balances, deletes items, or sends reminders must have an `_isProcessing` boolean guard.
  * 60fps scrolling: Use `ListView.builder` and `const` widgets throughout.
