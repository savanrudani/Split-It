---
name: graphify
description: >-
  Use this skill to map codebase dependencies, generate AST knowledge graphs, and perform
  impact analysis before refactoring or modifying shared models, services, and widgets.
---

# Graphify Skill (AST Knowledge Graph & Dependency Analysis)

Based on the **Graphify** codebase knowledge graph framework (`Graphify-Labs/graphify`), tailored for analyzing dependency graphs, call flows, and structural blast radiuses across **SpiltPay**.

---

## 1. Core Purpose & Architectural Blast Radius

Before modifying shared data structures, services, or models in SpiltPay, an agent must map the **blast radius** (all upstream callers and downstream consumers) to prevent unintended side effects and broken financial invariants.

```mermaid
graph TD
    subgraph Presentation Layer
        CS[chat_screen.dart]
        HS[home_screen.dart]
        SS[splits_tab_screen.dart]
        ES[expense_tab_screen.dart]
        SM[split_modal.dart]
    end

    subgraph Data & Service Layer
        FS[firestore_service.dart]
        AS[auth_service.dart]
        M_SPLIT[split_model.dart]
        M_MSG[message_model.dart]
        M_LEDGER[ledger_model.dart]
    end

    subgraph Backend / Cloud
        CF_FCM[Cloud Functions: onNewMessage]
        DB[(Cloud Firestore)]
    end

    CS --> FS
    SS --> FS
    ES --> FS
    SM --> FS
    HS --> FS

    FS --> DB
    DB --> CF_FCM

    FS --> M_SPLIT
    FS --> M_MSG
    FS --> M_LEDGER
```

---

## 2. Dependency Impact Analysis Protocol

Before modifying any file in `spilt_native/lib/data/` or `spilt_native/lib/core/`:

### Step 1: Upward Dependency Tracing (Who calls this?)
Search for all references across `spilt_native/lib/`:
```powershell
# Example: Tracing callers of deleteSplitCascade
Get-ChildItem -Path spilt_native\lib -Recurse -Filter "*.dart" | Select-String "deleteSplitCascade"
```
* Identify all screens and widgets invoking this method.
* Verify that every caller handles the return type, loading states, and error handling consistently.

### Step 2: Downward Dependency Tracing (What does this touch?)
Trace which Firestore collections or native platform channels are impacted:
* `splits/{splitId}`
* `ledger/{chatId}`
* `chats/{chatId}/messages/{messageId}`
* `users/{uid}/customExpenses/{expenseId}`
* Verify that mutations satisfy the **Financial Data Integrity Invariants** in `.agents/rules/architecture-rules.md`.

### Step 3: Ripple Effect Verification
* If changing a model property (e.g. in `SplitModel`):
  * Check `fromMap()` and `toMap()` serialization.
  * Check `SplitCard` UI rendering in `presentation/widgets/chat/`.
  * Check `splits_tab_screen.dart` and `expense_tab_screen.dart`.
  * Verify backwards compatibility with existing Firestore documents.

---

## 3. On-Demand Tool Execution (Optional Full Visualization)

When undertaking massive architectural refactorings, `graphify` can be executed locally via Python to generate an interactive HTML dependency graph:

```powershell
# Run graphify on the Flutter codebase
pip install graphifyy
graphify spilt_native/lib/ --output docs/architecture/graph.html
```

* Generates `graph.html` (interactive force-directed visual graph).
* Generates `graph.json` (machine-readable node/edge registry).
* Generates `GRAPH_REPORT.md` (summary of isolated components, cycles, and hubs).
