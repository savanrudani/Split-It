---
name: flutter-performance
description: >-
  Use this skill to optimize Flutter reactive performance, prevent widget rebuild loops,
  memoize Firestore streams, ensure 60fps scrolling, and protect against double-taps.
---

# Flutter Performance & Optimization Skill

Tailored for **SpiltPay** native mobile client (`spilt_native/`, Flutter & Dart 3.7.0).

---

## 1. Stream Memoization (Preventing Flickering & Rebuilds)

### The Anti-Pattern
Instantiating Firestore stream queries inside `build()`:
```dart
// ❌ WRONG: Creates a new Stream instance on every build / setState!
// Causes StreamBuilder to disconnect, reconnect, flash loaders, and reset scroll!
@override
Widget build(BuildContext context) {
  return StreamBuilder(
    stream: FirestoreService.instance.getFriendsStream(uid),
    ...
  );
}
```

### The Production Pattern
Memoize streams in `initState()`:
```dart
// ✅ CORRECT: Persistent stream reference; widget updates reactively without tearing down.
late final Stream<List<FriendModel>> _friendsStream;

@override
void initState() {
  super.initState();
  _friendsStream = FirestoreService.instance.getFriendsStream(widget.currentUserId);
}
```

---

## 2. Double-Tap Prevention (Mutating Action Guards)

Every mutating button (Payment, Settlement, Split Creation, Delete, Remind) must be protected against accidental double taps:

```dart
bool _isProcessing = false;

Future<void> _handleAction() async {
  if (_isProcessing) return; // Guard against multi-taps
  setState(() => _isProcessing = true);
  try {
    await performOperation();
  } finally {
    if (mounted) setState(() => _isProcessing = false);
  }
}
```

---

## 3. List Performance & Virtualization
* Always use `ListView.builder` or `CustomScrollView` with `SliverList.builder`. Never use `ListView(children: [...])` for dynamic lists.
* Specify `itemExtent` or `prototypeItem` where card heights are uniform.
* Use `const` constructors wherever possible to prune the element rebuild tree.
* Avoid expensive layout passes (`IntrinsicHeight`, nested unconstrained columns).
