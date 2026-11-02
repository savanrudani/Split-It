# AI Session Protocol & Mandatory Development Workflow

This protocol is **mandatory** for every AI coding agent (Antigravity, Claude Code, Cursor, Codex, Windsurf) working on SpiltPay.

---

## 1. Golden Directives

1. **Do Not Rush**: Precision and architectural safety are paramount. A single error in ledger calculation compromises user financial tracking.
2. **Never Break Existing Functionality**: Verify that changes do not alter unrelated features.
3. **No Unrequested Changes**: Implement strictly what the user asked for. Do not rewrite styles, change layouts, or rename variables arbitrarily.
4. **Independent Commits**: Each distinct bug fix or feature must have its own isolated local Git commit.
5. **No Automatic Pushing**: Never run `git push` unless explicitly authorized by the user.

---

## 2. The Mandatory 18-Step Workflow

Whenever assigned a task or bug fix, execute these 18 steps in order:

```mermaid
flowchart TD
    S1[1. Read Project Rules] --> S2[2. Read Feature & Architecture Docs]
    S2 --> S3[3. Check Git Status & Branch]
    S3 --> S4[4. Inspect Existing Implementation]
    S4 --> S5[5. Understand Complete User Flow]
    S5 --> S6[6. Identify Dependencies & Side Effects]
    S6 --> S7[7. Investigate Root Cause]
    S7 --> S8[8. Explain Plan if Complex]
    S8 --> S9[9. Implement ONLY Requested Change]
    S9 --> S10[10. Preserve Existing Functionality]
    S10 --> S11[11. Run Static Analysis: flutter analyze]
    S11 --> S12[12. Execute Regression Testing]
    S12 --> S13[13. Review Complete Git Diff]
    S13 --> S14[14. Update Relevant Documentation]
    S14 --> S15[15. Update docs/ai/task-history.md]
    S15 --> S16[16. Create Local Conventional Commit]
    S16 --> S17[17. Verify Git Status]
    S17 --> S18[18. Report Implementation & Commit ID]
```

### Detailed Step Requirements

* **STEP 1 — Read Project Rules**: Check [`.agents/rules/`](file:///d:/ALL/SpiltPay_v3/.agents/rules/) (`git-workflow.md`, `coding-standards.md`, `security-rules.md`, `architecture-rules.md`).
* **STEP 2 — Read Feature Docs**: Read the corresponding file in [`docs/features/`](file:///d:/ALL/SpiltPay_v3/docs/features/) and [`docs/architecture/`](file:///d:/ALL/SpiltPay_v3/docs/architecture/).
* **STEP 3 — Check Git Status**: Execute `git status`. Ensure clean branch or isolate user's uncommitted files.
* **STEP 4 — Inspect Implementation**: Locate exact source code files and read lines surrounding the behavior.
* **STEP 5 — Understand User Flow**: Trace from user UI action → event handler → Firestore operation → reactive UI rebuild.
* **STEP 6 — Identify Dependencies**: Check if changes affect running balances (`ledger/`), group splits (`splits/`), or chat cards (`chats/`).
* **STEP 7 — Root Cause Analysis**: Never mask bugs with superficial UI patches. Fix the core data or logic defect.
* **STEP 8 — Explain Plan**: If the change involves database schemas, financial ledger deltas, or major workflows, summarize your planned approach first.
* **STEP 9 — Implement Requested Change**: Apply minimal, clean, robust edits.
* **STEP 10 — Preserve Existing Logic**: Do not remove comments, docstrings, or unrelated handlers.
* **STEP 11 — Static Analysis**: Run `cd spilt_native; & "D:\ALL\app\flutter\bin\flutter.bat" analyze`. Fix any issues until output is `No issues found!`.
* **STEP 12 — Regression Testing**: Follow the test matrix in [`docs/development/testing.md`](file:///d:/ALL/SpiltPay_v3/docs/development/testing.md).
* **STEP 13 — Review Git Diff**: Execute `git diff` to ensure no accidental whitespace or unintended file edits occurred.
* **STEP 14 — Update Documentation**: Keep technical docs synchronized with the code.
* **STEP 15 — Record Task History**: Add a complete audit entry to [`docs/ai/task-history.md`](file:///d:/ALL/SpiltPay_v3/docs/ai/task-history.md).
* **STEP 16 — Conventional Local Commit**: Create an isolated commit following Conventional Commits (`fix: ...`, `feat: ...`). **Do not list file names in the commit description.**
* **STEP 17 — Verify Git Status**: Verify `git status` shows a clean working tree.
* **STEP 18 — Report to User**: Provide a concise summary and report the commit hash.
