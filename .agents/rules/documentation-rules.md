---
trigger: always_on
description: Mandatory documentation maintenance and synchronization rules for SpiltPay
---

# Documentation Maintenance Rules

Documentation in SpiltPay is a first-class engineering artifact. Stale, inaccurate, or imaginary documentation compromises cross-agent reliability.

---

## 1. Ground Truth Directive
* **The actual source code is the single source of truth.**
* If documentation contradicts the verified implementation in code, the documentation must be investigated, tested, and corrected based on real code.
* **Never invent implementation details, APIs, or database fields that do not exist.**

---

## 2. Synchronization Requirements
Whenever an existing feature is modified:
1. Identify all affected documentation in [`docs/features/`](file:///d:/ALL/SpiltPay_v3/docs/features/) and [`docs/architecture/`](file:///d:/ALL/SpiltPay_v3/docs/architecture/).
2. Update the affected files to reflect the new implementation.
3. If a new architectural pattern or technology is introduced, update [`docs/architecture/`](file:///d:/ALL/SpiltPay_v3/docs/architecture/) and record an ADR in [`docs/ai/technical-decisions.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/technical-decisions.md).
4. Include documentation updates **in the same Git commit** as the code changes.

---

## 3. Mandatory Task History Logging
Every completed task, bug fix, or refactor must be documented in [`docs/ai/task-history.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/task-history.md):
* Task ID and Date.
* Original user requirement or bug description.
* Root cause identified.
* Implementation details.
* Previous behavior vs. new behavior.
* Tests executed and verification output.
* Related Git commit hash.
* Any remaining constraints or follow-up items.
