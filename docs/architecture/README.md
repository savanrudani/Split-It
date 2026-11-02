# Architecture Documentation

This section provides in-depth technical blueprints and internal explanations of how SpiltPay works under the hood.

## Documents in this Section

1. [**System Overview (`system-overview.md`)**](./system-overview.md)
   - Monorepo directory map, component roles, and active vs. deprecated technologies.
2. [**Frontend Architecture (`frontend.md`)**](./frontend.md)
   - Flutter native architecture (`spilt_native`), Clean Architecture layout, layer separation, and state reactivity.
3. [**Backend Architecture (`backend.md`)**](./backend.md)
   - Firebase Cloud Functions v2, Node.js runtime, message trigger lifecycle, and 3-second debounce logic.
4. [**Database Schema (`database.md`)**](./database.md)
   - Complete Firestore collections, document structures, field types, security rules, and indexing strategy.
5. [**Authentication (`authentication.md`)**](./authentication.md)
   - Google Sign-In, Email/Password auth, user credential flow, and local profile caching.
6. [**Notifications (`notifications.md`)**](./notifications.md)
   - FCM HTTP v1 architecture, background isolates, local notification channels, and routing.
7. [**External Integrations (`integrations.md`)**](./integrations.md)
   - Dynamic NPCI UPI QR code generation, image memory caching, and Android `ACTION_SEND` intent force-sharing.
8. [**Data Flow & Ledgers (`data-flow.md`)**](./data-flow.md)
   - Two-way running balance algorithm, split deltas, optimistic updates, and cascade delete consistency.
9. [**Security & Privacy (`security.md`)**](./security.md)
   - Non-custodial architectural model, device contacts privacy, token protection, and input sanitization.
