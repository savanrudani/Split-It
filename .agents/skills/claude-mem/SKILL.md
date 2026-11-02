---
name: claude-mem
description: >-
  Use this skill to manage persistent cross-session memory and prevent context degradation
  across AI coding sessions. Enforces memory indexing, task audit trails, architectural
  decision records (ADR) synchronization, and historical context retrieval.
---

# Claude-Mem Skill (Persistent Cross-Session Memory Engine)

Based on the **Claude-Mem** persistent memory framework (`thedotmack/claude-mem`), adapted to provide a cross-agent, zero-dependency memory architecture across Google Antigravity, Claude Code, Cursor, Codex, and Windsurf.

---

## 1. Problem Statement & Architecture

### The Context Decay Problem
Large Language Models reset or truncate their context windows across sessions. Without a persistent memory engine, subsequent AI coding agents:
* Repeat previously resolved bugs.
* Break delicate architectural invariants (e.g. two-way ledger symmetry).
* Invent non-existent fields or APIs.
* Overwrite intentional design decisions.

### The Claude-Mem Solution for SpiltPay
Rather than relying on proprietary hooks or unstable local daemon processes, **Claude-Mem** establishes a **file-backed, deterministic memory system** residing permanently in `docs/ai/`:

```mermaid
graph LR
    subgraph Memory Store [Permanent Memory Store]
        TH[docs/ai/task-history.md]
        TD[docs/ai/technical-decisions.md]
        KI[docs/ai/known-issues.md]
        AD[docs/architecture/*.md]
    end

    subgraph Agent Cycle [Agent Session Lifecycle]
        Init[Session Start] -->|1. Query Memory| TH
        Init -->|2. Check ADRs| TD
        Work[Execute Task / Fix Bug] --> Verification[Static Analysis & Tests]
        Verification -->|3. Record Memory| TH
        Verification -->|4. Update ADRs| TD
    end
```

---

## 2. Memory Retrieval Protocol (Read First)

Before writing or editing any code in SpiltPay, execute this memory query protocol:

1. **Check Task History (`docs/ai/task-history.md`)**:
   * Search for the feature or screen being worked on.
   * Review past bugs, root causes, and regressions previously fixed.
   * *Example*: Before touching split deletion, notice that `TASK-20261101-01` already solved the double ledger reversal by implementing `deleteSplitCascade`.
2. **Review Technical Decisions (`docs/ai/technical-decisions.md`)**:
   * Review Architectural Decision Records (ADRs) to understand *why* code was designed a certain way.
   * *Example*: `ADR-001` (Symmetrical Two-Way Ledger) mandates that `balance_A == -balance_B` at all times.
3. **Inspect Known Issues (`docs/ai/known-issues.md`)**:
   * Verify whether the issue is already cataloged or has documented constraints.

---

## 3. Observation & Memory Recording Protocol (Write Back)

Whenever a task, bug fix, or refactor is completed, log an observation entry in `docs/ai/task-history.md`:

```markdown
### Task ID: `TASK-YYYYMMDD-XX`
* **Date**: YYYY-MM-DD
* **Commit**: `<short-hash>` (`<commit title>`)
* **User Requirement**: What the user requested or reported.
* **Root Causes Identified**: Deep underlying issue in code/data.
* **Implementation Details**: Surgical modifications performed.
* **Behavior Before**: Exact flawed state.
* **Behavior After**: Verified working state.
* **Tests Executed**: Static analysis output and device verification.
* **Remaining Limitations**: Any future follow-ups or constraints.
```

---

## 4. Context Compression Rules

1. **Keep Audit Logs Compact**: Record facts, root causes, and solutions. Avoid raw diff dumps.
2. **Synchronize System Docs in Real-Time**: If a database schema or service method changes, update `docs/architecture/database-schema.md` in the exact same commit.
3. **Ground Truth Directive**: If documentation ever contradicts the source code, the source code is the single source of truth. Investigate, verify with real tests, and update the memory docs.
