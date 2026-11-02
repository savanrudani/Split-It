---
trigger: always_on
description: Mandatory testing, static analysis, and verification rules for SpiltPay
---

# Testing & Quality Assurance Rules

Every change made to SpiltPay must be verified against actual code execution.

---

## 1. Absolute Rule on Testing Claims
* **Never claim tests passed unless you actually executed them.**
* If testing is impossible (e.g. no phone connected, missing toolchain), explain the limitation honestly to the user rather than faking test output.

---

## 2. Static Analysis Requirement
Before creating any commit, static analysis must be executed inside `spilt_native`:
```powershell
cd d:\ALL\SpiltPay_v3\spilt_native
& "D:\ALL\app\flutter\bin\flutter.bat" analyze
```
* **Required Result**: `No issues found!`
* Zero errors and zero critical warnings.

---

## 3. Financial Regression Checklist
When modifying ledger, payment, or split code:
1. **Ledger Symmetry**: Confirm `balance_A == -balance_B`.
2. **Split Cascade Deletion**: Confirm deleting a split cleans all participants' chats, reverses the ledger once, and deletes the split document.
3. **Expense Deletion Isolation**: Confirm deleting an expense from the Expense tab only hides it locally without deleting the group split or mutating ledgers.
4. **Physical Device Validation**: When a physical phone is connected over ADB, install the release APK (`adb install -r ...`) and verify foreground execution.
