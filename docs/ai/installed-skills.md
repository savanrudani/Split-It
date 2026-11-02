# Installed & Investigated AI Tools and Skills Registry

This document records the official investigation, compatibility assessment, and installation status of AI development tools for SpiltPay.

---

## 1. Tool Investigation & Compatibility Matrix

| Tool Name | Official Repository | Intended Purpose | Antigravity Compatibility | Installation Status |
| :--- | :--- | :--- | :--- | :--- |
| **Ponytail** | `DietrichGebert/ponytail` | Enforces "lazy senior developer" rules: reuse existing code, YAGNI, standard library first, absolute minimum code. | **100% Compatible** (Standard Agent Skill & Rule) | **Installed & Configured** in `.agents/rules/coding-standards.md` & `.agents/skills/ponytail/` |
| **Graphify** | `Graphify-Labs/graphify` (PyPI: `graphifyy`) | Builds local AST code knowledge graph using Tree-sitter across 40+ languages. | **Compatible via CLI / uv** (Requires Python 3.10+ / uv tool) | **Documented for on-demand use**; Knowledge graph artifacts referenced |
| **Claude-Mem** | `thedotmack/claude-mem` | Cross-session memory via Claude Code lifecycle hooks (`SessionStart`, `PostToolUse`) with SQLite/Chroma. | **Partial / Claude Code Specific** (Antigravity does not execute Claude Code native lifecycle hooks) | **Functional Equivalent Implemented** via `docs/ai/task-history.md`, `technical-decisions.md`, and `ai-session-guide.md` |
| **UI UX Pro Max**| `nextlevelbuilder/ui-ux-pro-max-skill` | Design intelligence database (palettes, typography, Fintech design patterns, UX checklists). | **Compatible** (Agent Skill / Reference Data) | **Integrated into Project Rules & Skills** for Flutter & React UI development |

---

## 2. Detailed Tool Reports

### 2.1 Ponytail (`DietrichGebert/ponytail`)
* **License**: MIT
* **Core Philosophy**: *"The best code is the code you never wrote."*
* **Priority Ladder**:
  1. *Does this task/feature even need to exist?* (Skip unasked-for flexibility / YAGNI).
  2. *Is it already in the codebase?* (Reuse existing helpers in `core/utils/` or `data/services/`).
  3. *Can the standard library do it?*
  4. *Is there a native platform feature?*
  5. *Is there an already-installed dependency?* (Never add pub/npm packages for a few lines).
  6. *Can it be done in one line?*
  7. *Only then:* Write the absolute minimum code that works.
* **Implementation in SpiltPay**:
  * Configured as a permanent workspace skill in [`.agents/skills/ponytail/SKILL.md`](file:///d:/ALL/SpiltPay_v3/.agents/skills/ponytail/SKILL.md).
  * Enforced as a baseline rule in [`.agents/rules/coding-standards.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/coding-standards.md).

### 2.2 Graphify (`Graphify-Labs/graphify`)
* **Repository**: https://github.com/Graphify-Labs/graphify
* **Package**: `graphifyy` on PyPI
* **Mechanism**: Parses project source code deterministically using Tree-sitter AST, producing an interactive graph visualization (`graph.html`), summary (`GRAPH_REPORT.md`), and semantic graph JSON (`graph.json`).
* **Environment Assessment**:
  * Can be executed on demand using Python `uv tool run graphifyy` or `pipx run graphifyy`.
  * Safe to run locally; zero code leaves the machine.
  * Recommended for major multi-subsystem refactorings.

### 2.3 Claude-Mem (`thedotmack/claude-mem`)
* **Repository**: https://github.com/thedotmack/claude-mem
* **Mechanism**: Integrates with Claude Code's native lifecycle hooks (`SessionStart`, `UserPromptSubmit`, `PostToolUse`) to log tool observations into a local SQLite database and Chroma vector store.
* **Compatibility Limitation in Google Antigravity**:
  * Antigravity uses its own Google Deepmind agent architecture, customization discovery system (`.agents/`), and progressive disclosure model.
  * Antigravity does **not** execute Claude Code's proprietary `.claude/hooks/` runtime.
  * **Architectural Solution**: Rather than relying on a brittle external daemon, SpiltPay implements permanent, cross-agent persistent memory through standardized Markdown files in `docs/ai/`:
    * [`task-history.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/task-history.md) (every completed task & root cause).
    * [`technical-decisions.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/technical-decisions.md) (every architecture decision & rationale).
    * [`known-issues.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/known-issues.md) (current caveats).
  * This guarantees 100% compatibility across **Antigravity, Claude Code, Cursor, Codex, and Windsurf** without external runtime dependencies.

### 2.4 UI UX Pro Max (`nextlevelbuilder/ui-ux-pro-max-skill`)
* **Repository**: https://github.com/nextlevelbuilder/ui-ux-pro-max-skill
* **Mechanism**: Structured local database of UI styles, Fintech color palettes, typography pairings, and responsive guidelines for Flutter and React.
* **Implementation in SpiltPay**:
  * Core design tokens and high-contrast dark mode requirements are codified in [`AppColors`](file:///d:/ALL/SpiltPay_v3/spilt_native/lib/core/theme/app_colors.dart) and enforced in [`.agents/rules/coding-standards.md`](file:///d:/ALL/SpiltPay_v3/.agents/rules/coding-standards.md).
