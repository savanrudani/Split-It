---
name: ui-ux-pro-max
description: >-
  Use this skill to design, review, and implement world-class UI and UX across SpiltPay.
  Provides comprehensive design intelligence: Fintech color tokens, dark mode WCAG AAA/AA
  contrast rules, typography pairings, responsive mobile layouts, touch target minimums,
  button states, and anti-patterns prevention.
---

# UI UX Pro Max Skill (Design Intelligence Engine)

Based on the open-source **UI UX Pro Max** design intelligence framework (`nextlevelbuilder/ui-ux-pro-max-skill`), tailored specifically for **SpiltPay** (Flutter mobile client & React reference web client).

---

## 1. Core Philosophy & Design Identity

SpiltPay is a peer-to-peer expense manager and shared ledger built for college roommates, hostel mates, and peers.
The user experience must feel:
* **Effortless & Fast**: Transactions, splits, and messages must register with zero friction or visual lag.
* **Financially Clear**: Ledgers and balances must never be ambiguous; money to pay vs. money to receive must be instantaneously recognizable.
* **Modern & Punchy**: High-contrast dark mode with vibrant neon accents and soft elevated cards.

---

## 2. Design Tokens & Color Palettes

### 2.1 Semantic Financial Color Tokens
| Semantic Role | Hex Token | Light Mode Usage | Dark Mode Usage |
| :--- | :--- | :--- | :--- |
| **Positive / Receive (Lent)** | `#10B981` (Emerald 500) | `+₹150.00` badge, settlement banners, confirmation checkmarks | `#34D399` (Emerald 400) on `#0B0F19` |
| **Negative / Pay (Owed)** | `#EF4444` (Rose 500) | `-₹150.00` badge, payment request alerts, unpaid warning cards | `#F87171` (Rose 400) on `#0B0F19` |
| **Neutral / Settled** | `#6B7280` (Gray 500) | `₹0.00`, settled tags, timestamp text | `#9CA3AF` (Gray 400) |
| **Brand Primary Gradient** | `[#6366F1, #8B5CF6]` | Action buttons, app bar accents, split cards | `[#818CF8, #A78BFA]` with glow |
| **Brand Surface Dark** | `#0B0F19` & `#111827` | N/A | Scaffold background & base layer |
| **Brand Card Dark** | `#1E293B` & `#161E31` | N/A | Cards, modals, chat bubbles |
| **Brand Card Light** | `#FFFFFF` & `#F8FAFC` | Scaffold background & cards | N/A |

### 2.2 Dark Mode High-Contrast Enforcement
> [!IMPORTANT]
> **WCAG AAA/AA Rule**: Never render unstyled `Text` widgets inside dark containers.
* **Title / Headers**: `isDark ? Colors.white : const Color(0xFF1A1A2E)` (Contrast ratio > 12:1).
* **Body / Content**: `isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155)` (Contrast ratio > 7:1).
* **Secondary / Subtitles**: `isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)` (Contrast ratio > 4.5:1).
* **Muted / Timestamps**: `isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)`.
* **Never use** `#64748B` or `#475569` for primary readable text on dark cards (`#1E293B`).

---

## 3. Component Design & Interaction Rules

### 3.1 Button States & Double-Tap Prevention
Every financial or mutating action button (Pay, Settle, Delete, Remind, Save Split, Create Expense) must adhere to the 4-state lifecycle:

1. **Active / Enabled**: Full opacity (1.0), vibrant color token, elevation 2-4dp.
2. **Pressed**: Visual feedback via ripple or scale down to 0.98.
3. **Processing / In-Flight**:
   * Spinner/loader inside the button or full-screen `ProcessingOverlay`.
   * Rejects subsequent taps (`_isProcessing` boolean guard).
   * Prevents duplicate financial operations or multiple ledger adjustments.
4. **Disabled / Cooldown (e.g. 30-min Remind)**:
   * Opacity reduced to `0.45` or grayscale tone.
   * Button remains interactive only to show an informative Toast/Snackbar: *"Reminder cooldown active. You can remind again in X minutes."*

### 3.2 Modal Bottom Sheets
* **Edge-to-Edge Width**: Bottom sheets (like `SplitModal`, `SettingsModal`) must occupy full screen width without awkward side margins.
* **Sticky to Bottom**: Must stick cleanly to the bottom edge (`margin: EdgeInsets.zero`).
* **Drag Handle**: Top center bar (`width: 40`, `height: 4`, `borderRadius: 2`, muted color).
* **Keyboard Insets**: Handle dynamic on-screen keyboard with `padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom)`.
* **Rounded Top Corners**: `BorderRadius.vertical(top: Radius.circular(20))`.

### 3.3 Long-Press In-Card Actions
* Never cover the entire screen with a massive destructive delete card on long press.
* Use **In-Card Expansion**: Reveal an inline action bar at the bottom of the pressed card (e.g., `[ ✏️ Edit ]` and `[ 🗑️ Delete ]` side-by-side).
* Dismiss inline actions when tapping anywhere outside the card or tapping Cancel.

### 3.4 Touch Targets & Ergonomics
* Minimum interactive touch target: **48 x 48 dp** (Material 3 standard).
* Icons inside buttons must have sufficient padding (`EdgeInsets.all(12)`).
* Primary action buttons placed within the bottom ergonomic "thumb zone" for one-handed operation.

---

## 4. Typography Hierarchy
* **App Font**: Inter or Poppins / Outfit styling.
* **Display Amounts**: 28sp – 32sp, SemiBold / Bold (`FontWeight.w700`), `letterSpacing: -0.5`.
* **Section Titles**: 18sp – 20sp, SemiBold (`FontWeight.w600`).
* **Card Titles & User Names**: 15sp – 16sp, Medium / SemiBold (`FontWeight.w600`).
* **Body / Subtitles**: 13sp – 14sp, Regular (`FontWeight.w400`).
* **Badges & Timestamps**: 11sp – 12sp, Medium (`FontWeight.w500`).

---

## 5. UI/UX Anti-Patterns Checklist (Never Do)
* ❌ **Flickering Lists**: Never re-create Firestore streams in `build()` or `setState()`. Always memoize in `initState()`.
* ❌ **Unresponsive Taps**: Never leave the UI frozen without a spinner or progress indicator during async network calls.
* ❌ **Invisible Text**: Never let system dark mode render dark text on dark surfaces.
* ❌ **Ambiguous Financial Status**: Never display an amount without clarifying whether it is owed or to be received.
* ❌ **Abrupt Scroll Resets**: Never force a list view back to index 0 when selecting an item or toggling a checkbox.
