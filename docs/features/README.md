# SpiltPay Feature Business Logic Specifications

This directory contains functional and technical specifications for every core feature in SpiltPay.

Each specification covers:
1. Feature purpose & user journeys.
2. Complete business logic & rules.
3. Frontend presentation & components.
4. Backend triggers & database operations.
5. Deletion, update, and error-handling behaviors.
6. Edge cases and testing requirements.

---

## Feature Index

* [**In-App Chat (`chat.md`)**](./chat.md)
  - P2P messaging, financial cards, double-tick read receipts, 30-minute reminder cooldown, dispute flows, and deletion.
* [**Expense Tracker (`expenses.md`)**](./expenses.md)
  - Personal monthly/yearly financial tracking, custom vs. split expenses, isolated expense hiding, and month navigation.
* [**Split Payments Engine (`split-payments.md`)**](./split-payments.md)
  - Equal, Custom, and Extra+Equal split modes, built-in calculator, edit deltas, and cascade deletion.
* [**Personal Payments & Settlements (`personal-payments.md`)**](./personal-payments.md)
  - UPI app selector, QR force-sharing, manual copy fallback, cash settlements, and overpayment auto-inversion.
* [**Notifications (`notifications.md`)**](./notifications.md)
  - FCM push notification delivery, 3-second debounce logic, and direct chat deep-linking.
* [**Authentication & Friends (`authentication.md`)**](./authentication.md)
  - Google Sign-In, profile onboarding, multi-UPI management, phone search, contact matching, and mutual requests.
