---
trigger: always_on
description: Security, privacy, and credentials safety rules for SpiltPay
---

# Security & Privacy Rules

SpiltPay facilitates financial expense coordination between individuals. Security and privacy cannot be compromised.

---

## 1. Non-Custodial Architecture (Zero Financial Liability)
* **Never introduce custodial wallets, balance holding, or escrow funds.**
* All money transfers must remain peer-to-peer between users' external bank accounts via official UPI apps.
* Never prompt for, store, or log sensitive banking credentials (account numbers, debit card details, PINs, OTPs).

---

## 2. Secrets & Repository Hygiene
* **Never commit secrets, private keys, service account JSONs, or environment tokens.**
* The Google API key in `google-services.json` must remain restricted to package `com.spiltapp.splitit` and verified Android SHA-1 certificates.
* Never hardcode test passwords or user tokens in code.

---

## 3. Cloud Firestore Security & Access Rules
* Never weaken or bypass Firestore Security Rules.
* Verify user ownership before writing to `users/{uid}` or `customExpenses/`.
* Restrict chat and ledger mutations strictly to the authorized participants of that chat ID.
* Ensure split deletions can only be performed by the split creator (`request.auth.uid == createdBy`).

---

## 4. User Privacy & Contacts Safety
* Device contacts read via `flutter_contacts` must **never be uploaded to external servers or persistent databases**.
* Contacts must be processed strictly in local device memory, sanitized to 10 digits, and queried in anonymous batches against Firestore.
