import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/friends_icon.dart';
import '../../../core/widgets/logout_icon.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/friend_request_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/contacts_service.dart';
import '../../../data/services/firestore_service.dart';
import '../../../data/services/unread_service.dart';
import '../../../core/widgets/app_svg_icon.dart';
import 'widgets/summary_bar.dart';
import 'widgets/friend_card.dart';
import 'widgets/friend_requests_section.dart';
import 'widgets/selection_bottom_bar.dart';

class HomeScreen extends StatefulWidget {
  final UserModel user;
  final bool isActive;
  final Function(FriendModel friend, [double? balance]) onFriendClick;
  final VoidCallback onAddFriendClick;
  final Function(List<FriendModel> preSelected) onSplitClick;
  final VoidCallback onEditProfileClick;
  final Future<void> Function() onLogout;

  const HomeScreen({
    super.key,
    required this.user,
    this.isActive = true,
    required this.onFriendClick,
    required this.onAddFriendClick,
    required this.onSplitClick,
    required this.onEditProfileClick,
    required this.onLogout,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<FriendModel> _selectedFriends = [];
  final ScrollController _scrollController = ScrollController();
  String _searchQuery = '';
  bool _showSearch = false;
  bool _isActionProcessing = false;

  // Stream memoization to prevent recreation on selection
  String _cachedFriendUidKey = '';
  Stream<UnreadState>? _unreadStream;
  Stream<Map<String, double>>? _ledgerStream;

  // Modals / Dialogs state
  List<FriendModel>? _deleteConfirmFriends;
  bool _showLogoutConfirm = false;
  bool _loggingOut = false;

  late Stream<List<FriendModel>> _friendsStream;
  late Stream<List<FriendRequestModel>> _friendRequestsStream;

  @override
  void initState() {
    super.initState();
    _friendsStream = FirestoreService.instance.friendsStream(widget.user.uid);
    _friendRequestsStream = FirestoreService.instance.friendRequestsStream(widget.user.uid);
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      _showSearch = false;
      _searchQuery = '';
      _selectedFriends.clear();
    }
    if (oldWidget.user.uid != widget.user.uid) {
      _friendsStream = FirestoreService.instance.friendsStream(widget.user.uid);
      _friendRequestsStream = FirestoreService.instance.friendRequestsStream(widget.user.uid);
      _cachedFriendUidKey = '';
      _ledgerStream = null;
      _unreadStream = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleSelect(FriendModel friend) {
    setState(() {
      final exists = _selectedFriends.any((f) => f.uid == friend.uid);
      if (exists) {
        _selectedFriends.removeWhere((f) => f.uid == friend.uid);
      } else {
        _selectedFriends.add(friend);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedFriends.clear();
    });
  }

  Future<void> _handleRefresh() async {
    final friends = FirestoreService.instance.cachedHomeFriends ?? FirestoreService.instance.cachedFriends ?? [];
    final friendUids = friends.map((f) => f.uid).toList();
    await Future.wait([
      FirestoreService.instance.refreshLedger(widget.user.uid, friendUids),
      Future.delayed(const Duration(milliseconds: 300)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectionMode = _selectedFriends.isNotEmpty;

    return StreamBuilder<List<FriendModel>>(
      initialData: FirestoreService.instance.cachedHomeFriends ?? FirestoreService.instance.cachedFriends,
      stream: _friendsStream,
      builder: (context, friendsSnap) {
        final friends = friendsSnap.data ?? FirestoreService.instance.cachedHomeFriends ?? [];
        final friendUids = friends.map((f) => f.uid).toList()..sort();
        final currentKey = friendUids.join(',');

        if (_cachedFriendUidKey != currentKey || _ledgerStream == null || _unreadStream == null) {
          _cachedFriendUidKey = currentKey;
          _ledgerStream = FirestoreService.instance.ledgerStream(widget.user.uid, friendUids);
          _unreadStream = UnreadService.instance.watchUnread(widget.user.uid, friends);
        }

        return StreamBuilder<Map<String, double>>(
          initialData: FirestoreService.instance.cachedLedger,
          stream: _ledgerStream,
          builder: (context, ledgerSnap) {
            final ledger = ledgerSnap.data ?? {};

            // Calculate totals
            double totalToReceive = 0.0;
            double totalToPay = 0.0;
            for (final val in ledger.values) {
              if (val > 0.009) totalToReceive += val;
              if (val < -0.009) totalToPay += val;
            }

            return StreamBuilder<UnreadState>(
              initialData: UnreadService.instance.cachedState,
              stream: _unreadStream,
              builder: (context, unreadSnap) {
                final unreadState = unreadSnap.data ?? UnreadService.instance.cachedState;

                // Pre-sorted in memory: unread first -> pending balances / active within 2h -> settled inactive -> alphabetical
                final sortedFriends = FirestoreService.instance.sortHomeFriends(friends, unreadState, ledger);

                // Filter friends by search
                final filteredFriends = sortedFriends.where((f) {
                  if (_searchQuery.isEmpty) return true;
                  return f.name.toLowerCase().contains(_searchQuery.toLowerCase());
                }).toList();

                return StreamBuilder<List<FriendRequestModel>>(
                  stream: _friendRequestsStream,
                  builder: (context, requestsSnap) {
                    final friendRequests = requestsSnap.data ?? [];

                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
                    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
                  ),
                  child: Scaffold(
                    backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF7F7F8),
                    body: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        if (_showSearch && _searchQuery.isEmpty) {
                          setState(() => _showSearch = false);
                        }
                      },
                      child: Stack(
                        children: [
                      Column(
                        children: [
                          if (!_showSearch) ...[
                            // 1. Safe-area top spacing (UPI header removed per user preference)
                            SizedBox(height: MediaQuery.of(context).padding.top + 10),

                            // 2. Summary Bar
                            SummaryBar(
                              totalToReceive: totalToReceive,
                              totalToPay: totalToPay,
                            ),

                            // 3. Friends Section Header
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Friends',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? AppColors.textDark : AppColors.textLight,
                                        ),
                                      ),
                                      if (selectionMode) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '· ${_selectedFriends.length} selected',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.brandRed,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),

                                  if (selectionMode)
                                    Row(
                                      children: [
                                        ElevatedButton.icon(
                                          onPressed: () {
                                            setState(() {
                                              _deleteConfirmFriends = List.from(_selectedFriends);
                                            });
                                          },
                                          icon: const Text('🗑️', style: TextStyle(fontSize: 13)),
                                          label: const Text('Delete', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.negativeRed,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                            minimumSize: Size.zero,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: _clearSelection,
                                          borderRadius: BorderRadius.circular(20),
                                          child: Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isDark ? AppColors.mutedDark : const Color(0xFFF0F0F0),
                                            ),
                                            alignment: Alignment.center,
                                            child: const Text('✕', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF555555))),
                                          ),
                                        ),
                                      ],
                                    )
                                  else
                                    Row(
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            setState(() {
                                              _showSearch = true;
                                            });
                                          },
                                          borderRadius: BorderRadius.circular(22),
                                          child: Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isDark ? AppColors.cardDark : AppColors.mutedLight,
                                              border: Border.all(
                                                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: const AppSvgIcon('search', size: 22),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        InkWell(
                                          onTap: widget.onAddFriendClick,
                                          borderRadius: BorderRadius.circular(22),
                                          child: Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isDark ? AppColors.cardDark : AppColors.mutedLight,
                                              border: Border.all(
                                                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: const AppSvgIcon('add', size: 22),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ] else ...[
                            // Dedicated Top Search Bar (replaces UPI & Summary to maximize friend result space)
                            SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        autofocus: true,
                                        style: TextStyle(
                                          color: isDark ? Colors.white : Colors.black,
                                          fontSize: 15,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'Search friends…',
                                          hintStyle: TextStyle(
                                            color: isDark ? AppColors.textSubDark : const Color(0xFF999999),
                                            fontSize: 14,
                                          ),
                                          prefixIcon: const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: AppSvgIcon('search', size: 18),
                                          ),
                                          suffixIcon: _searchQuery.isNotEmpty
                                              ? IconButton(
                                                  icon: const Icon(Icons.clear, size: 18),
                                                  onPressed: () => setState(() => _searchQuery = ''),
                                                )
                                              : null,
                                          filled: true,
                                          fillColor: isDark ? AppColors.cardDark : Colors.white,
                                          contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(16),
                                            borderSide: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0)),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(16),
                                            borderSide: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0)),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(16),
                                            borderSide: BorderSide(color: isDark ? Colors.white : Colors.black, width: 1.5),
                                          ),
                                        ),
                                        onChanged: (val) => setState(() => _searchQuery = val),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton(
                                      onPressed: () {
                                        FocusScope.of(context).unfocus();
                                        setState(() {
                                          _showSearch = false;
                                          _searchQuery = '';
                                        });
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: isDark ? Colors.white : Colors.black,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      ),
                                      child: const Text('Cancel', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],

                          // 4. Scrollable List of Friends + Requests
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: _handleRefresh,
                              color: isDark ? Colors.white : Colors.black,
                              child: ListView(
                                controller: _scrollController,
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 180),
                                children: [
                                  // Friend Requests Section
                                  if (friendRequests.isNotEmpty && !_showSearch)
                                    FriendRequestsSection(
                                      requests: friendRequests,
                                      onAccept: (req) async {
                                        await FirestoreService.instance.acceptFriendRequest(
                                          req.id,
                                          widget.user.uid,
                                          widget.user,
                                          req.fromUid,
                                          UserModel(
                                            uid: req.fromUid,
                                            name: req.fromName,
                                            email: '',
                                            photo: req.fromPhoto,
                                            phone: req.fromPhone,
                                          ),
                                        );
                                      },
                                      onDecline: (req) async {
                                        await FirestoreService.instance.declineFriendRequest(req.id);
                                      },
                                    ),

                                  // Friends List
                                  if (friendsSnap.connectionState == ConnectionState.waiting && !friendsSnap.hasData)
                                    _buildLoadingSkeletons(isDark)
                                  else if (friends.isEmpty)
                                    _buildEmptyState()
                                  else
                                    ...filteredFriends.map((f) {
                                      final balance = ledger[f.uid] ?? 0.0;
                                      final isSelected = _selectedFriends.any((sel) => sel.uid == f.uid);

                                      return FriendCard(
                                        key: ValueKey(f.uid),
                                        friend: f,
                                        balance: balance,
                                        hasUnread: unreadState.unread[f.uid] ?? false,
                                        selectionMode: selectionMode,
                                        isSelected: isSelected,
                                        onTap: () {
                                          if (selectionMode) {
                                            _toggleSelect(f);
                                          } else {
                                            widget.onFriendClick(f, balance);
                                          }
                                        },
                                        onLongPress: () {
                                          _toggleSelect(f);
                                        },
                                      );
                                    }),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Floating Selection / Split Bar (hidden when search is active)
                      if (!_showSearch)
                        Positioned(
                          bottom: (MediaQuery.of(context).padding.bottom > 0
                                  ? MediaQuery.of(context).padding.bottom + 6
                                  : 10) +
                              64 +
                              8,
                          left: 0,
                          right: 0,
                          child: SelectionBottomBar(
                            selectedFriends: _selectedFriends,
                            onCreateSplit: () {
                              widget.onSplitClick(List.from(_selectedFriends));
                              _clearSelection();
                            },
                          ),
                        ),


                      // Delete Friend Confirmation Dialog
                      if (_deleteConfirmFriends != null) ...[
                        _buildDeleteDialog(ledger),
                      ],

                      // Logout Confirmation Dialog
                      if (_showLogoutConfirm)
                        ConfirmDialog(
                          iconWidget: const LogoutIcon(size: 52),
                          title: 'Log out?',
                          subtitle: "You'll need to sign in again to access your account.",
                          cancelText: 'Cancel',
                          confirmText: 'Log Out',
                          isLoading: _loggingOut,
                          onCancel: _loggingOut ? () {} : () => setState(() => _showLogoutConfirm = false),
                          onConfirm: () async {
                            setState(() => _loggingOut = true);
                            try {
                              await widget.onLogout();
                            } finally {
                              if (mounted) setState(() => _loggingOut = false);
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
          },
        );
      },
    );
  }

  Widget _buildDeleteDialog(Map<String, double> ledger) {
    final list = _deleteConfirmFriends!;
    final unsettled = list.where((f) => (ledger[f.uid] ?? 0.0).abs() > 0.009).toList();
    final hasDebt = unsettled.isNotEmpty;

    if (hasDebt) {
      final amt = ledger[unsettled.first.uid] ?? 0.0;
      final String reason = unsettled.length > 1
          ? '${unsettled.length} friends have unsettled balances. Please settle all amounts before removing.'
          : amt > 0
              ? '${unsettled.first.name} owes you ₹${amt.abs().toStringAsFixed(2)}. Ask them to pay you before removing.'
              : 'You owe ${unsettled.first.name} ₹${amt.abs().toStringAsFixed(2)}. Pay them before removing.';

      return ConfirmDialog(
        iconEmoji: '⚠️',
        title: 'Settle Up First',
        subtitle: reason,
        cancelText: 'OK',
        confirmText: 'OK',
        isDanger: true,
        onCancel: () => setState(() => _deleteConfirmFriends = null),
        onConfirm: () => setState(() => _deleteConfirmFriends = null),
      );
    }

    final names = list.map((f) => f.name).join(', ');
    final title = list.length > 1 ? 'Remove ${list.length} friends?' : 'Remove $names?';
    final subtitle = list.length > 1
        ? 'This will remove $names from your friends list.'
        : 'This will remove them from your friends list. Their splits will remain recorded.';

    return ConfirmDialog(
      iconEmoji: '🗑️',
      title: title,
      subtitle: subtitle,
      cancelText: 'Cancel',
      confirmText: 'Remove',
      isDanger: true,
      isLoading: _isActionProcessing,
      onCancel: () => setState(() => _deleteConfirmFriends = null),
      onConfirm: () async {
        if (_isActionProcessing) return;
        setState(() => _isActionProcessing = true);
        try {
          await Future.wait(list.map((f) => FirestoreService.instance.removeFriend(widget.user.uid, f.uid)));
          ContactsService.instance.clearCache();
          if (mounted) {
            setState(() {
              _deleteConfirmFriends = null;
              _clearSelection();
            });
          }
        } finally {
          if (mounted) setState(() => _isActionProcessing = false);
        }
      },
    );
  }

  Widget _buildLoadingSkeletons(bool isDark) {
    return Column(
      children: List.generate(
        4,
        (i) => Container(
          height: 72,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : const Color(0xFFF0F0F0),
            borderRadius: BorderRadius.circular(16),
            border: isDark ? Border.all(color: AppColors.borderDark, width: 1) : null,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      child: Column(
        children: [
          const FriendsIcon(size: 96),
          const SizedBox(height: 16),
          Text(
            'No friends yet. Add someone to split expenses.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: isDark ? AppColors.textSubDark : const Color(0xFF888888),
            ),
          ),
        ],
      ),
    );
  }
}
