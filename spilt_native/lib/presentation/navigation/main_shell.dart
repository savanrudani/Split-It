import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/chat_id.dart';
import '../../data/models/friend_model.dart';
import '../../data/models/user_model.dart';
import '../screens/home/home_screen.dart';
import '../screens/splits_tab/splits_tab_screen.dart';
import '../screens/expense_tab/expense_tab_screen.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/add_friend/add_friend_screen.dart';
import '../screens/edit_profile/edit_profile_screen.dart';
import '../screens/split/split_modal.dart';
import '../../data/services/contacts_service.dart';
import '../../data/services/firestore_service.dart';
import '../../data/services/fcm_service.dart';

class MainShell extends StatefulWidget {
  final UserModel user;
  final Future<void> Function() onLogout;

  const MainShell({
    super.key,
    required this.user,
    required this.onLogout,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _activeTab = 0; // 0: Home, 1: Splits, 2: Expense

  // Sub-screens stack
  FriendModel? _activeChatFriend;
  double? _activeChatBalance;
  bool _showAddFriend = false;
  bool _showEditProfile = false;
  bool _showSplitModal = false;
  List<FriendModel> _preSelectedFriends = [];

  // Global "Did you pay?" state
  Map<String, dynamic>? _pendingConfirm;
  bool _confirmLoading = false;

  late Stream<List<FriendModel>> _friendsStream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _friendsStream = FirestoreService.instance.friendsStream(widget.user.uid);
    _checkPendingConfirm();
    ContactsService.instance.fetchContactUsers(widget.user.uid, widget.user.phone);

    // Register FCM token for current user
    FCMService.instance.registerToken(widget.user.uid);

    // Deep link from notification tap
    FCMService.instance.onNotificationTap = _openChatForFriendUid;
    final pendingUid = FCMService.instance.consumePendingFriendUid();
    if (pendingUid != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openChatForFriendUid(pendingUid);
      });
    }
  }

  @override
  void dispose() {
    FCMService.instance.onNotificationTap = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPendingConfirm();
    }
  }

  Future<void> _checkPendingConfirm() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('pendingPayConfirm');
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        if (mounted) setState(() => _pendingConfirm = data);
      } catch (_) {}
    }
  }

  Future<void> _handleConfirmAnswer(bool didPay) async {
    if (_confirmLoading) return;
    setState(() => _confirmLoading = true);
    try {
      if (didPay && _pendingConfirm != null) {
        final amount = (_pendingConfirm!['amount'] as num?)?.toDouble() ?? 0.0;
        final friendUid = _pendingConfirm!['friendUid'] as String? ?? '';
        if (amount > 0 && friendUid.isNotEmpty) {
          final cid = getChatId(widget.user.uid, friendUid);
          await FirestoreService.instance.clearPendingPayments(cid);
          await FirestoreService.instance.addMessage(cid, {
            'type': 'pendingPayment',
            'senderUid': widget.user.uid,
            'senderName': widget.user.name,
            'amount': amount,
            'text': '${widget.user.name} sent ₹${amount.toStringAsFixed(2)} — awaiting confirmation',
            'createdAt': DateTime.now(),
          });
        }
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('pendingPayConfirm');
      if (mounted) setState(() => _pendingConfirm = null);
    } finally {
      if (mounted) setState(() => _confirmLoading = false);
    }
  }

  void _openChat(FriendModel friend, [double? balance]) {
    setState(() {
      _activeChatFriend = friend;
      _activeChatBalance = balance;
    });
  }

  void _openChatForFriendUid(String friendUid) async {
    if (_activeChatFriend?.uid == friendUid) return;
    try {
      final user = await FirestoreService.instance.getUser(friendUid);
      if (user != null && mounted) {
        final friend = FriendModel(
          uid: user.uid,
          name: user.name,
          phone: user.phone,
          photo: user.photo,
          upi: user.upi,
          upiIds: user.upiIds,
        );
        _openChat(friend);
      }
    } catch (_) {}
  }

  void _openSplitModal([List<FriendModel>? preSelected]) {
    setState(() {
      _preSelectedFriends = preSelected ?? [];
      _showSplitModal = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<List<FriendModel>>(
      stream: _friendsStream,
      builder: (context, friendsSnap) {
        final friends = friendsSnap.data ?? [];

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_showSplitModal) {
              setState(() => _showSplitModal = false);
            } else if (_activeChatFriend != null) {
              setState(() => _activeChatFriend = null);
            } else if (_showAddFriend) {
              setState(() => _showAddFriend = false);
            } else if (_showEditProfile) {
              setState(() => _showEditProfile = false);
            } else if (_activeTab != 0) {
              setState(() => _activeTab = 0);
            }
          },
          child: Scaffold(
            backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
            body: Stack(
              children: [
                // 1. Tab Views
                IndexedStack(
                  index: _activeTab,
                  children: [
                    HomeScreen(
                      user: widget.user,
                      isActive: _activeTab == 0 && _activeChatFriend == null && !_showAddFriend && !_showEditProfile && !_showSplitModal,
                      onFriendClick: _openChat,
                      onAddFriendClick: () => setState(() => _showAddFriend = true),
                      onSplitClick: _openSplitModal,
                      onEditProfileClick: () => setState(() => _showEditProfile = true),
                      onLogout: widget.onLogout,
                    ),
                    SplitsTabScreen(
                      user: widget.user,
                      friends: friends,
                      isActive: _activeTab == 1 && _activeChatFriend == null && !_showAddFriend && !_showEditProfile && !_showSplitModal,
                    ),
                    ExpenseTabScreen(
                      user: widget.user,
                      friends: friends,
                      isActive: _activeTab == 2 && _activeChatFriend == null && !_showAddFriend && !_showEditProfile && !_showSplitModal,
                    ),
                  ],
                ),

                // 2. Chat Overlay
                if (_activeChatFriend != null)
                  Positioned.fill(
                    child: ChatScreen(
                      user: widget.user,
                      friend: _activeChatFriend!,
                      initialBalance: _activeChatBalance,
                      onBack: () => setState(() {
                        _activeChatFriend = null;
                        _activeChatBalance = null;
                      }),
                    ),
                  ),

                // 3. Add Friend Overlay
                if (_showAddFriend)
                  Positioned.fill(
                    child: AddFriendScreen(
                      user: widget.user,
                      existingFriends: friends,
                      onBack: () => setState(() => _showAddFriend = false),
                    ),
                  ),

                // 4. Edit Profile Overlay
                if (_showEditProfile)
                  Positioned.fill(
                    child: EditProfileScreen(
                      user: widget.user,
                      onBack: () => setState(() => _showEditProfile = false),
                    ),
                  ),

                // 5. Split Modal Overlay
                if (_showSplitModal)
                  Positioned.fill(
                    child: SplitModal(
                      user: widget.user,
                      friends: friends,
                      preSelectedFriends: _preSelectedFriends,
                      onClose: () => setState(() => _showSplitModal = false),
                    ),
                  ),

                // 6. Glassmorphic Bottom Navigation Bar (hidden in Chat, AddFriend, EditProfile, SplitModal)
                if (_activeChatFriend == null && !_showAddFriend && !_showEditProfile && !_showSplitModal)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: _buildGlassBottomNav(isDark),
                  ),

                // 7. Global "Did you pay?" confirm dialog
                if (_pendingConfirm != null)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.55),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Material(
                        color: Colors.transparent,
                        child: Container(
                          width: 320,
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 32,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('💸', style: TextStyle(fontSize: 40)),
                              const SizedBox(height: 10),
                              Text(
                                'Did you send the payment?',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '₹${(_pendingConfirm!['amount'] as num?)?.toStringAsFixed(2) ?? '0.00'} to ${_pendingConfirm!['friendName'] ?? 'your friend'}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? AppColors.textSubDark : const Color(0xFF666666),
                                ),
                              ),
                              const SizedBox(height: 22),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _confirmLoading ? null : () => _handleConfirmAnswer(false),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                        side: BorderSide(
                                          color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFE0E0E0),
                                        ),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                      child: Text(
                                        "No, I didn't",
                                        style: TextStyle(
                                          color: isDark ? AppColors.textSubDark : const Color(0xFF555555),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: _confirmLoading ? null : () => _handleConfirmAnswer(true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF667EEA),
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                      child: _confirmLoading
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                            )
                                          : const Text(
                                              'Yes, I Paid',
                                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGlassBottomNav(bool isDark) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1A1A2E).withValues(alpha: 0.95)
                : Colors.white.withValues(alpha: 0.92),
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.white.withValues(alpha: 0.6),
                width: 1,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.4)
                    : AppColors.gradientStart.withValues(alpha: 0.12),
                blurRadius: 32,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 60,
              child: Row(
                children: [
                  _buildNavBtn(index: 0, icon: '🏠', label: 'Home', isDark: isDark),
                  _buildNavBtn(index: 1, icon: '🧾', label: 'Splits', isDark: isDark),
                  _buildNavBtn(index: 2, icon: '💳', label: 'Expense', isDark: isDark),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavBtn({
    required int index,
    required String icon,
    required String label,
    required bool isDark,
  }) {
    final isActive = _activeTab == index;

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Top active pill indicator
            if (isActive)
              Positioned(
                top: 0,
                child: Container(
                  width: 36,
                  height: 3,
                  decoration: BoxDecoration(
                    gradient: isDark
                        ? const LinearGradient(colors: [Color(0xFFA78BFA), Color(0xFFC084FC)])
                        : AppColors.twoColorGradient,
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
                  ),
                ),
              ),

            // Icon + Label
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  icon,
                  style: TextStyle(
                    fontSize: isActive ? 22 : 20,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isActive
                        ? (isDark ? const Color(0xFFA78BFA) : AppColors.gradientStart)
                        : (isDark ? const Color(0xFF5555AA) : const Color(0xFFB0B0C8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
