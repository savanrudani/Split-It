# Architecture Decision Records (ADRs) & Technical Rationale

This document records the foundational architectural decisions made in SpiltPay, detailing the context, decisions, trade-offs, and rejected alternatives.

---

## ADR 1: Native Flutter Client (`spilt_native`) vs. WebView Hybrid Wrapper (`spilt_flutter`)
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  The initial prototype embedded the React web client inside an Android WebView container (`spilt_flutter`). While functional for early prototyping, users experienced occasional touch latency, complex bidirectional JavaScript bridges, and Webview-specific Google Sign-In security blocks (`disallowed_useragent`).
* **Decision**:
  Rewrite the mobile client as a 100% pure native Flutter application (`spilt_native`, package `com.spiltapp.splitit`, app title **SplitIt**).
* **Rationale & Trade-offs**:
  * **Pros**: Native 60fps scrolling, zero WebView bridging overhead, native Google Sign-In SDK, seamless device contacts access via native APIs, instant QR intent dispatch.
  * **Cons**: Required re-implementing UI components in Flutter Dart while maintaining 1:1 parity with the React web benchmark.
* **Rejected Alternative**: Continuing with the WebView shell and attempting to patch JavaScript interface methods.

---

## ADR 2: Dynamic NPCI QR Image Force-Sharing vs. Payment Gateways / Deep Links
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Group expense apps typically require users to settle debts. However:
  1. Payment aggregators (Razorpay, Cashfree) require corporate registration and charge 2–3% transaction fees.
  2. URL deep links (`upi://pay?pa=...`) fail on modern Android due to package visibility restrictions and banking app security policies.
* **Decision**:
  Dynamically render an NPCI-compliant UPI QR code in device memory and dispatch it directly to external UPI applications (Google Pay, PhonePe, Paytm, FamPay, BHIM) using Android's native `Intent.ACTION_SEND` image intent.
* **Rationale & Trade-offs**:
  * **Pros**: Zero payment gateway commissions, no custodial money liability, 100% bypass of URL deep-link blocking, works with all major Indian UPI applications.
  * **Cons**: Requires payee to have a valid UPI ID (VPA) registered in their SpiltPay profile.

---

## ADR 3: Symmetrical Bidirectional Ledger Model
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Roommates and students have ongoing running debts that accumulate across multiple daily meals and groceries. Forcing immediate settlement per transaction creates high friction.
* **Decision**:
  Maintain a single document per friend pair at `ledger/{getChatId(uidA, uidB)}` storing `{ [uidA]: balanceA, [uidB]: balanceB }` where $\text{balanceA} == -\text{balanceB}$.
* **Rationale & Trade-offs**:
  * **Pros**: Atomic transactions, mathematically impossible for ledger to desynchronize, automatic direction inversion when overpaying.
  * **Rejected Alternative**: Storing separate independent balance records for each user in their own profile subcollection (prone to distributed transaction desynchronization).

---

## ADR 4: In-Memory Month/Year Filtering vs. Firestore Composite Indexes
* **Date**: October 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Querying splits and expenses by `participants == uid AND month == X AND year == Y AND createdAt DESC` in Firestore requires composite index creation. If an index is missing or building, queries crash with `FAILED_PRECONDITION`.
* **Decision**:
  Query Firestore using single-field clauses (`arrayContains: myUid` or `where('uid', isEqualTo: myUid)`), and filter by month/year in-memory within client stream transformers.
* **Rationale & Trade-offs**:
  * **Pros**: Zero composite index dependencies, immediate development agility, zero query crashes. Given that active student users accumulate hundreds (not millions) of expenses per year, client-side filtering runs in <2ms with negligible memory impact.

---

## ADR 5: Cascade Split Operations with Isolated Personal Expense Hiding
* **Date**: November 2026
* **Status**: **Accepted & Implemented**
* **Context**:
  Previously, deleting a split from **My Splits** tab deleted the split document and reversed the ledger, but left the message card in chat. Clicking delete in chat reversed the ledger a second time. Additionally, deleting a personal expense riskily threatened group records.
* **Decision**:
  1. Split deletion cascades synchronously: reverses ledger once, deletes all participants' chat cards, and deletes the split doc.
  2. Chat split deletion invokes the same cascade logic.
  3. Personal expense deletion uses `hideSplitExpense` (`hiddenForExpenses` arrayUnion), leaving group splits and ledgers untouched.
* **Rationale**: Complete consistency between My Splits, Chat, and Expense tabs with zero duplicate ledger adjustments.
