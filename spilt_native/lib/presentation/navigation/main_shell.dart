import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/circular_reveal.dart';
import '../../core/widgets/day_night_capsule_pill.dart';
import '../../core/utils/avatar_utils.dart';
import '../../core/utils/chat_id.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/friend_model.dart';
import '../../data/models/split_model.dart';
import '../../data/models/user_model.dart';
import '../../core/widgets/app_svg_icon.dart';
import '../screens/home/home_screen.dart';
import '../screens/splits_tab/splits_tab_screen.dart';
import '../screens/expense_tab/expense_tab_screen.dart';
import '../screens/profile_tab/profile_tab_screen.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/add_friend/add_friend_screen.dart';
import '../screens/edit_profile/edit_profile_screen.dart';
import '../screens/split/split_modal.dart';
import '../../data/services/contacts_service.dart';
import '../../data/services/firestore_service.dart';
import '../../data/services/fcm_service.dart';
import '../../data/services/unread_service.dart';
import '../../data/services/update_service.dart';
import '../../core/utils/upi_apps.dart';
import '../widgets/user_qr_sheet.dart';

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
  final _expenseTabKey = GlobalKey<ExpenseTabScreenState>();
  final _editProfileKey = GlobalKey<EditProfileScreenState>();
  final _splitModalKey = GlobalKey<SplitModalState>();

  // Sub-screens stack
  FriendModel? _activeChatFriend;
  double? _activeChatBalance;
  bool _showAddFriend = false;
  bool _showEditProfile = false;
  bool _showSplitModal = false;
  SplitModel? _editingSplit;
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
    FirestoreService.instance.prewarmFriends(widget.user.uid);
    FirestoreService.instance.prewarmSplitFrequencies(widget.user.uid);
    _checkPendingConfirm();
    ContactsService.instance.fetchContactUsers(widget.user.uid, widget.user.phone);

    // Register FCM token for current user
    FCMService.instance.registerToken(widget.user.uid);

    // In-App Shake Gesture: Automatically opens User QR code
    UPIChannel.initializeShakeListener(() {
      if (mounted) {
        showUserQrBottomSheet(context, widget.user);
      }
    });

    // Deep link from notification tap
    FCMService.instance.onNotificationTap = _openChatForFriendUid;
    final pendingUid = FCMService.instance.consumePendingFriendUid();
    if (pendingUid != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openChatForFriendUid(pendingUid);
      });
    }

    // Check for APK updates post-frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        UpdateService.instance.checkForUpdate(context, forceCheck: true);
      }
    });
  }

  @override
  void dispose() {
    FCMService.instance.onNotificationTap = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      _checkPendingConfirm();
      await UnreadService.instance.loadFromPrefs();
      await FirestoreService.instance.loadLedgerFromPrefs();
      FirestoreService.instance.reSortHomeFriends();
      if (mounted) {
        UpdateService.instance.checkForUpdate(context, forceCheck: true);
      }
    }
  }

  Future<void> _checkPendingConfirm() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final raw = prefs.getString('pendingPayConfirm');
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final ts = data['timestamp'] as int?;
        if (ts != null && DateTime.now().millisecondsSinceEpoch - ts > 24 * 60 * 60 * 1000) {
          await prefs.remove('pendingPayConfirm');
          return;
        }
        if (!mounted) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          try {
            // Dismiss any open modal bottom sheets, dialogs, or popups so confirmation dialog is immediately visible
            final rootNav = Navigator.of(context, rootNavigator: true);
            rootNav.popUntil((route) => route.isFirst);
          } catch (_) {}
          setState(() => _pendingConfirm = data);
        });
      }
    } catch (_) {}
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
          _openChatForFriendUid(friendUid);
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
    UnreadService.instance.markAsRead(friend.uid);
    FirestoreService.instance.markChatAsRead(widget.user.uid, friend.uid);
    setState(() {
      _activeChatFriend = friend;
      _activeChatBalance = balance;
    });
  }

  void _openChatForFriendUid(String friendUid) async {
    if (_activeChatFriend?.uid == friendUid) {
      UnreadService.instance.markAsRead(friendUid);
      FirestoreService.instance.markChatAsRead(widget.user.uid, friendUid);
      return;
    }

    // 1. Check in-memory pre-warmed cache first (synchronous, 0ms, works offline)
    final cached = FirestoreService.instance.cachedHomeFriends ??
        FirestoreService.instance.cachedFriends ??
        [];
    for (final f in cached) {
      if (f.uid == friendUid) {
        _openChat(f);
        return;
      }
    }

    // 2. Fallback: query Firestore if friend isn't in local cache yet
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

  void _openSplitModal({List<FriendModel>? preSelected, SplitModel? editSplit}) {
    setState(() {
      _preSelectedFriends = preSelected ?? [];
      _editingSplit = editSplit;
      _showSplitModal = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<List<FriendModel>>(
      initialData: FirestoreService.instance.cachedHomeFriends ?? FirestoreService.instance.cachedFriends,
      stream: _friendsStream,
      builder: (context, friendsSnap) {
        final friends = friendsSnap.data ?? FirestoreService.instance.cachedHomeFriends ?? FirestoreService.instance.cachedFriends ?? [];

        return ListenableBuilder(
          listenable: ThemeTransitionController.instance,
          builder: (context, _) {
            final tr = ThemeTransitionController.instance;
            final effectiveStatusBarDark = (tr.isTransitioning && tr.waveTouchedTop)
                ? tr.targetIsDark
                : isDark;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: effectiveStatusBarDark ? Brightness.light : Brightness.dark,
                statusBarBrightness: effectiveStatusBarDark ? Brightness.dark : Brightness.light,
              ),
              child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              if (_pendingConfirm != null) {
                _handleConfirmAnswer(false);
              } else if (_showSplitModal) {
                if (_splitModalKey.currentState?.handleBackPress() ?? false) {
                  return;
                }
                setState(() {
                  _showSplitModal = false;
                  _editingSplit = null;
                });
              } else if (_activeChatFriend != null) {
                setState(() => _activeChatFriend = null);
              } else if (_showAddFriend) {
                setState(() => _showAddFriend = false);
              } else if (_showEditProfile) {
                if (_editProfileKey.currentState?.handleBackPress() ?? false) {
                  return;
                }
                setState(() => _showEditProfile = false);
              } else if (_activeTab == 2 && (_expenseTabKey.currentState?.handleBackPress() ?? false)) {
                return;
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
                      onSplitClick: (preSelected) => _openSplitModal(preSelected: preSelected),
                      onEditProfileClick: () => setState(() => _showEditProfile = true),
                      onLogout: widget.onLogout,
                    ),
                    SplitsTabScreen(
                      user: widget.user,
                      friends: friends,
                      isActive: _activeTab == 1 && _activeChatFriend == null && !_showAddFriend && !_showEditProfile && !_showSplitModal,
                      onEditSplit: (split) => _openSplitModal(editSplit: split),
                    ),
                    ExpenseTabScreen(
                      key: _expenseTabKey,
                      user: widget.user,
                      friends: friends,
                      isActive: _activeTab == 2 && _activeChatFriend == null && !_showAddFriend && !_showEditProfile && !_showSplitModal,
                    ),
                    ProfileTabScreen(
                      user: widget.user,
                      isActive: _activeTab == 3 && _activeChatFriend == null && !_showAddFriend && !_showEditProfile && !_showSplitModal,
                      onEditProfile: () => setState(() => _showEditProfile = true),
                      onLogout: widget.onLogout,
                    ),
                  ],
                ),

                // 2. Chat Overlay
                if (_activeChatFriend != null)
                  Positioned.fill(
                    child: ChatScreen(
                      key: ValueKey(_activeChatFriend!.uid),
                      user: widget.user,
                      friend: _activeChatFriend!,
                      friends: friends,
                      initialBalance: _activeChatBalance,
                      onBack: () {
                        if (_activeChatFriend != null) {
                          UnreadService.instance.markAsRead(_activeChatFriend!.uid);
                        }
                        setState(() {
                          _activeChatFriend = null;
                          _activeChatBalance = null;
                        });
                      },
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
                      key: _editProfileKey,
                      user: widget.user,
                      onBack: () => setState(() => _showEditProfile = false),
                    ),
                  ),

                // 5. Split Modal Overlay
                if (_showSplitModal)
                  Positioned.fill(
                    child: SplitModal(
                      key: _splitModalKey,
                      user: widget.user,
                      friends: FirestoreService.instance.cachedSplitFriends ?? friends,
                      preSelectedFriends: _preSelectedFriends,
                      isEdit: _editingSplit != null,
                      initialSplit: _editingSplit,
                      onClose: () => setState(() {
                        _showSplitModal = false;
                        _editingSplit = null;
                      }),
                    ),
                  ),

                // 6. Floating Pill Bottom Navigation Bar (hidden in Chat, AddFriend, EditProfile, SplitModal, or when Keyboard is open)
                if (_activeChatFriend == null &&
                    !_showAddFriend &&
                    !_showEditProfile &&
                    !_showSplitModal &&
                    MediaQuery.of(context).viewInsets.bottom == 0) ...[
                  // Bottom masking shield: smoothly fades in behind the pill and stays 100% solid below it
                  // to prevent scrolled list items from peeking out underneath the navbar
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: (MediaQuery.of(context).padding.bottom > 0
                            ? MediaQuery.of(context).padding.bottom + 6
                            : 12) +
                        64,
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.22, 0.45, 1.0],
                            colors: [
                              (isDark ? AppColors.bgDark : AppColors.bgLight).withValues(alpha: 0.0),
                              (isDark ? AppColors.bgDark : AppColors.bgLight).withValues(alpha: 0.65),
                              isDark ? AppColors.bgDark : AppColors.bgLight,
                              isDark ? AppColors.bgDark : AppColors.bgLight,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Area below navbar pill touch blocker: absorbs any accidental taps in the empty margin/padding
                  // below the pill navbar so clicks do not hit friends or list items scrolled behind it.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: (MediaQuery.of(context).padding.bottom > 0
                            ? MediaQuery.of(context).padding.bottom + 6
                            : 12),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {}, // absorbs tap
                      child: const SizedBox.expand(),
                    ),
                  ),

                  // Floating Pill Navbar
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: MediaQuery.of(context).padding.bottom > 0
                        ? MediaQuery.of(context).padding.bottom + 6
                        : 12,
                    child: _buildPillBottomNav(isDark),
                  ),
                ],

                // Full-Screen Circular Theme Wave Reveal Overlay (Covers both Profile tab and Floating Pill Navbar)
                ListenableBuilder(
                  listenable: ThemeTransitionController.instance,
                  builder: (context, _) {
                    final tr = ThemeTransitionController.instance;
                    if (!tr.isTransitioning || tr.progress <= 0) return const SizedBox.shrink();

                    final size = MediaQuery.of(context).size;
                    final maxR = calculateMaxRadius(tr.toggleCenter, size);
                    final radius = maxR * tr.progress;

                    return Stack(
                      children: [
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ClipPath(
                              clipper: CircularRevealClipper(
                                center: tr.toggleCenter,
                                radius: radius,
                              ),
                              child: Stack(
                                children: [
                                  // Full-screen background in target theme
                                  Positioned.fill(
                                    child: Container(
                                      color: tr.targetIsDark ? AppColors.bgDark : AppColors.bgLight,
                                    ),
                                  ),

                                  // Target theme profile screen content
                                  Positioned.fill(
                                    child: ProfileTabScreen(
                                      user: widget.user,
                                      isActive: true,
                                      onEditProfile: () => setState(() => _showEditProfile = true),
                                      onLogout: widget.onLogout,
                                      forcedDark: tr.targetIsDark,
                                      isOverlay: true,
                                    ),
                                  ),

                                  // Bottom masking shield in target theme
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    height: (MediaQuery.of(context).padding.bottom > 0
                                            ? MediaQuery.of(context).padding.bottom + 6
                                            : 12) +
                                        64,
                                    child: IgnorePointer(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            stops: const [0.0, 0.22, 0.45, 1.0],
                                            colors: [
                                              (tr.targetIsDark ? AppColors.bgDark : AppColors.bgLight).withValues(alpha: 0.0),
                                              (tr.targetIsDark ? AppColors.bgDark : AppColors.bgLight).withValues(alpha: 0.65),
                                              tr.targetIsDark ? AppColors.bgDark : AppColors.bgLight,
                                              tr.targetIsDark ? AppColors.bgDark : AppColors.bgLight,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Floating Pill Navbar in target theme!
                                  Positioned(
                                    left: 12,
                                    right: 12,
                                    bottom: MediaQuery.of(context).padding.bottom > 0
                                        ? MediaQuery.of(context).padding.bottom + 6
                                        : 12,
                                    child: _buildPillBottomNav(tr.targetIsDark),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Glowing shockwave perimeter ring above everything
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: WaveRingPainter(
                                center: tr.toggleCenter,
                                radius: radius,
                                isTargetDark: tr.targetIsDark,
                              ),
                            ),
                          ),
                        ),

                        // Foreground Day/Night Toggle Pill: sits ON TOP of the circular wave and shockwave ring,
                        // so the circular wave and color transition emerge and expand from BEHIND the pill!
                        if (tr.toggleRect != Rect.zero)
                          Positioned(
                            left: tr.toggleRect.left,
                            top: tr.toggleRect.top,
                            width: tr.toggleRect.width,
                            height: tr.toggleRect.height,
                            child: IgnorePointer(
                              child: DayNightCapsulePill(
                                effectiveOrbFraction: tr.targetIsDark ? tr.progress : (1.0 - tr.progress),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                // 7. Global "Did you pay?" confirm dialog
                if (_pendingConfirm != null)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: _confirmLoading ? null : () => _handleConfirmAnswer(false),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.55),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: GestureDetector(
                          onTap: () {}, // prevent tap on card from dismissing
                          child: Material(
                            color: Colors.transparent,
                            child: Container(
                          width: 320,
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF141416) : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark ? const Color(0xFF26262B) : const Color(0xFFE5E5EB),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.25),
                                blurRadius: 32,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Builder(
                                builder: (_) {
                                  final amt = (_pendingConfirm!['amount'] as num?)?.toDouble() ?? 0.0;
                                  final fUid = _pendingConfirm!['friendUid'] as String? ?? '';
                                  final fName = _pendingConfirm!['friendName'] as String? ?? 'Friend';
                                  final matchedFriends = friends.where((f) => f.uid == fUid);
                                  final fPhoto = matchedFriends.isNotEmpty ? matchedFriends.first.photo : null;
                                  return Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      UserAvatar(
                                        name: widget.user.name,
                                        photo: widget.user.photo,
                                        size: 46,
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: AppColors.positiveGreen.withValues(alpha: isDark ? 0.20 : 0.12),
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                Formatters.currency(amt),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.positiveGreen,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 20,
                                              color: isDark ? Colors.white70 : const Color(0xFF444444),
                                            ),
                                          ],
                                        ),
                                      ),
                                      UserAvatar(
                                        name: fName,
                                        photo: fPhoto,
                                        size: 46,
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 16),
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
                                    child: ElevatedButton(
                                      onPressed: _confirmLoading ? null : () => _handleConfirmAnswer(false),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isDark ? Colors.white : Colors.black,
                                        foregroundColor: isDark ? Colors.black : Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                      child: Text(
                                        "No, I didn't",
                                        style: TextStyle(
                                          color: isDark ? Colors.black : Colors.white,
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
                                        backgroundColor: AppColors.positiveGreen,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                      child: _confirmLoading
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text(
                                              'Yes, I Paid',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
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
                ),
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
  }

  Widget _buildPillBottomNav(bool isDark) {
    return Container(
      height: 64,
      decoration: ShapeDecoration(
        color: isDark ? Colors.black : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.15)
                : Colors.black.withValues(alpha: 0.08),
            width: 1.2,
          ),
        ),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
            blurRadius: 24,
            spreadRadius: 1,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: StadiumBorder()),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slotWidth = constraints.maxWidth / 4;
              final capsuleHeight = constraints.maxHeight;
              final capsuleWidth = (slotWidth - 6).clamp(70.0, 84.0);

              return Stack(
                children: [
                  // 1. Sliding perfect stadium pill indicator
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    left: _activeTab * slotWidth + (slotWidth - capsuleWidth) / 2,
                    top: (constraints.maxHeight - capsuleHeight) / 2,
                    width: capsuleWidth,
                    height: capsuleHeight,
                    child: Container(
                      decoration: ShapeDecoration(
                        color: isDark ? Colors.white : Colors.black,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),

                  // 2. Clickable Tab Icons Row
                  Row(
                    children: [
                      _buildPillNavBtn(index: 0, iconName: 'home', isDark: isDark),
                      _buildPillNavBtn(index: 1, iconName: 'splits', isDark: isDark),
                      _buildPillNavBtn(index: 2, iconName: 'expense', isDark: isDark),
                      _buildPillNavBtn(index: 3, iconName: 'profile', isDark: isDark),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPillNavBtn({
    required int index,
    required String iconName,
    required bool isDark,
  }) {
    final isActive = _activeTab == index;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _activeTab = index),
        child: Center(
          child: AppSvgIcon(
            iconName,
            size: iconName == 'splits' ? 34 : 30,
            forceDark: isActive ? !isDark : isDark,
          ),
        ),
      ),
    );
  }
}
