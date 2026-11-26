import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/chat_id.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/split_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/firestore_service.dart';
import '../../../core/widgets/shake_widget.dart';
import '../../../data/models/expense_category.dart';
import 'widgets/general_calculator.dart';

class _ItemEntry {
  final TextEditingController name;
  final TextEditingController price;
  final GlobalKey<ShakeWidgetState> shakeKey = GlobalKey<ShakeWidgetState>();
  final GlobalKey<ShakeWidgetState> priceShakeKey = GlobalKey<ShakeWidgetState>();
  _ItemEntry({String nameText = '', String priceText = ''})
      : name = TextEditingController(text: nameText),
        price = TextEditingController(text: priceText);

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class _ChipData {
  final String name;
  final String? photo;
  final bool isMe;
  final double estimatedWidth;
  const _ChipData({
    required this.name,
    this.photo,
    required this.isMe,
    required this.estimatedWidth,
  });
}

class SplitModal extends StatefulWidget {
  final UserModel user;
  final List<FriendModel> friends;
  final List<FriendModel> preSelectedFriends;
  final VoidCallback onClose;
  final bool isEdit;
  final SplitModel? initialSplit;

  const SplitModal({
    super.key,
    required this.user,
    required this.friends,
    this.preSelectedFriends = const [],
    required this.onClose,
    this.isEdit = false,
    this.initialSplit,
  });

  @override
  State<SplitModal> createState() => SplitModalState();
}

class SplitModalState extends State<SplitModal> {
  // step: 'friends' -> 'form' -> 'preview'
  late String _step;
  late List<FriendModel> _selectedFriends;
  String _friendSearch = '';
  bool _isSearchOpen = false;
  final _friendSearchController = TextEditingController();
  final _formScrollController = ScrollController();
  final _trayScrollController = ScrollController();
  final _friendsListScrollController = ScrollController();
  String _selectedCategory = '';

  final _splitNameController = TextEditingController();
  final _manualTotalController = TextEditingController();
  final _noteController = TextEditingController();

  // By Items vs Total Only
  bool _useItems = false;
  final List<_ItemEntry> _items = [_ItemEntry()];

  String _splitType = 'equal'; // 'equal', 'custom+equal', 'custom'
  final Map<String, TextEditingController> _customControllers = {};
  final Map<String, TextEditingController> _extraControllers = {};

  bool _loading = false;
  String _error = '';

  // Validation & Error animation states
  bool _nameHasError = false;
  bool _totalHasError = false;
  int? _errorItemIndex;
  int? _errorItemPriceIndex;
  Timer? _errorResetTimer;

  // Persistent error text messages (cleared when user types)
  String _nameError = '';
  String _totalError = '';
  int? _itemErrorIndex;
  String _itemErrorText = '';
  int? _itemPriceErrorIndex;
  String _itemPriceErrorText = '';

  final _splitNameShakeKey = GlobalKey<ShakeWidgetState>();
  final _splitTotalShakeKey = GlobalKey<ShakeWidgetState>();
  final Set<String> _removingFriendUids = {};

  List<FriendModel> get _filteredFriends {
    final filtered = widget.friends.where((f) {
      if (_friendSearch.isEmpty) return true;
      return f.name.toLowerCase().contains(_friendSearch.toLowerCase());
    }).toList();

    filtered.sort((a, b) {
      final aRecent = _recentSplitsCount[a.uid] ?? 0;
      final bRecent = _recentSplitsCount[b.uid] ?? 0;
      if (bRecent != aRecent) {
        return bRecent.compareTo(aRecent);
      }
      final aTotal = _totalSplitsCount[a.uid] ?? 0;
      final bTotal = _totalSplitsCount[b.uid] ?? 0;
      if (bTotal != aTotal) {
        return bTotal.compareTo(aTotal);
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return filtered;
  }

  void _triggerErrorFlash({bool name = false, bool total = false, int? itemIndex, int? itemPriceIndex}) {
    _errorResetTimer?.cancel();
    setState(() {
      _nameHasError = name;
      _totalHasError = total;
      _errorItemIndex = itemIndex;
      _errorItemPriceIndex = itemPriceIndex;
    });
    _errorResetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() {
          _nameHasError = false;
          _totalHasError = false;
          _errorItemIndex = null;
          _errorItemPriceIndex = null;
        });
      }
    });
  }

  bool handleBackPress() {
    if (_step == 'preview') {
      setState(() => _step = 'form');
      return true;
    } else if (_step == 'form') {
      if (widget.isEdit) {
        return false;
      }
      setState(() => _step = 'friends');
      return true;
    } else if (_step == 'friends') {
      if (_isSearchOpen) {
        setState(() {
          _isSearchOpen = false;
          _friendSearch = '';
          _friendSearchController.clear();
        });
        return true;
      }
      return false;
    }
    return false;
  }

  // Split frequencies for smart friend sorting
  Map<String, int> _recentSplitsCount = {};
  Map<String, int> _totalSplitsCount = {};

  // Preview data
  Map<String, double> _splitDetails = {};
  String _selectedIdentifierColor = '';

  static const List<String> _identifierColors = [
    '#FF5252', // Coral Red
    '#FFB800', // Amber Gold
    '#10B981', // Emerald Green
    '#06B6D4', // Ocean Cyan
    '#3B82F6', // Royal Blue
    '#A855F7', // Violet Purple
  ];

  @override
  void initState() {
    super.initState();
    if (widget.isEdit && widget.initialSplit != null) {
      final init = widget.initialSplit!;
      _step = 'form';
      _splitNameController.text = init.splitName;
      _noteController.text = init.note;
      _splitType = init.splitType.isNotEmpty ? init.splitType : 'equal';
      _selectedIdentifierColor = init.identifierColor;
      _selectedCategory = init.category;

      // Load friends
      _selectedFriends = widget.friends
          .where((f) => init.participants.contains(f.uid) && f.uid != widget.user.uid)
          .toList();
      for (final pUid in init.participants) {
        if (pUid != widget.user.uid && pUid != 'me' && !_selectedFriends.any((f) => f.uid == pUid)) {
          _selectedFriends.add(FriendModel(
            uid: pUid,
            name: 'Friend',
          ));
        }
      }

      // Load items or manual total
      if (init.items.isNotEmpty) {
        _useItems = true;
        _items.clear();
        for (final it in init.items) {
          _items.add(_ItemEntry(
            nameText: it.name,
            priceText: it.price > 0 ? it.price.toStringAsFixed(2) : '',
          ));
        }
      } else {
        _useItems = false;
        _manualTotalController.text = init.total > 0 ? init.total.toStringAsFixed(2) : '';
      }

      // Load custom amounts
      if (init.splitType == 'custom') {
        for (final entry in init.splitDetails.entries) {
          final key = (entry.key == widget.user.uid) ? 'me' : entry.key;
          _customControllers[key] = TextEditingController(text: entry.value > 0 ? entry.value.toStringAsFixed(2) : '');
        }
      } else if (init.splitType == 'custom+equal') {
        if (init.extraAmounts.isNotEmpty) {
          for (final entry in init.extraAmounts.entries) {
            final key = (entry.key == widget.user.uid) ? 'me' : entry.key;
            if (entry.value > 0) {
              final formatted = entry.value == entry.value.roundToDouble()
                  ? entry.value.toInt().toString()
                  : entry.value.toStringAsFixed(2);
              _extraControllers[key] = TextEditingController(text: formatted);
            }
          }
        } else if (init.splitDetails.isNotEmpty) {
          // Reconstruct extra amounts from splitDetails if split was created before extraAmounts persistence
          final positiveValues = init.splitDetails.values.where((v) => v > 0).toList();
          final minShare = positiveValues.isNotEmpty ? positiveValues.reduce((a, b) => a < b ? a : b) : 0.0;
          for (final entry in init.splitDetails.entries) {
            final key = (entry.key == widget.user.uid) ? 'me' : entry.key;
            final extra = (entry.value - minShare).clamp(0.0, init.total);
            if (extra > 0.01) {
              final formatted = extra == extra.roundToDouble()
                  ? extra.toInt().toString()
                  : extra.toStringAsFixed(2);
              _extraControllers[key] = TextEditingController(text: formatted);
            }
          }
        }
      }
    } else {
      _selectedFriends = List.from(widget.preSelectedFriends);
      _step = _selectedFriends.isNotEmpty ? 'form' : 'friends';
    }
    _initParticipantControllers();
    _recentSplitsCount = Map.from(FirestoreService.instance.cachedRecentSplitsCount);
    _totalSplitsCount = Map.from(FirestoreService.instance.cachedTotalSplitsCount);
    if (_recentSplitsCount.isEmpty && _totalSplitsCount.isEmpty) {
      _loadSplitFrequencies();
    }
  }

  Future<void> _loadSplitFrequencies() async {
    if (_recentSplitsCount.isNotEmpty || _totalSplitsCount.isNotEmpty) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('splits')
          .where('participants', arrayContains: widget.user.uid)
          .get();

      final now = DateTime.now();
      final Map<String, int> recent = {};
      final Map<String, int> total = {};

      for (final doc in snap.docs) {
        final data = doc.data();
        final participants = List<String>.from(data['participants'] ?? []);
        final ts = data['createdAt'];
        DateTime? dt;
        if (ts is Timestamp) {
          dt = ts.toDate();
        } else if (ts is String) {
          dt = DateTime.tryParse(ts);
        }

        final isRecent = dt != null && now.difference(dt).inDays <= 30;

        for (final p in participants) {
          if (p == widget.user.uid || p == 'me') continue;
          total[p] = (total[p] ?? 0) + 1;
          if (isRecent) {
            recent[p] = (recent[p] ?? 0) + 1;
          }
        }
      }

      if (mounted) {
        setState(() {
          _recentSplitsCount = recent;
          _totalSplitsCount = total;
        });
      }
    } catch (_) {}
  }

  void _initParticipantControllers() {
    _customControllers.putIfAbsent('me', () => TextEditingController());
    _extraControllers.putIfAbsent('me', () => TextEditingController());

    for (final f in _selectedFriends) {
      _customControllers.putIfAbsent(f.uid, () => TextEditingController());
      _extraControllers.putIfAbsent(f.uid, () => TextEditingController());
    }
  }

  @override
  void dispose() {
    _errorResetTimer?.cancel();
    _friendSearchController.dispose();
    _formScrollController.dispose();
    _trayScrollController.dispose();
    _friendsListScrollController.dispose();
    _splitNameController.dispose();
    _manualTotalController.dispose();
    _noteController.dispose();
    for (final item in _items) {
      item.dispose();
    }
    for (final c in _customControllers.values) {
      c.dispose();
    }
    for (final c in _extraControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _itemsTotal => _items.fold(
        0.0,
        (acc, item) => acc + (double.tryParse(item.price.text.trim()) ?? 0.0),
      );

  double get _total => _useItems
      ? _itemsTotal
      : (double.tryParse(_manualTotalController.text.trim()) ?? 0.0);

  void _toggleFriend(FriendModel friend) {
    final exists = _selectedFriends.any((f) => f.uid == friend.uid);
    if (exists) {
      if (_removingFriendUids.contains(friend.uid)) return;
      _removeFriendWithAnimation(friend);
    } else {
      HapticFeedback.selectionClick();
      setState(() {
        _selectedFriends.add(friend);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_trayScrollController.hasClients) {
          _trayScrollController.animateTo(
            _trayScrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      });
      _initParticipantControllers();
    }
  }

  bool _computeSplitDetails() {
    setState(() => _error = '');
    final name = _splitNameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _nameError = 'Give this split a name';
      });
      _triggerErrorFlash(name: true);
      if (_formScrollController.hasClients) {
        _formScrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ).then((_) {
          _splitNameShakeKey.currentState?.shake();
        });
      } else {
        _splitNameShakeKey.currentState?.shake();
      }
      HapticFeedback.heavyImpact();
      return false;
    }

    if (_useItems) {
      if (_items.isEmpty) {
        setState(() => _error = 'Add at least one item.');
        HapticFeedback.heavyImpact();
        return false;
      }
      for (int i = 0; i < _items.length; i++) {
        final itName = _items[i].name.text.trim();
        final itPrice = double.tryParse(_items[i].price.text.trim()) ?? 0.0;
        if (itName.isEmpty) {
          setState(() {
            _itemErrorIndex = i;
            _itemErrorText = 'Enter a name for item #${i + 1}';
          });
          _triggerErrorFlash(itemIndex: i);
          if (_formScrollController.hasClients) {
            _formScrollController.animateTo(
              (120.0 + (i * 60.0)).clamp(0.0, _formScrollController.position.maxScrollExtent),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
            ).then((_) {
              _items[i].shakeKey.currentState?.shake();
            });
          } else {
            _items[i].shakeKey.currentState?.shake();
          }
          HapticFeedback.heavyImpact();
          return false;
        }
        if (itPrice <= 0) {
          setState(() {
            _itemPriceErrorIndex = i;
            _itemPriceErrorText = 'Enter a valid price for item #${i + 1}';
          });
          _triggerErrorFlash(itemPriceIndex: i);
          if (_formScrollController.hasClients) {
            _formScrollController.animateTo(
              (120.0 + (i * 60.0)).clamp(0.0, _formScrollController.position.maxScrollExtent),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
            ).then((_) {
              _items[i].priceShakeKey.currentState?.shake();
            });
          } else {
            _items[i].priceShakeKey.currentState?.shake();
          }
          HapticFeedback.heavyImpact();
          return false;
        }
      }
    } else {
      if (_total <= 0 || _manualTotalController.text.trim().isEmpty) {
        setState(() {
          _totalError = 'Enter a valid total amount';
        });
        _triggerErrorFlash(total: true);
        if (_formScrollController.hasClients) {
          _formScrollController.animateTo(
            80.0,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          ).then((_) {
            _splitTotalShakeKey.currentState?.shake();
          });
        } else {
          _splitTotalShakeKey.currentState?.shake();
        }
        HapticFeedback.heavyImpact();
        return false;
      }
      if (_total > 999999.0) {
        setState(() {
          _totalError = 'Split amount cannot exceed ₹9,99,999';
        });
        _triggerErrorFlash(total: true);
        if (_formScrollController.hasClients) {
          _formScrollController.animateTo(
            80.0,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          ).then((_) {
            _splitTotalShakeKey.currentState?.shake();
          });
        } else {
          _splitTotalShakeKey.currentState?.shake();
        }
        HapticFeedback.heavyImpact();
        return false;
      }
    }

    if (_selectedFriends.isEmpty) {
      setState(() => _error = 'Select at least one friend.');
      HapticFeedback.heavyImpact();
      return false;
    }

    final int totalParticipants = _selectedFriends.length + 1; // + me
    final Map<String, double> details = {};

    if (_splitType == 'equal') {
      final share = _total / totalParticipants;
      details['me'] = share;
      for (final f in _selectedFriends) {
        details[f.uid] = share;
      }
    } else if (_splitType == 'custom+equal') {
      double totalExtra = 0.0;
      final meExtra = double.tryParse(_extraControllers['me']?.text ?? '') ?? 0.0;
      totalExtra += meExtra;

      for (final f in _selectedFriends) {
        final ext = double.tryParse(_extraControllers[f.uid]?.text ?? '') ?? 0.0;
        totalExtra += ext;
      }

      if (totalExtra > _total) {
        setState(() => _error = 'Extra amounts (₹${totalExtra.toStringAsFixed(2)}) exceed total (₹${_total.toStringAsFixed(2)}).');
        HapticFeedback.vibrate();
        return false;
      }

      final remainder = _total - totalExtra;
      final equalPart = remainder / totalParticipants;

      details['me'] = meExtra + equalPart;
      for (final f in _selectedFriends) {
        final ext = double.tryParse(_extraControllers[f.uid]?.text ?? '') ?? 0.0;
        details[f.uid] = ext + equalPart;
      }
    } else {
      // Custom exact
      double lockedTotal = 0.0;
      int unfilled = 0;

      final meVal = double.tryParse(_customControllers['me']?.text ?? '');
      if (meVal != null) {
        lockedTotal += meVal;
      } else {
        unfilled++;
      }

      for (final f in _selectedFriends) {
        final val = double.tryParse(_customControllers[f.uid]?.text ?? '');
        if (val != null) {
          lockedTotal += val;
        } else {
          unfilled++;
        }
      }

      final autoShare = unfilled > 0 ? ((_total - lockedTotal) / unfilled).clamp(0.0, _total) : 0.0;
      double sum = 0.0;

      final meShare = meVal ?? autoShare;
      details['me'] = meShare;
      sum += meShare;

      for (final f in _selectedFriends) {
        final val = double.tryParse(_customControllers[f.uid]?.text ?? '');
        final share = val ?? autoShare;
        details[f.uid] = share;
        sum += share;
      }

      if ((sum - _total).abs() > 0.01) {
        setState(() => _error = 'Amounts must add up to ₹${_total.toStringAsFixed(2)}. Currently ₹${sum.toStringAsFixed(2)}.');
        HapticFeedback.vibrate();
        return false;
      }
    }

    _splitDetails = details;
    return true;
  }

  void _handlePreview() {
    if (_computeSplitDetails()) {
      setState(() => _step = 'preview');
    }
  }

  Future<void> _handleConfirmSplit() async {
    setState(() => _loading = true);

    try {
      final name = _splitNameController.text.trim();
      final note = _noteController.text.trim();
      final allNames = [widget.user.name, ..._selectedFriends.map((f) => f.name)];

      final parsedItems = _useItems
          ? _items
              .where((i) => i.name.text.trim().isNotEmpty || (double.tryParse(i.price.text.trim()) ?? 0.0) > 0)
              .map((i) => {
                    'name': i.name.text.trim(),
                    'price': double.tryParse(i.price.text.trim()) ?? 0.0,
                  })
              .toList()
          : <Map<String, dynamic>>[];

      final extraMap = <String, double>{
        'me': double.tryParse(_extraControllers['me']?.text.trim() ?? '') ?? 0.0,
      };
      for (final f in _selectedFriends) {
        extraMap[f.uid] = double.tryParse(_extraControllers[f.uid]?.text.trim() ?? '') ?? 0.0;
      }

      if (widget.isEdit && widget.initialSplit != null) {
        // Edit mode: execute updateSplitCascade
        await FirestoreService.instance.updateSplitCascade(
          originalSplit: widget.initialSplit!,
          creatorUid: widget.user.uid,
          splitName: name,
          note: note,
          total: _total,
          splitType: _splitType,
          friends: _selectedFriends,
          splitDetails: _splitDetails,
          items: parsedItems,
          extraAmounts: extraMap,
          identifierColor: _selectedIdentifierColor,
          category: _selectedCategory,
        );
      } else {
        // Create mode:
        // 1. Save split document first to get splitId
        final remappedDetails = <String, double>{
          widget.user.uid: _splitDetails['me'] ?? 0.0,
        };
        for (final f in _selectedFriends) {
          remappedDetails[f.uid] = _splitDetails[f.uid] ?? 0.0;
        }

        final remappedExtra = <String, double>{
          widget.user.uid: extraMap['me'] ?? 0.0,
        };
        for (final f in _selectedFriends) {
          remappedExtra[f.uid] = extraMap[f.uid] ?? 0.0;
        }

        final splitDocData = <String, dynamic>{
          'createdBy': widget.user.uid,
          'createdByName': widget.user.name,
          'splitName': name,
          'note': note,
          'participants': [widget.user.uid, ..._selectedFriends.map((f) => f.uid)],
          'splitDetails': remappedDetails,
          'total': _total,
          'splitType': _splitType,
          'items': parsedItems,
        };
        if (_splitType == 'custom+equal') {
          splitDocData['extraAmounts'] = remappedExtra;
        }
        if (_selectedIdentifierColor.isNotEmpty) {
          splitDocData['identifierColor'] = _selectedIdentifierColor;
        }
        if (_selectedCategory.isNotEmpty) {
          splitDocData['category'] = _selectedCategory;
        }

        final splitId = await FirestoreService.instance.saveSplit(splitDocData);

        // 2. Update ledger & send message to each friend with splitDocId
        for (final f in _selectedFriends) {
          final friendShare = _splitDetails[f.uid] ?? 0.0;
          await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, f.uid, friendShare);

          final cid = getChatId(widget.user.uid, f.uid);
          await FirestoreService.instance.addMessage(cid, {
            'type': 'split',
            'splitDocId': splitId,
            'senderUid': widget.user.uid,
            'senderName': widget.user.name,
            'splitName': name,
            'note': note,
            'total': _total,
            'splitType': _splitType,
            'allParticipants': allNames,
            'myShare': friendShare,
            'creatorShare': _splitDetails['me'] ?? 0.0,
            'friendShare': friendShare,
            'items': parsedItems,
            'createdAt': DateTime.now(),
          });
        }
      }

      widget.onClose();
    } catch (_) {
      setState(() {
        _loading = false;
        _error = 'Failed to save split. Try again.';
        _step = 'form';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF7F8FC),
      body: SafeArea(
        child: Column(
          children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.cardDark : Colors.white,
                  border: Border(
                    bottom: BorderSide(
                      color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      width: 0.5,
                    ),
                  ),
                ),
                child: _buildHeader(isDark),
              ),

              // Step Content
              Expanded(
                child: _step == 'friends'
                    ? _buildStepFriends()
                    : (_step == 'form' ? _buildStepForm() : _buildStepPreview()),
              ),
            ],
          ),
        ),
      );
    }

  Widget _buildHeader(bool isDark) {
    if (_step == 'friends') {
      if (_isSearchOpen) {
        return Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: _friendSearchController,
                  autofocus: true,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search friends…',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white38 : Colors.black38,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: isDark ? Colors.white70 : Colors.black54,
                    ),
                    filled: true,
                    fillColor: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) => setState(() => _friendSearch = val),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54),
              onPressed: () {
                setState(() {
                  _isSearchOpen = false;
                  _friendSearch = '';
                  _friendSearchController.clear();
                });
              },
            ),
          ],
        );
      } else {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Select Friends',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
              ),
            ),
            IconButton(
              icon: Icon(Icons.search_rounded, color: isDark ? Colors.white : const Color(0xFF1A1A2E)),
              onPressed: () => setState(() => _isSearchOpen = true),
            ),
          ],
        );
      }
    } else if (_step == 'form') {
      return Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: isDark ? Colors.white : const Color(0xFF1A1A2E)),
            onPressed: () {
              if (widget.isEdit) {
                widget.onClose();
              } else {
                setState(() => _step = 'friends');
              }
            },
          ),
          const SizedBox(width: 4),
          Text(
            widget.isEdit ? 'Edit Split' : 'Create Split',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF1A1A2E),
            ),
          ),
        ],
      );
    } else {
      // preview
      return Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: isDark ? Colors.white : const Color(0xFF1A1A2E)),
            onPressed: () => setState(() => _step = 'form'),
          ),
          const SizedBox(width: 4),
          Text(
            'Split Preview',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF1A1A2E),
            ),
          ),
        ],
      );
    }
  }

  // ── Step 1: Select Friends ─────────────────────────────────────────────────
  Widget _buildStepFriends() {
    final filtered = _filteredFriends;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // Friends selection area: List underneath with overlay chips tray on top (Plan E)
        Expanded(
          child: Stack(
            children: [
              // 1. Friend List underneath (slides down/up smoothly with native curve)
              AnimatedPadding(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.only(
                  top: _selectedFriends.isNotEmpty ? 92.0 : 0.0,
                ),
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No friends found',
                          style: TextStyle(
                            color: isDark ? Colors.white54 : const Color(0xFF888888),
                            fontSize: 14,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _friendsListScrollController,
                        padding: const EdgeInsets.only(top: 4, bottom: 20),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final friend = filtered[index];
                          final isSel = _selectedFriends.any((f) => f.uid == friend.uid) &&
                              !_removingFriendUids.contains(friend.uid);

                          return InkWell(
                            onTap: () => _toggleFriend(friend),
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? (isDark ? AppColors.cardElevatedDark : AppColors.cardLight)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSel ? AppColors.brandRed : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Stack(
                                    children: [
                                      UserAvatar(
                                        name: friend.name,
                                        photo: friend.photo,
                                        size: 40,
                                        showBorder: false,
                                      ),
                                      Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: AnimatedScale(
                                          scale: isSel ? 1.0 : 0.0,
                                          duration: const Duration(milliseconds: 200),
                                          curve: Curves.easeOutBack,
                                          child: Container(
                                            width: 16,
                                            height: 16,
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: AppColors.brandRed,
                                            ),
                                            alignment: Alignment.center,
                                            child: const Text(
                                              '✓',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      friend.name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                        color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                      ),
                                    ),
                                  ),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOutCubic,
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isSel ? AppColors.brandRed : Colors.transparent,
                                      border: Border.all(
                                        color: isSel ? AppColors.brandRed : const Color(0xFFCCCCCC),
                                        width: 2,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: AnimatedScale(
                                      scale: isSel ? 1.0 : 0.0,
                                      duration: const Duration(milliseconds: 200),
                                      curve: Curves.easeOutBack,
                                      child: const Text(
                                        '✓',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // 2. Horizontal WhatsApp-style Tray Overlay
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ClipRect(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    height: _selectedFriends.any((f) => !_removingFriendUids.contains(f.uid)) ? 92.0 : 0.0,
                    decoration: BoxDecoration(
                      color: (isDark ? AppColors.bgDark : const Color(0xFFF7F8FC)).withValues(alpha: 0.98),
                      border: Border(
                        bottom: BorderSide(
                          color: _selectedFriends.any((f) => !_removingFriendUids.contains(f.uid))
                              ? (isDark ? AppColors.borderDark : AppColors.borderLight)
                              : Colors.transparent,
                          width: 0.5,
                        ),
                      ),
                      boxShadow: _selectedFriends.any((f) => !_removingFriendUids.contains(f.uid))
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: _selectedFriends.isEmpty
                      ? const SizedBox.shrink()
                      : SingleChildScrollView(
                          controller: _trayScrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                          child: Row(
                            children: _selectedFriends
                                .map((f) => _buildWhatsAppFriendChip(f, isDark))
                                .toList(),
                          ),
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Bottom Action (Reduced padding & Pill Buttons)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : Colors.white,
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                width: 0.5,
              ),
            ),
          ),
          child: Row(
            children: [
              // Pill Cancel Button
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: widget.onClose,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.white : Colors.black,
                      side: BorderSide(
                        color: isDark ? Colors.white24 : Colors.black26,
                        width: 1.2,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Pill Next Button (Matches TOTAL button styling)
              Builder(
                builder: (context) {
                  final activeCount = _selectedFriends.where((f) => !_removingFriendUids.contains(f.uid)).length;
                  final hasSelection = activeCount > 0;

                  return Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: !hasSelection
                            ? null
                            : () {
                                _initParticipantControllers();
                                setState(() => _step = 'form');
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark ? Colors.white : Colors.black,
                          foregroundColor: isDark ? Colors.black : Colors.white,
                          disabledBackgroundColor: isDark ? Colors.white12 : Colors.black12,
                          disabledForegroundColor: isDark ? Colors.white38 : Colors.black38,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(width: 24), // Center balance spacer
                            Text(
                              'NEXT',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                                letterSpacing: 0.8,
                                color: !hasSelection
                                    ? (isDark ? Colors.white38 : Colors.black38)
                                    : (isDark ? Colors.black : Colors.white),
                              ),
                            ),
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: !hasSelection
                                    ? Colors.transparent
                                    : (isDark ? const Color(0xFF18181B) : Colors.white),
                                boxShadow: !hasSelection
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.15),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '$activeCount',
                                style: TextStyle(
                                  color: !hasSelection
                                      ? (isDark ? Colors.white38 : Colors.black38)
                                      : (isDark ? Colors.white : Colors.black),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _removeFriendWithAnimation(FriendModel friend) {
    if (_removingFriendUids.contains(friend.uid)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _removingFriendUids.add(friend.uid);
    });
    Future.delayed(const Duration(milliseconds: 240), () {
      if (!mounted) return;
      setState(() {
        _removingFriendUids.remove(friend.uid);
        _selectedFriends.removeWhere((f) => f.uid == friend.uid);
      });
      _initParticipantControllers();
    });
  }

  Widget _buildWhatsAppFriendChip(FriendModel friend, bool isDark) {
    final trimmed = friend.name.trim();
    final parts = trimmed.split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : trimmed;
    final secondName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    final isRemoving = _removingFriendUids.contains(friend.uid);

    return ClipRect(
      key: ValueKey('chip_clip_${friend.uid}'),
      child: AnimatedContainer(
        key: ValueKey('chip_anim_${friend.uid}'),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInOutCubic,
        width: isRemoving ? 0.0 : 58.0,
        margin: EdgeInsets.only(right: isRemoving ? 0.0 : 12.0),
        child: AnimatedOpacity(
          key: ValueKey('chip_op_${friend.uid}'),
          duration: const Duration(milliseconds: 180),
          opacity: isRemoving ? 0.0 : 1.0,
        child: SizedBox(
          width: 58,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Center(
                      child: UserAvatar(
                        name: friend.name,
                        photo: friend.photo,
                        size: 42,
                        showBorder: false,
                      ),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF2C2C2E) : Colors.black87,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark ? AppColors.bgDark : Colors.white,
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.close_rounded,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    // Click target: upper half & around cross button only
                    Positioned(
                      top: -4,
                      right: -4,
                      width: 38,
                      height: 32,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _removeFriendWithAnimation(friend),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                firstName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                  height: 1.15,
                ),
              ),
              if (secondName.isNotEmpty)
                Text(
                  secondName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w400,
                    color: isDark ? Colors.white70 : const Color(0xFF666666),
                    height: 1.15,
                  ),
                )
              else
                const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    ),
  );
}

  double _measureTextWidth(String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return painter.width;
  }

  Widget _buildOptimizedParticipantChips(bool isDark, double availableWidth) {
    final List<_ChipData> items = [
      _ChipData(
        name: 'You',
        photo: widget.user.photo,
        isMe: true,
        estimatedWidth: 42.0 + _measureTextWidth('You'),
      ),
      ..._selectedFriends.map((f) => _ChipData(
        name: f.name,
        photo: f.photo,
        isMe: false,
        estimatedWidth: 42.0 + _measureTextWidth(f.name),
      )),
    ];

    final rows = _packChipsIntoRows(items, availableWidth);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int c = 0; c < rows[r].length; c++) ...[
                if (c > 0) const SizedBox(width: 8),
                _buildSingleParticipantChip(rows[r][c], isDark),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSingleParticipantChip(_ChipData chip, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 9, 3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardElevatedDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: chip.isMe ? AppColors.brandRed : (isDark ? AppColors.borderDark : AppColors.borderLight),
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          UserAvatar(name: chip.name, photo: chip.photo, size: 20, showBorder: false),
          const SizedBox(width: 5),
          Text(
            chip.name,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: chip.isMe
                  ? (isDark ? Colors.white : AppColors.brandRed)
                  : (isDark ? Colors.white : AppColors.textLight),
            ),
          ),
        ],
      ),
    );
  }

  List<List<_ChipData>> _packChipsIntoRows(List<_ChipData> items, double availableWidth) {
    if (items.isEmpty) return [];
    const double gap = 8.0;

    // Sort items descending by estimatedWidth for optimal bin-packing
    final sorted = List<_ChipData>.from(items)
      ..sort((a, b) => b.estimatedWidth.compareTo(a.estimatedWidth));

    double totalWidth = 0;
    for (final it in sorted) {
      totalWidth += it.estimatedWidth + gap;
    }
    // Theoretical lower bound on number of rows
    final minRows = ((totalWidth - gap) / availableWidth).ceil().clamp(1, sorted.length);

    // Try packing into k rows starting from minRows
    for (int k = minRows; k <= sorted.length; k++) {
      final List<List<_ChipData>> bins = List.generate(k, (_) => []);
      final List<double> binWidths = List.filled(k, 0.0);

      bool backtrack(int itemIdx) {
        if (itemIdx == sorted.length) return true;
        final item = sorted[itemIdx];

        for (int b = 0; b < k; b++) {
          final added = binWidths[b] == 0 ? item.estimatedWidth : (gap + item.estimatedWidth);
          if (binWidths[b] + added <= availableWidth) {
            bins[b].add(item);
            binWidths[b] += added;

            if (backtrack(itemIdx + 1)) return true;

            bins[b].removeLast();
            binWidths[b] -= added;
          }
          if (bins[b].isEmpty) break; // Symmetry breaking
        }
        return false;
      }

      if (backtrack(0)) {
        return bins.where((b) => b.isNotEmpty).toList();
      }
    }

    // Fallback: simple first-fit
    final List<List<_ChipData>> fallback = [];
    final List<double> fallbackWidths = [];
    for (final item in sorted) {
      bool placed = false;
      for (int i = 0; i < fallback.length; i++) {
        final added = fallbackWidths[i] == 0 ? item.estimatedWidth : (gap + item.estimatedWidth);
        if (fallbackWidths[i] + added <= availableWidth) {
          fallback[i].add(item);
          fallbackWidths[i] += added;
          placed = true;
          break;
        }
      }
      if (!placed) {
        fallback.add([item]);
        fallbackWidths.add(item.estimatedWidth);
      }
    }
    return fallback;
  }

  // ── Step 2: Form & Calculator ──────────────────────────────────────────────
  Widget _buildStepForm() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      controller: _formScrollController,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Selected participants summary chips (Optimal Bin Packing)
          LayoutBuilder(
            builder: (context, constraints) {
              return Container(
                padding: const EdgeInsets.only(bottom: 12),
                width: double.infinity,
                child: _buildOptimizedParticipantChips(isDark, constraints.maxWidth),
              );
            },
          ),

          // Split Name
          const Text('Split Name', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          ShakeWidget(
            key: _splitNameShakeKey,
            child: TextField(
              controller: _splitNameController,
              textCapitalization: TextCapitalization.words,
              onChanged: (val) {
                if (_nameError.isNotEmpty && val.trim().isNotEmpty) {
                  setState(() => _nameError = '');
                }
              },
              decoration: InputDecoration(
                hintText: 'e.g. Dinner, Groceries, Petrol',
                hintStyle: TextStyle(
                  color: isDark ? Colors.white30 : Colors.black26,
                  fontSize: 14,
                ),
                filled: true,
                fillColor: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: _nameHasError
                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                      : BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: _nameHasError
                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                      : BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: _nameHasError
                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                      : BorderSide(color: isDark ? Colors.white54 : Colors.black54, width: 1.5),
                ),
              ),
            ),
          ),
          if (_nameError.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              _nameError,
              style: const TextStyle(
                color: AppColors.brandRed,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Note
          const Text('Note (optional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          TextField(
            controller: _noteController,
            decoration: InputDecoration(
              hintText: 'Add an optional note…',
              filled: true,
              fillColor: isDark ? AppColors.mutedDark : AppColors.mutedLight,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 14),

          // Category (Optional) Selector
          _buildCategorySelector(isDark),
          const SizedBox(height: 14),

          // By Items vs Total Only Segmented Control
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.mutedDark : AppColors.mutedLight,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _useItems = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: !_useItems
                            ? (isDark ? Colors.white : AppColors.textLight)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: !_useItems
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Total Only',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: !_useItems
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white70 : AppColors.textSubLight),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _useItems = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _useItems
                            ? (isDark ? Colors.white : AppColors.textLight)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: _useItems
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'By Items',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _useItems
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white70 : AppColors.textSubLight),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Total amount or Items list
          if (_useItems) ...[
            const Text('Items', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            for (int i = 0; i < _items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: ShakeWidget(
                            key: _items[i].shakeKey,
                            child: TextField(
                              controller: _items[i].name,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (val) {
                                if (_itemErrorIndex == i && val.trim().isNotEmpty) {
                                  setState(() {
                                    _itemErrorIndex = null;
                                    _itemErrorText = '';
                                  });
                                }
                              },
                              decoration: InputDecoration(
                                hintText: 'Item ${i + 1}',
                                hintStyle: TextStyle(
                                  color: isDark ? Colors.white30 : Colors.black26,
                                  fontSize: 14,
                                ),
                                filled: true,
                                fillColor: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: _errorItemIndex == i
                                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                                      : BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: _errorItemIndex == i
                                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                                      : BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: _errorItemIndex == i
                                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                                      : BorderSide(color: isDark ? Colors.white54 : Colors.black54, width: 1.5),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 4,
                          child: ShakeWidget(
                            key: _items[i].priceShakeKey,
                            child: TextField(
                              controller: _items[i].price,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                prefixText: '₹ ',
                                hintText: '0.00',
                                hintStyle: TextStyle(
                                  color: isDark ? Colors.white30 : Colors.black26,
                                  fontSize: 14,
                                ),
                                filled: true,
                                fillColor: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: _errorItemPriceIndex == i
                                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                                      : BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: _errorItemPriceIndex == i
                                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                                      : BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: _errorItemPriceIndex == i
                                      ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                                      : BorderSide(color: isDark ? Colors.white54 : Colors.black54, width: 1.5),
                                ),
                              ),
                              onChanged: (val) {
                                if (_itemPriceErrorIndex == i && (double.tryParse(val.trim()) ?? 0) > 0) {
                                  setState(() {
                                    _itemPriceErrorIndex = null;
                                    _itemPriceErrorText = '';
                                  });
                                }
                                setState(() {});
                              },
                            ),
                          ),
                        ),
                        if (_items.length > 1) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              setState(() {
                                final removed = _items.removeAt(i);
                                removed.dispose();
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                    if (_itemErrorIndex == i && _itemErrorText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        _itemErrorText,
                        style: const TextStyle(
                          color: AppColors.brandRed,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (_itemPriceErrorIndex == i && _itemPriceErrorText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        _itemPriceErrorText,
                        style: const TextStyle(
                          color: AppColors.brandRed,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            InkWell(
              onTap: () => setState(() => _items.add(_ItemEntry())),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+ Add Item',
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.textLight,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ] else ...[
            const Text('Total Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            ShakeWidget(
              key: _splitTotalShakeKey,
              child: TextField(
                controller: _manualTotalController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (val) {
                  if (_totalError.isNotEmpty && (double.tryParse(val.trim()) ?? 0) > 0) {
                    setState(() => _totalError = '');
                  }
                  setState(() {});
                },
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: 'Enter total',
                  hintStyle: TextStyle(
                    color: isDark ? Colors.white30 : Colors.black26,
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: _totalHasError
                        ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                        : BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: _totalHasError
                        ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                        : BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: _totalHasError
                        ? const BorderSide(color: AppColors.brandRed, width: 1.5)
                        : BorderSide(color: isDark ? Colors.white54 : Colors.black54, width: 1.5),
                  ),
                ),
              ),
            ),
            if (_totalError.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                _totalError,
                style: const TextStyle(
                  color: AppColors.brandRed,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],

          if (_total > 0)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? AppColors.cardElevatedDark : AppColors.cardLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? AppColors.borderDark : AppColors.borderLight,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                'Total: ₹${_total.toStringAsFixed(2)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                  fontSize: 14,
                ),
              ),
            ),

          const SizedBox(height: 10),

          // Split Mode Selector: Equal, Custom, Extra+Equal
          const Text('Split Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.mutedDark : AppColors.mutedLight,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                _buildModeChip('Equal', 'equal'),
                const SizedBox(width: 4),
                _buildModeChip('Custom', 'custom'),
                const SizedBox(width: 4),
                _buildModeChip('Extra+Equal', 'custom+equal'),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Equal split summary note
          if (_splitType == 'equal' && _total > 0 && _selectedFriends.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF142E1F) : const Color(0xFFF0FAF4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${_selectedFriends.length + 1} people · Each pays ${Formatters.currency(_total / (_selectedFriends.length + 1))}',
                style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF27AE60), fontSize: 13),
              ),
            ),

          // Custom / Extra+Equal breakdown
          if (_splitType != 'equal') ...[
            Text(
              _splitType == 'custom+equal'
                  ? 'Enter extra personal charges (remainder split equally):'
                  : 'Specify exact amount per person:',
              style: const TextStyle(fontSize: 12, color: Color(0xFF888888)),
            ),
            const SizedBox(height: 8),
            _buildParticipantInputs(),
            const SizedBox(height: 14),
          ],

          if (_error.isNotEmpty && _nameError.isEmpty && _totalError.isEmpty && _itemErrorIndex == null) ...[
            Text(_error, style: const TextStyle(color: AppColors.negativeRed, fontSize: 13)),
            const SizedBox(height: 12),
          ],

          // Calculator placed cleanly above preview button
          const SizedBox(height: 6),
          GeneralCalculator(
            onToggle: (isOpen) {
              if (isOpen) {
                Future.delayed(const Duration(milliseconds: 150), () {
                  if (_formScrollController.hasClients) {
                    _formScrollController.animateTo(
                      _formScrollController.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                    );
                  }
                });
              }
            },
          ),
          const SizedBox(height: 14),

          // Action Buttons: Cancel & Preview (User previews first, then confirms/saves on Preview step)
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: _loading ? null : widget.onClose,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.white : Colors.black,
                      side: BorderSide(
                        color: isDark ? Colors.white24 : Colors.black26,
                        width: 1.2,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _handlePreview,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white : Colors.black,
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    ),
                    child: Text(
                      'Preview →',
                      style: TextStyle(
                        color: isDark ? Colors.black : Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openCategoryPicker(bool isDark) {
    HapticFeedback.selectionClick();
    final categories = ExpenseCategory.predefined;

    showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'CategoryPicker',
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.6 : 0.4),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 285,
              decoration: BoxDecoration(
                color: isDark ? Colors.black : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white38 : AppColors.borderLight,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.7 : 0.15),
                    blurRadius: 20,
                    spreadRadius: 2,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: categories.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final cat = entry.value;
                    final isLast = idx == categories.length - 1;

                    return InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(dialogCtx).pop(cat.id);
                      },
                      child: Container(
                        height: 44, // Generous, relaxed vertical space
                        width: double.infinity,
                        decoration: BoxDecoration(
                          border: isLast
                              ? null
                              : Border(
                                  bottom: BorderSide(
                                    color: isDark ? Colors.white24 : const Color(0xFFE2E8F0),
                                    width: 1.0,
                                  ),
                                ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              cat.getAsset(isDark),
                              width: 22,
                              height: 22,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              cat.name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        return ScaleTransition(
          scale: CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutBack,
          ),
          child: FadeTransition(
            opacity: anim,
            child: child,
          ),
        );
      },
    ).then((selected) {
      if (selected != null && mounted) {
        setState(() {
          _selectedCategory = selected;
        });
      }
    });
  }

  Widget _buildCategorySelector(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Category',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
              ),
            ),
            Text(
              'Optional',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white38 : Colors.black38,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Main Category Selector Bar
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openCategoryPicker(isDark),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: isDark ? Colors.black : AppColors.mutedLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? Colors.white38 : AppColors.borderLight,
                width: 1.0,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 1. DEAD-CENTER Category Content
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_selectedCategory.isEmpty) ...[
                        Icon(
                          Icons.label_outline_rounded,
                          size: 18,
                          color: isDark ? Colors.white38 : Colors.black38,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Select category',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.white38 : Colors.black38,
                          ),
                        ),
                      ] else ...[
                        Builder(
                          builder: (context) {
                            final cat = ExpenseCategory.find(_selectedCategory);
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  cat.getAsset(isDark),
                                  width: 22,
                                  height: 22,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  cat.name,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                // 2. Right Arrow (IgnorePointer so whole bar handles tap)
                if (_selectedCategory.isEmpty)
                  Positioned(
                    right: 14,
                    child: IgnorePointer(
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                    ),
                  ),

                // 3. Clear button (far right, when selected)
                if (_selectedCategory.isNotEmpty)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedCategory = '';
                        });
                      },
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModeChip(String label, String mode) {
    final isSel = _splitType == mode;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _splitType = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSel
                ? (isDark ? Colors.white : AppColors.textLight)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: isSel
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isSel
                  ? (isDark ? Colors.black : Colors.white)
                  : (isDark ? Colors.white70 : AppColors.textSubLight),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildParticipantInputs() {
    final isCustomEqual = _splitType == 'custom+equal';
    final controllers = isCustomEqual ? _extraControllers : _customControllers;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final participants = [
      {'uid': 'me', 'name': 'You', 'photo': widget.user.photo},
      ..._selectedFriends.map((f) => {'uid': f.uid, 'name': f.name, 'photo': f.photo}),
    ];

    double totalExtra = 0.0;
    double lockedTotal = 0.0;
    int unfilledCount = 0;

    for (final p in participants) {
      final v = double.tryParse(controllers[p['uid']]?.text.trim() ?? '');
      if (v != null) {
        totalExtra += v;
        lockedTotal += v;
      } else {
        unfilledCount++;
      }
    }

    final double remainder = (_total - totalExtra).clamp(0.0, double.infinity);
    final double equalPart = participants.isNotEmpty ? remainder / participants.length : 0.0;
    final double autoShare = unfilledCount > 0 ? ((_total - lockedTotal) / unfilledCount).clamp(0.0, _total) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in participants) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                UserAvatar(name: p['name']?.toString() ?? '', photo: p['photo'], size: 28, showBorder: false),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${p['name']}:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: isCustomEqual ? 80 : 120,
                  child: TextField(
                    controller: controllers[p['uid']],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      prefixText: isCustomEqual ? null : '₹ ',
                      hintText: isCustomEqual
                          ? 'Extra ₹'
                          : (controllers[p['uid']]?.text.isEmpty == true && _total > 0
                              ? '${autoShare.toStringAsFixed(1)} (auto)'
                              : '0.00'),
                      hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF888888)),
                      filled: true,
                      fillColor: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (isCustomEqual) ...[
                  const SizedBox(width: 8),
                  Text(
                    '= ₹${((double.tryParse(controllers[p['uid']]?.text.trim() ?? '') ?? 0.0) + equalPart).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white70 : AppColors.textLight,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        // Dynamic Remaining Indicator
        if (_total > 0) ...[
          const SizedBox(height: 6),
          if (isCustomEqual) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: totalExtra > _total
                    ? (isDark ? const Color(0xFF3B1518) : const Color(0xFFFEE2E2))
                    : (isDark ? const Color(0xFF142E1F) : const Color(0xFFD4F7E7)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                totalExtra > _total
                    ? '⚠ Extra (${Formatters.currency(totalExtra)}) exceeds total'
                    : '${Formatters.currency(remainder)} splits equally · ${Formatters.currency(equalPart)} each',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: totalExtra > _total ? AppColors.negativeRed : AppColors.positiveGreen,
                ),
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: (_total - lockedTotal).abs() < 0.01
                    ? (isDark ? const Color(0xFF142E1F) : const Color(0xFFD4F7E7))
                    : (isDark ? AppColors.mutedDark : AppColors.mutedLight),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                (_total - lockedTotal).abs() < 0.01
                    ? '✓ Amounts balanced'
                    : '${Formatters.currency(_total - lockedTotal)} left to assign',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: (_total - lockedTotal).abs() < 0.01
                      ? AppColors.positiveGreen
                      : (isDark ? Colors.white : AppColors.textLight),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  // ── Step 3: Preview ────────────────────────────────────────────────────────
  Widget _buildStepPreview() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? AppColors.cardElevatedDark : AppColors.cardLight,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? AppColors.borderDark : AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _splitNameController.text.trim(),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Total: ${Formatters.currency(_total)} · ${_splitType.toUpperCase()}',
                  style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : const Color(0xFF888888)),
                ),
                if (_noteController.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('📌 ${_noteController.text.trim()}', style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : const Color(0xFF666666))),
                ],
                Divider(height: 24, color: isDark ? AppColors.borderDark : AppColors.borderLight),

                // Per-person shares with avatars
                for (final f in _selectedFriends)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            UserAvatar(name: f.name, photo: f.photo, size: 24, showBorder: false),
                            const SizedBox(width: 8),
                            Text(
                              f.name,
                              style: TextStyle(
                                fontSize: 14,
                                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          Formatters.currency(_splitDetails[f.uid] ?? 0.0),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                          ),
                        ),
                      ],
                    ),
                  ),

                // You
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          UserAvatar(name: widget.user.name, photo: widget.user.photo, size: 24, showBorder: false),
                          const SizedBox(width: 8),
                          Text(
                            'You',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        Formatters.currency(_splitDetails['me'] ?? 0.0),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : AppColors.textLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Identifier Selector
          _buildIdentifierSection(isDark),

          const SizedBox(height: 24),

          // Confirm Split Button
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _loading ? null : _handleConfirmSplit,
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? Colors.white : Colors.black,
                foregroundColor: isDark ? Colors.black : Colors.white,
                disabledBackgroundColor: isDark ? Colors.white24 : Colors.black26,
                elevation: 0,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
              child: _loading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: isDark ? Colors.black : Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      widget.isEdit ? 'Save Changes' : 'Confirm Split ✓',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentifierSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardElevatedDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? AppColors.borderDark : AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row: Identifier (Optional) on Left, (i) info symbol on Right
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'Identifier',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '(Optional)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white54 : const Color(0xFF888888),
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  _showIdentifierGuide(context);
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: isDark ? Colors.white70 : const Color(0xFF555555),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Bottom line: 6 colors in round circles to select (no text around)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _identifierColors.map((hex) {
              final isSelected = _selectedIdentifierColor == hex;
              final color = Color(int.parse(hex.replaceFirst('#', '0xFF')));

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedIdentifierColor = isSelected ? '' : hex;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? (isDark ? Colors.white : Colors.black87)
                          : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06)),
                      width: isSelected ? 2.5 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: isSelected ? 0.55 : 0.2),
                        blurRadius: isSelected ? 8 : 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: (hex == '#FFB800') ? Colors.black87 : Colors.white,
                        )
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _showIdentifierGuide(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _IdentifierGuideSheet(),
    );
  }
}

// ── Identifier Guide Sheet with Live Animation ──────────────────────────────
class _IdentifierGuideSheet extends StatefulWidget {
  const _IdentifierGuideSheet();

  @override
  State<_IdentifierGuideSheet> createState() => _IdentifierGuideSheetState();
}

class _IdentifierGuideSheetState extends State<_IdentifierGuideSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    )..repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenHeight = MediaQuery.of(context).size.height;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: screenHeight * 0.86,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141416) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 36,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          bottom: true,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Drag Handle
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

              // Title Header
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.brandRed.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.palette_outlined,
                      size: 20,
                      color: AppColors.brandRed,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Split Identifier',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Color-code splits to calculate totals in 1 tap',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : const Color(0xFF666666),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: isDark ? Colors.white70 : Colors.black54),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Animated Demo Preview Card
              _buildAnimatedDemo(isDark),
              const SizedBox(height: 20),

              // 3 Easy Steps
              _buildGuideStep(
                icon: Icons.palette_outlined,
                iconColor: const Color(0xFFFFB800),
                title: '1. Pick one color for an event',
                desc: 'For example, pick Yellow for every split during your Goa trip.',
                isDark: isDark,
              ),
              const SizedBox(height: 14),
              _buildGuideStep(
                icon: Icons.lens_rounded,
                iconColor: const Color(0xFFFFB800),
                title: '2. Spot matching splits easily',
                desc: 'All your Goa splits will display a small yellow dot at the bottom right in My Splits.',
                isDark: isDark,
              ),
              const SizedBox(height: 14),
              _buildGuideStep(
                icon: Icons.functions_rounded,
                iconColor: AppColors.brandRed,
                title: '3. Select them & tap TOTAL',
                desc: 'Select only the yellow-dot splits (skipping other expenses) and tap TOTAL to get the grand total together.',
                isDark: isDark,
              ),
              const SizedBox(height: 24),

              // Got it Button
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    'Got It',
                    style: TextStyle(
                      color: isDark ? Colors.black : Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildAnimatedDemo(bool isDark) {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        final val = _animController.value;
        // Animation timeline (5000ms loop):
        // 0.00 - 0.20: Idle (no cards selected, no TOTAL button)
        // 0.20 - 0.42: Card 1 (Beach Resort - Yellow) selects
        // 0.42 - 0.58: Card 3 (Scooter Rental - Yellow) selects
        // 0.58 - 0.92: After selection is done, the TOTAL (2) button pops in!
        // 0.92 - 1.00: Fade out / reset
        final sel1 = val >= 0.20 && val < 0.94;
        final sel2 = val >= 0.42 && val < 0.94;
        final showTotal = val >= 0.58 && val < 0.94;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1B1B26) : const Color(0xFFF6F7FB),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? const Color(0xFF2E2E3E) : const Color(0xFFE5E7EB),
            ),
          ),
          child: Column(
            children: [
              // Top Title: My Splits Header
              Row(
                children: [
                  const Icon(Icons.receipt_long_rounded, size: 16, color: AppColors.brandRed),
                  const SizedBox(width: 6),
                  Text(
                    'My Splits',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                      letterSpacing: 0.2,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Select yellow splits only',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFB800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 1. Goa Trip Split (Yellow) -> Selected
              _buildDemoMiniCard(
                title: 'Beach Resort',
                amount: '₹6,000.00',
                myShare: '₹2,000.00',
                dotColor: const Color(0xFFFFB800),
                isSelected: sel1,
                isDark: isDark,
              ),
              const SizedBox(height: 6),

              // 2. Regular Split (No dot / None) -> Not selected
              _buildDemoMiniCard(
                title: 'City Groceries',
                amount: '₹450.00',
                myShare: '₹225.00',
                dotColor: null,
                isSelected: false,
                isDark: isDark,
              ),
              const SizedBox(height: 6),

              // 3. Goa Trip Split (Yellow) -> Selected
              _buildDemoMiniCard(
                title: 'Scooter Rental',
                amount: '₹1,200.00',
                myShare: '₹400.00',
                dotColor: const Color(0xFFFFB800),
                isSelected: sel2,
                isDark: isDark,
              ),
              const SizedBox(height: 6),

              // 4. Other Split (Cyan dot) -> Not selected
              _buildDemoMiniCard(
                title: 'Movie Tickets',
                amount: '₹800.00',
                myShare: '₹400.00',
                dotColor: const Color(0xFF06B6D4),
                isSelected: false,
                isDark: isDark,
              ),
              const SizedBox(height: 10),

              // Animated TOTAL Pill (Matches exact My Splits tab floating button: Black in light, White in dark)
              // Appears AFTER yellow splits are selected!
              SizedBox(
                height: 44,
                child: Center(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 250),
                    opacity: showTotal ? 1.0 : 0.0,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutBack,
                      scale: showTotal ? 1.0 : 0.6,
                      child: Container(
                        width: 136,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white : Colors.black,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.15),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: const Alignment(0.18, 0.0),
                                child: Text(
                                  'TOTAL',
                                  style: TextStyle(
                                    color: isDark ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12.5,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              margin: const EdgeInsets.only(right: 5),
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark ? const Color(0xFF18181B) : Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.15),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '2',
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDemoMiniCard({
    required String title,
    required String amount,
    required String myShare,
    required Color? dotColor,
    required bool isSelected,
    required bool isDark,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isSelected
            ? (isDark ? const Color(0xFF261517) : const Color(0xFFFFF1F1))
            : (isDark ? AppColors.cardDark : AppColors.cardLight),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? AppColors.brandRed
              : (isDark ? AppColors.borderDark : AppColors.borderLight),
          width: isSelected ? 1.5 : 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left red accent strip (exact My Splits card indicator)
            Container(
              width: 3.5,
              color: AppColors.brandRed,
            ),
            // Card Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header: Split Name + Amount
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                          ),
                        ),
                        Text(
                          amount,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : AppColors.textLight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'by You',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white60 : AppColors.textSubLight,
                      ),
                    ),
                    const SizedBox(height: 3),
                    // Bottom Row: My share + Identifier Dot (if any)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'My share: $myShare',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: isDark ? const Color(0xFFCCCCCC) : const Color(0xFF555555),
                          ),
                        ),
                        if (dotColor != null)
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark ? Colors.white24 : Colors.black12,
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: dotColor.withValues(alpha: 0.6),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          )
                        else
                          const SizedBox(width: 10, height: 10),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideStep({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String desc,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: isDark ? Colors.white60 : const Color(0xFF666666),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
