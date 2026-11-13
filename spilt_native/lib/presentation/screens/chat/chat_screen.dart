import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/chat_id.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/upi_apps.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/shake_widget.dart';
import '../../../core/widgets/split_qr_view.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/message_model.dart';
import '../../../data/models/split_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/fcm_service.dart';
import '../../../data/services/firestore_service.dart';
import '../../../data/services/unread_service.dart';
import '../split/split_modal.dart';
import 'widgets/chat_bottom_bar.dart';
import 'widgets/delete_request_card.dart';
import 'widgets/message_bubble.dart';
import 'widgets/money_request_card.dart';
import 'widgets/payment_app_sheet.dart';
import 'widgets/payment_card.dart';
import 'widgets/payment_request_card.dart';
import 'widgets/pending_payment_card.dart';
import 'widgets/request_status_card.dart';
import 'widgets/split_card.dart';

class _ChatItem {
  final String? dateLabel;
  final MessageModel? message;
  _ChatItem.date(this.dateLabel) : message = null;
  _ChatItem.message(this.message) : dateLabel = null;
}

class ChatScreen extends StatefulWidget {
  final UserModel user;
  final FriendModel friend;
  final List<FriendModel> friends;
  final double? initialBalance;
  final VoidCallback onBack;

  const ChatScreen({
    super.key,
    required this.user,
    required this.friend,
    this.friends = const [],
    this.initialBalance,
    required this.onBack,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  List<UPIAppInfo> _installedApps = [];

  // Read receipts tracking
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _chatReadsSub;
  StreamSubscription<List<MessageModel>>? _messagesSub;
  int _friendLastRead = 0;
  int _friendLastDelivered = 0;

  // Foreground / lifecycle tracking
  bool _isAppResumed = true;

  // Reminder cooldown
  bool _isRemindCooldown = false;
  String _remindCooldownText = 'Remind';
  Timer? _cooldownTimer;

  // Action busy lock to prevent double clicks
  bool _isBusy = false;

  // Modals state
  MessageModel? _deleteTarget;
  bool _showDeleteConfirm = false;
  String _deleteScope = 'all'; // 'all' or 'me'

  // Request Money Modal
  final _requestAmountController = TextEditingController();
  final _requestNoteController = TextEditingController();
  final _requestAmountFocusNode = FocusNode();
  bool _showRequestModal = false;
  String _requestMoneyError = '';
  final _requestShakeKey = GlobalKey<ShakeWidgetState>();

  // Cash Settle Modal
  final _cashAmountController = TextEditingController();
  bool _showCashModal = false;
  String _cashSettleError = '';
  final _cashShakeKey = GlobalKey<ShakeWidgetState>();

  // Partial Pay Modal
  final _partialPayController = TextEditingController();
  bool _showPartialModal = false;
  String _partialPayError = '';
  final _partialPayShakeKey = GlobalKey<ShakeWidgetState>();

  // Delete Request for Split
  MessageModel? _splitDeleteTarget;
  final _deleteReasonController = TextEditingController();
  bool _showSplitDeleteReasonModal = false;

  // Edit Split Modal
  SplitModel? _editSplitTarget;

  String get _chatId => getChatId(widget.user.uid, widget.friend.uid);

  late final Stream<Map<String, double>> _ledgerStream;
  late final Stream<List<MessageModel>> _messagesStream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FCMService.instance.activeChatFriendUid = widget.friend.uid;

    _ledgerStream = FirestoreService.instance.ledgerStream(widget.user.uid, [widget.friend.uid]);
    _messagesStream = FirestoreService.instance.messagesStream(_chatId);

    // Auto-mark read when new messages arrive live while chat is open in the foreground
    _messagesSub = _messagesStream.listen((messages) {
      final isForeground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (!mounted || !_isAppResumed || !isForeground) return;
      if (messages.isEmpty) return;
      if (messages.last.senderUid == widget.friend.uid) {
        _markRead();
      }
    });

    _loadUPIApps();
    _markRead();
    _listenFriendReadReceipts();
    _checkReminderCooldown();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 30), (_) => _checkReminderCooldown());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isForeground = (state == AppLifecycleState.resumed);
    _isAppResumed = isForeground;

    if (isForeground) {
      FCMService.instance.activeChatFriendUid = widget.friend.uid;
      _markRead();
    } else {
      // App is minimized, hidden, in app-switcher, or in background
      FCMService.instance.activeChatFriendUid = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (FCMService.instance.activeChatFriendUid == widget.friend.uid) {
      FCMService.instance.activeChatFriendUid = null;
    }
    _messagesSub?.cancel();
    _chatReadsSub?.cancel();
    _cooldownTimer?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    _requestAmountController.dispose();
    _requestNoteController.dispose();
    _requestAmountFocusNode.dispose();
    _cashAmountController.dispose();
    _partialPayController.dispose();
    _deleteReasonController.dispose();
    super.dispose();
  }

  Future<void> _loadUPIApps() async {
    final apps = await UPIChannel.getInstalledUPIApps();
    if (mounted) setState(() => _installedApps = apps);
  }

  Future<void> _markRead() async {
    UnreadService.instance.markAsRead(widget.friend.uid);
    await FirestoreService.instance.markChatAsRead(widget.user.uid, widget.friend.uid);
  }

  void _listenFriendReadReceipts() {
    _chatReadsSub = FirebaseFirestore.instance
        .collection('chatReads')
        .doc('${_chatId}_${widget.friend.uid}')
        .snapshots()
        .listen((snap) {
      if (snap.exists) {
        final lr = snap.data()?['lastRead'];
        final ld = snap.data()?['lastDelivered'];
        int secRead = 0;
        int secDelivered = 0;
        if (lr is Timestamp) {
          secRead = lr.seconds;
        } else if (lr is DateTime) {
          secRead = lr.millisecondsSinceEpoch ~/ 1000;
        }
        if (ld is Timestamp) {
          secDelivered = ld.seconds;
        } else if (ld is DateTime) {
          secDelivered = ld.millisecondsSinceEpoch ~/ 1000;
        }
        if (mounted) {
          setState(() {
            _friendLastRead = secRead;
            _friendLastDelivered = secDelivered;
          });
        }
      }
    });
  }

  Future<void> _checkReminderCooldown() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'remind_${widget.user.uid}_${widget.friend.uid}';
    final raw = prefs.getString(key);
    List<int> times = [];
    if (raw != null) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        times = List<int>.from(map['times'] ?? []);
      } catch (_) {}
    }

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final todayTimes = times.where((t) => t >= todayStart).toList();

    if (todayTimes.length >= 2) {
      if (mounted) {
        setState(() {
          _isRemindCooldown = true;
          _remindCooldownText = 'Max 2 reached';
        });
      }
      return;
    }

    if (todayTimes.isNotEmpty) {
      final lastTime = todayTimes.reduce((a, b) => a > b ? a : b);
      final minsGap = (now.millisecondsSinceEpoch - lastTime) / (1000 * 60);
      if (minsGap < 30) {
        final nextIn = (30 - minsGap).ceil();
        if (mounted) {
          setState(() {
            _isRemindCooldown = true;
            _remindCooldownText = '${nextIn}m cooldown';
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        _isRemindCooldown = false;
        _remindCooldownText = 'Remind';
      });
    }
  }

  Future<void> _recordReminder() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'remind_${widget.user.uid}_${widget.friend.uid}';
    final raw = prefs.getString(key);
    List<int> times = [];
    if (raw != null) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        times = List<int>.from(map['times'] ?? []);
      } catch (_) {}
    }

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final todayTimes = times.where((t) => t >= todayStart).toList();
    todayTimes.add(now.millisecondsSinceEpoch);

    await prefs.setString(key, jsonEncode({'times': todayTimes}));
    _checkReminderCooldown();
  }

  void _scrollToBottom([bool animated = false]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        if (animated) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        } else {
          _scrollController.jumpTo(0.0);
        }
      }
    });
  }

  String _getMsgStatus(MessageModel msg) {
    if (msg.senderUid != widget.user.uid) return 'received';
    final sec = (msg.createdAt?.millisecondsSinceEpoch ?? 0) ~/ 1000;
    if (sec <= 0) return 'sending';
    if (_friendLastRead > 0 && sec <= (_friendLastRead + 5)) return 'seen';
    if (_friendLastDelivered > 0 && sec <= (_friendLastDelivered + 5)) return 'delivered';
    return 'sent';
  }

  // Send normal text message
  Future<void> _handleSendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _isBusy) return;

    setState(() => _isBusy = true);
    _textController.clear();
    try {
      await FirestoreService.instance.addMessage(_chatId, {
        'type': 'text',
        'senderUid': widget.user.uid,
        'senderName': widget.user.name,
        'text': text,
        'createdAt': DateTime.now(),
      });
      _scrollToBottom(true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // Open Payment App Sheet
  void _openPaymentSheet(double amount) async {
    if (amount <= 0) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('pendingPayConfirm', jsonEncode({
        'amount': amount,
        'friendUid': widget.friend.uid,
        'friendName': widget.friend.name,
        'isManual': true,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      }));
    } catch (_) {}

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PaymentAppSheet(
        friend: widget.friend,
        amount: amount,
        installedApps: _installedApps,
        onPaymentDispatched: ({
          required double amount,
          required String friendUid,
          required String friendName,
          bool isManual = false,
        }) async {
          // Save pendingPayConfirm flag in SharedPreferences so confirm dialog shows if app closes/reopens
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('pendingPayConfirm', jsonEncode({
              'amount': amount,
              'friendUid': friendUid,
              'friendName': friendName,
              'isManual': isManual,
              'timestamp': DateTime.now().millisecondsSinceEpoch,
            }));
          } catch (_) {}
        },
      ),
    );
  }

  // Handle Money Request
  Future<void> _handleSendMoneyRequest() async {
    final amt = double.tryParse(_requestAmountController.text.trim()) ?? 0.0;
    if (_isBusy) return;
    if (amt <= 0) {
      setState(() => _requestMoneyError = 'Please enter a valid amount');
      _requestShakeKey.currentState?.shake();
      HapticFeedback.vibrate();
      return;
    }
    if (amt > 999999.0) {
      setState(() => _requestMoneyError = 'Amount cannot exceed ₹9,99,999');
      _requestShakeKey.currentState?.shake();
      HapticFeedback.vibrate();
      return;
    }
    final note = _requestNoteController.text.trim();

    _requestAmountFocusNode.unfocus();
    setState(() {
      _showRequestModal = false;
      _requestMoneyError = '';
      _isBusy = true;
    });
    _requestAmountController.clear();
    _requestNoteController.clear();

    try {
      // Immediately updates ledger: friend owes me
      await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, widget.friend.uid, amt);

      await FirestoreService.instance.addMessage(_chatId, {
        'type': 'moneyRequest',
        'senderUid': widget.user.uid,
        'senderName': widget.user.name,
        'receiverUid': widget.friend.uid,
        'receiverName': widget.friend.name,
        'amount': amt,
        'note': note,
        'status': 'pending',
        'createdAt': DateTime.now(),
      });
      _scrollToBottom(true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // Handle reminder
  Future<void> _handleRemind(double balance) async {
    if (_isBusy) return;

    if (_isRemindCooldown) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 90, left: 24, right: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: const Color(0xFF1A1A2E),
            content: Text(
              'Reminder already sent. Cooldown: $_remindCooldownText remaining.',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    setState(() => _isBusy = true);

    try {
      await FirestoreService.instance.addMessage(_chatId, {
        'type': 'paymentRequest',
        'senderUid': widget.user.uid,
        'senderName': widget.user.name,
        'amount': balance.abs(),
        'upi': widget.user.upi,
        'createdAt': DateTime.now(),
      });
      await _recordReminder();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 90, left: 24, right: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: const Color(0xFF1A1A2E),
            content: Text(
              'Reminder sent to ${widget.friend.name} 🔔',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      _scrollToBottom(true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // Confirm payment received
  Future<void> _handlePaymentConfirmed(MessageModel msg) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final amt = msg.amount ?? 0.0;
      await FirestoreService.instance.settlePayment(widget.friend.uid, widget.user.uid, amt);

      await FirestoreService.instance.updateMessage(_chatId, msg.id, {
        'type': 'payment',
        'senderUid': widget.friend.uid,
        'senderName': widget.friend.name,
        'confirmedByUid': widget.user.uid,
        'confirmedByName': widget.user.name,
        'amount': amt,
        'text': '${widget.user.name} confirmed receipt of ₹${amt.toStringAsFixed(2)}',
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // Dispute payment
  Future<void> _handlePaymentDisputed(MessageModel msg) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final amt = msg.amount ?? 0.0;
      final amtStr = amt % 1 == 0 ? amt.toInt().toString() : amt.toStringAsFixed(2);
      await FirestoreService.instance.updateMessage(_chatId, msg.id, {
        'disputed': true,
        'disputeText': '${widget.user.name} did not receive ₹${amt.toStringAsFixed(2)} — please check your payment app.',
      });

      // Dispatch push notification to payer that receiver claims payment was not received
      if (msg.senderUid.isNotEmpty) {
        FCMService.instance.sendNotificationToUser(
          recipientUid: msg.senderUid,
          title: 'Payment Not Received',
          body: '${widget.user.name} reported they haven\'t received ₹$amtStr. Please verify or retry payment.',
          data: {
            'friendUid': widget.user.uid,
            'recipientUid': msg.senderUid,
            'msgId': msg.id,
            'type': 'paymentDispute',
          },
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<Map<String, double>>(
      stream: _ledgerStream,
      builder: (context, ledgerSnap) {
        final balance = ledgerSnap.data?[widget.friend.uid] ?? widget.initialBalance ?? 0.0;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: isDark ? const Color(0xFF0F0F12) : Colors.white,
            statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          ),
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return;
              if (_editSplitTarget != null) {
                setState(() => _editSplitTarget = null);
                return;
              }
              if (_showRequestModal) {
                _requestAmountFocusNode.unfocus();
                setState(() => _showRequestModal = false);
                return;
              }
              if (_showCashModal) {
                setState(() => _showCashModal = false);
                return;
              }
              if (_showPartialModal) {
                setState(() => _showPartialModal = false);
                return;
              }
              if (_showSplitDeleteReasonModal) {
                setState(() => _showSplitDeleteReasonModal = false);
                return;
              }
              if (_showDeleteConfirm) {
                setState(() => _showDeleteConfirm = false);
                return;
              }
              widget.onBack();
            },
            child: Scaffold(
              backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
              appBar: _buildAppBar(context, balance, isDark),
              body: Stack(
              children: [
                Column(
                children: [
                  // Pending Bar (TO PAY / TO TAKE / SETTLED)
                  _buildPendingBar(balance, isDark),

                  // Messages Stream
                  Expanded(
                    child: StreamBuilder<List<MessageModel>>(
                      stream: _messagesStream,
                      builder: (context, msgSnap) {
                        final rawMessages = msgSnap.data ?? [];
                        final messages = rawMessages.where((m) => !m.deletedFor.contains(widget.user.uid)).toList();

                        if (msgSnap.connectionState == ConnectionState.waiting && messages.isEmpty) {
                          return const _DelayedSpinner();
                        }

                        if (messages.isEmpty) {
                          return Center(
                            child: Text(
                              'No messages yet. Say hi to ${widget.friend.name}!',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? AppColors.textSubDark : const Color(0xFFAAAAAA),
                              ),
                            ),
                          );
                        }

                        // Build grouped chat items with Date Separators in reversed order (newest at bottom)
                        final chatItems = _buildGroupedChatItems(messages).reversed.toList();

                        return ListView.builder(
                          controller: _scrollController,
                          reverse: true,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          itemCount: chatItems.length,
                          itemBuilder: (context, index) {
                            final item = chatItems[index];

                            // Date Separator Chip
                            if (item.dateLabel != null) {
                              return Center(
                                child: Container(
                                  margin: const EdgeInsets.symmetric(vertical: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.mutedDark
                                        : AppColors.mutedLight,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    item.dateLabel!,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                              );
                            }

                            final msg = item.message!;
                            final isMe = msg.senderUid == widget.user.uid;
                            final timeStr = Formatters.formatTime(msg.createdAt);
                            final status = _getMsgStatus(msg);

                            switch (msg.type) {
                              case 'split':
                                return SplitCard(
                                  message: msg,
                                  isMe: isMe,
                                  settled: balance.abs() < 0.01,
                                  timeStr: timeStr,
                                  status: status,
                                  user: widget.user,
                                  partner: widget.friend,
                                  onRequestDelete: !isMe
                                      ? () async {
                                          final existingPending = await FirebaseFirestore.instance
                                              .collection('chats')
                                              .doc(_chatId)
                                              .collection('messages')
                                              .where('type', isEqualTo: 'deleteRequest')
                                              .where('targetMsgId', isEqualTo: msg.id)
                                              .where('status', isEqualTo: 'pending')
                                              .limit(1)
                                              .get();
                                          if (existingPending.docs.isNotEmpty) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('A delete request is already pending for this split.')),
                                              );
                                            }
                                            return;
                                          }
                                          setState(() {
                                            _splitDeleteTarget = msg;
                                            _showSplitDeleteReasonModal = true;
                                          });
                                        }
                                      : null,
                                  onLongPress: () => _showSplitOptions(msg, isMe),
                                );

                              case 'paymentRequest':
                                return PaymentRequestCard(
                                  message: msg,
                                  isMe: isMe,
                                  timeStr: timeStr,
                                  status: status,
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );

                              case 'pendingPayment':
                                final latestPending = messages.reversed.cast<MessageModel?>().firstWhere(
                                  (m) => m?.type == 'pendingPayment' && !(m?.disputed ?? false),
                                  orElse: () => null,
                                );
                                final isLatest = latestPending?.id == msg.id;

                                return PendingPaymentCard(
                                  message: msg,
                                  isMe: isMe,
                                  timeStr: timeStr,
                                  status: status,
                                  isLatestPending: isLatest,
                                  isProcessing: _isBusy,
                                  onReceived: () => _handlePaymentConfirmed(msg),
                                  onNotReceived: () => _handlePaymentDisputed(msg),
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );

                              case 'payment':
                                return PaymentCard(
                                  message: msg,
                                  isMe: isMe,
                                  partnerName: widget.friend.name,
                                  timeStr: timeStr,
                                  status: status,
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );

                              case 'moneyRequest':
                                return MoneyRequestCard(
                                  message: msg,
                                  isMe: isMe,
                                  timeStr: timeStr,
                                  status: status,
                                  onRequestDelete: !isMe
                                      ? () async {
                                          final existingPending = await FirebaseFirestore.instance
                                              .collection('chats')
                                              .doc(_chatId)
                                              .collection('messages')
                                              .where('type', isEqualTo: 'deleteRequest')
                                              .where('targetMsgId', isEqualTo: msg.id)
                                              .where('status', isEqualTo: 'pending')
                                              .limit(1)
                                              .get();
                                          if (existingPending.docs.isNotEmpty) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('A delete request is already pending for this split.')),
                                              );
                                            }
                                            return;
                                          }
                                          setState(() {
                                            _splitDeleteTarget = msg;
                                            _showSplitDeleteReasonModal = true;
                                          });
                                        }
                                      : null,
                                  onLongPress: () => _showMoneyRequestOptions(msg, isMe),
                                );

                              case 'deleteRequest':
                                return DeleteRequestCard(
                                  message: msg,
                                  isMe: isMe,
                                  onApprove: () => _approveDeleteRequest(msg),
                                  onDecline: () => _declineDeleteRequest(msg),
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );

                              case 'deleteRequestDeclined':
                                return RequestStatusCard(
                                  message: msg,
                                  isMe: isMe,
                                  timeStr: timeStr,
                                  status: status,
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );

                              default:
                                if (msg.text != null &&
                                    (msg.text!.contains('approved the delete request') ||
                                     msg.text!.contains('declined the delete request'))) {
                                  return RequestStatusCard(
                                    message: msg,
                                    isMe: isMe,
                                    timeStr: timeStr,
                                    status: status,
                                    onLongPress: () => _showMessageDeleteSheet(msg),
                                  );
                                }
                                return MessageBubble(
                                  message: msg,
                                  isMe: isMe,
                                  status: status,
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );
                            }
                          },
                        );
                      },
                    ),
                  ),

                  // Bottom Action Bar with 3 Equal Action Buttons + WhatsApp Input
                  StreamBuilder<List<MessageModel>>(
                    stream: _messagesStream,
                    builder: (context, msgSnap) {
                      final msgs = msgSnap.data ?? [];
                      final hasPending = msgs.any(
                        (m) => m.type == 'pendingPayment' && m.senderUid == widget.user.uid && !m.disputed,
                      );

                      return ChatBottomBar(
                        textController: _textController,
                        balance: balance,
                        hasPendingPayment: hasPending,
                        payDisabled: hasPending,
                        isRemindCooldown: _isRemindCooldown,
                        remindCooldownText: _remindCooldownText,
                        isBusy: _isBusy,
                        onPayTap: () => _openPaymentSheet(balance.abs()),
                        onRemindTap: () => _handleRemind(balance),
                        onRequestTap: () {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _requestMoneyError = '';
                            _showRequestModal = true;
                          });
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && _showRequestModal) {
                              _requestAmountFocusNode.requestFocus();
                            }
                          });
                        },
                        onPartialPayTap: () {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _partialPayError = '';
                            _showPartialModal = true;
                          });
                        },
                        onSettleTap: () {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _cashSettleError = '';
                            _showCashModal = true;
                          });
                        },
                        onSend: _handleSendMessage,
                      );
                    },
                  ),
                ],
              ),

              // Request Money Modal
              if (_showRequestModal) _buildRequestMoneyModal(),

              // Cash Settle Modal
              if (_showCashModal) _buildCashModal(balance.abs()),

              // Partial Pay Modal
              if (_showPartialModal) _buildPartialPayModal(balance.abs()),

              // Reason modal for split delete request
              if (_showSplitDeleteReasonModal) _buildSplitDeleteReasonModal(),

              // Edit Split Modal (from Chat on Long Press)
              if (_editSplitTarget != null)
                Positioned.fill(
                  child: SplitModal(
                    user: widget.user,
                    friends: widget.friends.isNotEmpty
                        ? widget.friends
                        : (FirestoreService.instance.cachedFriends ?? [widget.friend]),
                    isEdit: true,
                    initialSplit: _editSplitTarget,
                    onClose: () => setState(() => _editSplitTarget = null),
                  ),
                ),

              // Delete confirmation dialog
              if (_showDeleteConfirm && _deleteTarget != null)
                ConfirmDialog(
                  iconEmoji: '🗑️',
                  title: _deleteScope == 'all' ? 'Delete for everyone?' : 'Delete for me?',
                  subtitle: 'This action cannot be undone.',
                  cancelText: 'Cancel',
                  confirmText: 'Delete',
                  isDanger: true,
                  isLoading: _isBusy,
                  onCancel: () => setState(() => _showDeleteConfirm = false),
                  onConfirm: () async {
                    if (_isBusy) return;
                    setState(() => _isBusy = true);
                    try {
                      if (_deleteScope == 'all') {
                        if (_deleteTarget!.type == 'moneyRequest' && _deleteTarget!.senderUid == widget.user.uid) {
                          await FirestoreService.instance.updateLedgerAfterSplit(
                            widget.user.uid,
                            widget.friend.uid,
                            -(_deleteTarget!.amount ?? 0.0),
                          );
                        }
                        await FirestoreService.instance.deleteMessage(_chatId, _deleteTarget!.id);
                      } else {
                        await FirestoreService.instance.deleteMessageForMe(_chatId, _deleteTarget!.id, widget.user.uid);
                      }
                      if (mounted) {
                        setState(() {
                          _showDeleteConfirm = false;
                          _deleteTarget = null;
                        });
                      }
                    } finally {
                      if (mounted) setState(() => _isBusy = false);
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
  }

  List<_ChatItem> _buildGroupedChatItems(List<MessageModel> messages) {
    final List<_ChatItem> items = [];
    String? lastLabel;

    for (final msg in messages) {
      if (msg.createdAt != null) {
        final label = _getDateLabel(msg.createdAt!);
        if (label.isNotEmpty && label != lastLabel) {
          items.add(_ChatItem.date(label));
          lastLabel = label;
        }
      }
      items.add(_ChatItem.message(msg));
    }

    return items;
  }

  String _getDateLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final msgDay = DateTime(d.year, d.month, d.day);

    if (msgDay == today) return 'Today';
    if (msgDay == yesterday) return 'Yesterday';
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  void _showFriendProfileSheet(BuildContext context, bool isDark) async {
    String friendUpi = widget.friend.upi.isNotEmpty
        ? widget.friend.upi
        : (widget.friend.upiIds.where((u) => u.active).firstOrNull?.id ??
            (widget.friend.upiIds.isNotEmpty ? widget.friend.upiIds.first.id : ''));

    try {
      final user = await FirestoreService.instance.getUser(widget.friend.uid);
      if (user != null) {
        final active = user.upiIds.where((u) => u.active).firstOrNull?.id;
        final candidate = (active != null && active.isNotEmpty)
            ? active
            : (user.upi.isNotEmpty ? user.upi : (user.upiIds.isNotEmpty ? user.upiIds.first.id : ''));
        if (candidate.isNotEmpty) {
          friendUpi = candidate;
        }
      }
    } catch (_) {}

    if (!context.mounted) return;

    final upiUri = friendUpi.isNotEmpty
        ? 'upi://pay?pa=${Uri.encodeComponent(friendUpi)}&pn=${Uri.encodeComponent(widget.friend.name)}&cu=INR'
        : '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            MediaQuery.of(ctx).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF33333E) : const Color(0xFFDDDDDF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Friend Profile',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.textDark : AppColors.textLight,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 20, color: isDark ? Colors.white70 : Colors.black54),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (upiUri.isNotEmpty) ...[
                SplitQrView(
                  data: upiUri,
                  size: 210,
                ),
                const SizedBox(height: 18),
              ] else ...[
                UserAvatar(
                  name: widget.friend.name,
                  photo: widget.friend.photo,
                  size: 72,
                ),
                const SizedBox(height: 18),
              ],
              Text(
                widget.friend.name,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.textDark : AppColors.textLight,
                ),
              ),
              if (widget.friend.phone.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  widget.friend.phone,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (friendUpi.isNotEmpty)
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: friendUpi));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('UPI ID copied to clipboard'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F5),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark ? const Color(0xFF32323E) : const Color(0xFFDDDDDF),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SvgPicture.asset(
                          'assets/icons/upi.svg',
                          height: 14,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          friendUpi,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.textDark : AppColors.textLight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.copy_rounded,
                          size: 13,
                          color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1C1C22) : const Color(0xFFF3F3F6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'No UPI ID linked',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, double balance, bool isDark) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(56),
      child: Container(
        color: isDark ? const Color(0xFF0F0F12) : Colors.white,
        child: SafeArea(
          bottom: false,
          child: Container(
            height: 56,
            color: isDark ? Colors.white : const Color(0xFF141416),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back, color: isDark ? Colors.black : Colors.white),
                  onPressed: widget.onBack,
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => _showFriendProfileSheet(context, isDark),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          UserAvatar(
                            name: widget.friend.name,
                            photo: widget.friend.photo,
                            size: 38,
                            showBorder: false,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.friend.name,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.black : Colors.white,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  widget.friend.phone.isNotEmpty
                                      ? widget.friend.phone
                                      : (widget.friend.upi.isNotEmpty ? widget.friend.upi : ''),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark ? const Color(0xFF666666) : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPendingBar(double balance, bool isDark) {
    final iOwe = balance < -0.009;
    final friendOwes = balance > 0.009;
    final isSettled = !iOwe && !friendOwes;
    final owedAmount = balance.abs();

    final Color barBg;
    final Color barTextColor;
    final String barLabel;

    if (isSettled) {
      barBg = isDark ? const Color(0xFF0A2A1A) : const Color(0xFFD4F7E7);
      barTextColor = const Color(0xFF1A7A4A);
      barLabel = 'SETTLED';
    } else if (iOwe) {
      barBg = isDark ? const Color(0xFF2A1A00) : const Color(0xFFFFF4E6);
      barTextColor = const Color(0xFFE67E00);
      barLabel = 'TO PAY';
    } else {
      barBg = isDark ? const Color(0xFF0A2A1A) : const Color(0xFFEAFAF1);
      barTextColor = const Color(0xFF1A7A4A);
      barLabel = 'TO TAKE';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      color: barBg,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            barLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: barTextColor,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '₹${owedAmount.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: barTextColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverSettleNote(
    bool isDark,
    double enteredCashAmt,
    double overSettleExtra,
    double owedAmount,
  ) {
    final orangeHighlight = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    final highlightStyle = TextStyle(
      fontWeight: FontWeight.w700,
      color: orangeHighlight,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2E2210) : const Color(0xFFFFF9E6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF8A6510) : const Color(0xFFFFD166),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('💡', style: TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                ),
                children: [
                  const TextSpan(text: 'Settling '),
                  TextSpan(
                    text: Formatters.currency(enteredCashAmt),
                    style: highlightStyle,
                  ),
                  const TextSpan(text: ' is '),
                  TextSpan(
                    text: Formatters.currency(overSettleExtra),
                    style: highlightStyle,
                  ),
                  const TextSpan(text: ' more than pending ('),
                  TextSpan(
                    text: Formatters.currency(owedAmount),
                    style: highlightStyle,
                  ),
                  TextSpan(text: '). You will now owe ${widget.friend.name} '),
                  TextSpan(
                    text: Formatters.currency(overSettleExtra),
                    style: highlightStyle,
                  ),
                  const TextSpan(text: '.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashModal(double owedAmount) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enteredCashAmt = double.tryParse(_cashAmountController.text.trim()) ?? 0.0;
    final isOverSettle = enteredCashAmt > (owedAmount + 0.009);
    final overSettleExtra = isOverSettle ? (enteredCashAmt - owedAmount) : 0.0;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final rawKeyboard = View.of(context).viewInsets.bottom / View.of(context).devicePixelRatio;
    final isKeyboardOpen = rawKeyboard > 50 || keyboardHeight > 50;

    return Positioned.fill(
      child: GestureDetector(
        onTap: () {
          if (FocusScope.of(context).hasFocus) {
            FocusScope.of(context).unfocus();
          } else {
            setState(() {
              _showCashModal = false;
              _cashSettleError = '';
            });
          }
        },
        child: Container(
          color: Colors.black.withValues(alpha: 0.6),
          alignment: Alignment.center,
          child: AnimatedPadding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: keyboardHeight > 0 ? keyboardHeight : 0,
            ),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: Material(
                color: isDark ? const Color(0xFF141416) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                elevation: 12,
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height - keyboardHeight - 48,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: isDark ? Border.all(color: AppColors.borderDark) : null,
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(
                          child: AppSvgIcon('settlement', size: 36),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Settlement',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Center(
                          child: Text(
                            'How much did ${widget.friend.name} settle with you?',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: isDark ? AppColors.textSubDark : const Color(0xFF888888)),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Center(
                          child: Text(
                            'Pending: ₹${owedAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Smoothly animated "Settle All" button: collapses when over-settling with keyboard open
                        // to keep Cancel & Settle visible above keyboard; smoothly expands down when keyboard closes.
                        ClipRect(
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeInOutCubic,
                            child: (isOverSettle && isKeyboardOpen)
                                ? const SizedBox(width: double.infinity, height: 0)
                                : Padding(
                                    padding: EdgeInsets.only(bottom: isOverSettle ? 10.0 : 0.0),
                                    child: SizedBox(
                                      height: 44,
                                      child: OverflowBox(
                                        minHeight: 44,
                                        maxHeight: 44,
                                        alignment: Alignment.topCenter,
                                        child: ElevatedButton.icon(
                                          icon: const Icon(Icons.check_circle_outline, size: 18),
                                          label: Text(
                                            'Settle All (${Formatters.currency(owedAmount)})',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF27AE60),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          ),
                                          onPressed: () async {
                                            final amt = owedAmount;
                                            if (amt <= 0) return;

                                            setState(() => _showCashModal = false);
                                            _cashAmountController.clear();

                                            await FirestoreService.instance.settlePayment(widget.friend.uid, widget.user.uid, amt);
                                            await FirestoreService.instance.addMessage(_chatId, {
                                              'type': 'payment',
                                              'method': 'cash',
                                              'senderUid': widget.user.uid,
                                              'senderName': widget.user.name,
                                              'confirmedByUid': widget.user.uid,
                                              'confirmedByName': widget.user.name,
                                              'amount': amt,
                                              'text': 'Settled: ${Formatters.currency(amt)}',
                                              'createdAt': DateTime.now(),
                                            });
                                            _scrollToBottom(true);
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        // Smoothly animated over-settle explanation note
                        ClipRect(
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeInOutCubic,
                            child: isOverSettle
                                ? _buildOverSettleNote(isDark, enteredCashAmt, overSettleExtra, owedAmount)
                                : const SizedBox(width: double.infinity, height: 0),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: Divider(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0))),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                'OR CUSTOM AMOUNT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white38 : const Color(0xFF888888),
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            Expanded(child: Divider(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ShakeWidget(
                          key: _cashShakeKey,
                          child: TextField(
                            controller: _cashAmountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => FocusScope.of(context).unfocus(),
                            style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              hintText: 'Enter cash or settle amount',
                              hintStyle: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888888)),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF1E1E24) : AppColors.mutedLight,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: isDark ? Colors.white : Colors.black, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (_cashSettleError.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            _cashSettleError,
                            style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => setState(() {
                                  _showCashModal = false;
                                  _cashSettleError = '';
                                }),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark ? Colors.white70 : Colors.black87,
                                  side: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0)),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('Cancel'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () async {
                                  final amt = double.tryParse(_cashAmountController.text.trim()) ?? 0.0;
                                  if (amt <= 0) {
                                    setState(() => _cashSettleError = 'Please enter a valid amount');
                                    _cashShakeKey.currentState?.shake();
                                    HapticFeedback.vibrate();
                                    return;
                                  }
                                  if (amt > 999999.0) {
                                    setState(() => _cashSettleError = 'Amount cannot exceed ₹9,99,999');
                                    _cashShakeKey.currentState?.shake();
                                    HapticFeedback.vibrate();
                                    return;
                                  }

                                  setState(() {
                                    _showCashModal = false;
                                    _cashSettleError = '';
                                  });
                                  _cashAmountController.clear();

                                  await FirestoreService.instance.settlePayment(widget.friend.uid, widget.user.uid, amt);
                                  await FirestoreService.instance.addMessage(_chatId, {
                                    'type': 'payment',
                                    'method': 'cash',
                                    'senderUid': widget.user.uid,
                                    'senderName': widget.user.name,
                                    'confirmedByUid': widget.user.uid,
                                    'confirmedByName': widget.user.name,
                                    'amount': amt,
                                    'text': 'Settled: ${Formatters.currency(amt)}',
                                    'createdAt': DateTime.now(),
                                  });
                                  _scrollToBottom(true);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isDark ? Colors.white : Colors.black,
                                  foregroundColor: isDark ? Colors.black : Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('Settle', style: TextStyle(fontWeight: FontWeight.bold)),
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
      ),
    );
  }

  Widget _buildSheetAction({
    required String label,
    required VoidCallback onTap,
    bool isDanger = false,
    required bool isDark,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isDanger
            ? (isDark ? const Color(0xFF2A1515) : const Color(0xFFFEE2E2))
            : (isDark ? const Color(0xFF1E1E24) : const Color(0xFFF3F4F6)),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isDanger
                    ? AppColors.negativeRed
                    : (isDark ? Colors.white : const Color(0xFF1A1A2E)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showMessageDeleteSheet(MessageModel msg) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF444444) : const Color(0xFFD0D0D0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            _buildSheetAction(
              label: 'Delete for me',
              isDark: isDark,
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _deleteTarget = msg;
                  _deleteScope = 'me';
                  _showDeleteConfirm = true;
                });
              },
            ),
            if (msg.senderUid == widget.user.uid)
              _buildSheetAction(
                label: 'Delete for everyone',
                isDanger: true,
                isDark: isDark,
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _deleteTarget = msg;
                    _deleteScope = 'all';
                    _showDeleteConfirm = true;
                  });
                },
              ),
            const SizedBox(height: 4),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: () => Navigator.of(ctx).pop(),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF666666),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditSplit(MessageModel msg) async {
    try {
      DocumentSnapshot? splitDoc;
      if (msg.splitDocId != null && msg.splitDocId!.isNotEmpty) {
        final doc = await FirebaseFirestore.instance.collection('splits').doc(msg.splitDocId).get();
        if (doc.exists) splitDoc = doc;
      }
      if (splitDoc == null && msg.splitName != null && msg.splitName!.isNotEmpty) {
        final snap = await FirebaseFirestore.instance
            .collection('splits')
            .where('createdBy', isEqualTo: widget.user.uid)
            .where('splitName', isEqualTo: msg.splitName)
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) splitDoc = snap.docs.first;
      }

      SplitModel? split;
      if (splitDoc != null) {
        split = SplitModel.fromFirestore(splitDoc);
      } else {
        final total = msg.total ?? 0.0;
        final fShare = msg.friendShare ?? msg.myShare ?? (total / 2);
        final cShare = msg.creatorShare ?? (total - fShare);
        split = SplitModel(
          id: msg.splitDocId ?? msg.id,
          createdBy: msg.senderUid,
          createdByName: msg.senderName,
          splitName: msg.splitName ?? 'Split',
          note: msg.note ?? '',
          participants: [widget.user.uid, widget.friend.uid],
          splitDetails: {
            widget.user.uid: cShare,
            widget.friend.uid: fShare,
          },
          total: total,
          splitType: msg.splitType ?? 'equal',
          items: msg.items,
          createdAt: msg.createdAt,
        );
      }

      if (mounted) {
        setState(() {
          _editSplitTarget = split;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load split details.')),
        );
      }
    }
  }

  void _showSplitOptions(MessageModel msg, bool isCreator) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF444444) : const Color(0xFFD0D0D0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (isCreator) ...[
              _buildSheetAction(
                label: 'Edit Split',
                isDark: isDark,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openEditSplit(msg);
                },
              ),
              _buildSheetAction(
                label: 'Delete Split',
                isDanger: true,
                isDark: isDark,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  DocumentSnapshot? splitDoc;
                  if (msg.splitDocId != null && msg.splitDocId!.isNotEmpty) {
                    final doc = await FirebaseFirestore.instance.collection('splits').doc(msg.splitDocId).get();
                    if (doc.exists) splitDoc = doc;
                  }
                  if (splitDoc == null && msg.splitName != null && msg.splitName!.isNotEmpty) {
                    final snap = await FirebaseFirestore.instance
                        .collection('splits')
                        .where('createdBy', isEqualTo: widget.user.uid)
                        .where('splitName', isEqualTo: msg.splitName)
                        .limit(1)
                        .get();
                    if (snap.docs.isNotEmpty) splitDoc = snap.docs.first;
                  }

                  if (splitDoc != null) {
                    await FirestoreService.instance.deleteSplitCascade(
                      split: SplitModel.fromFirestore(splitDoc),
                      creatorUid: widget.user.uid,
                    );
                  } else {
                    final friendShare = msg.friendShare ?? msg.myShare ?? 0.0;
                    if (friendShare > 0) {
                      await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, widget.friend.uid, -friendShare);
                    }
                    await FirestoreService.instance.deleteMessage(_chatId, msg.id);
                  }
                },
              ),
            ] else ...[
              _buildSheetAction(
                label: 'Request to delete split',
                isDark: isDark,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final existingPending = await FirebaseFirestore.instance
                      .collection('chats')
                      .doc(_chatId)
                      .collection('messages')
                      .where('type', isEqualTo: 'deleteRequest')
                      .where('targetMsgId', isEqualTo: msg.id)
                      .where('status', isEqualTo: 'pending')
                      .limit(1)
                      .get();
                  if (existingPending.docs.isNotEmpty) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('A delete request is already pending for this split.')),
                      );
                    }
                    return;
                  }
                  setState(() {
                    _splitDeleteTarget = msg;
                    _showSplitDeleteReasonModal = true;
                  });
                },
              ),
            ],
            _buildSheetAction(
              label: 'Delete for me',
              isDark: isDark,
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _deleteTarget = msg;
                  _deleteScope = 'me';
                  _showDeleteConfirm = true;
                });
              },
            ),
            const SizedBox(height: 4),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: () => Navigator.of(ctx).pop(),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF666666),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMoneyRequestOptions(MessageModel msg, bool isCreator) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF444444) : const Color(0xFFD0D0D0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (isCreator)
              _buildSheetAction(
                label: 'Cancel Request',
                isDanger: true,
                isDark: isDark,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final amt = msg.amount ?? 0.0;
                  await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, widget.friend.uid, -amt);
                  await FirestoreService.instance.deleteMessage(_chatId, msg.id);
                },
              )
            else
              _buildSheetAction(
                label: 'Request to delete request',
                isDark: isDark,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final existingPending = await FirebaseFirestore.instance
                      .collection('chats')
                      .doc(_chatId)
                      .collection('messages')
                      .where('type', isEqualTo: 'deleteRequest')
                      .where('targetMsgId', isEqualTo: msg.id)
                      .where('status', isEqualTo: 'pending')
                      .limit(1)
                      .get();
                  if (existingPending.docs.isNotEmpty) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('A delete request is already pending for this request.')),
                      );
                    }
                    return;
                  }
                  setState(() {
                    _splitDeleteTarget = msg;
                    _showSplitDeleteReasonModal = true;
                  });
                },
              ),
            _buildSheetAction(
              label: 'Delete for me',
              isDark: isDark,
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _deleteTarget = msg;
                  _deleteScope = 'me';
                  _showDeleteConfirm = true;
                });
              },
            ),
            const SizedBox(height: 4),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: () => Navigator.of(ctx).pop(),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF666666),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveDeleteRequest(MessageModel reqMsg) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final targetId = reqMsg.targetMsgId ?? '';
      MessageModel? targetMsg;
      if (targetId.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('chats')
            .doc(_chatId)
            .collection('messages')
            .doc(targetId)
            .get();
        if (doc.exists) {
          targetMsg = MessageModel.fromFirestore(doc);
        }
      }

      final targetType = reqMsg.targetType ?? targetMsg?.type ?? 'split';

      if (targetType == 'split') {
        DocumentSnapshot? splitDoc;
        final splitDocId = targetMsg?.splitDocId ?? reqMsg.splitDocId;
        if (splitDocId != null && splitDocId.isNotEmpty) {
          final doc = await FirebaseFirestore.instance.collection('splits').doc(splitDocId).get();
          if (doc.exists) splitDoc = doc;
        }
        final splitName = targetMsg?.splitName ?? reqMsg.splitName ?? reqMsg.targetLabel;
        if (splitDoc == null && splitName != null && splitName.isNotEmpty) {
          final snap = await FirebaseFirestore.instance
              .collection('splits')
              .where('createdBy', isEqualTo: widget.user.uid)
              .where('splitName', isEqualTo: splitName)
              .limit(1)
              .get();
          if (snap.docs.isNotEmpty) splitDoc = snap.docs.first;
        }

        if (splitDoc != null) {
          await FirestoreService.instance.deleteSplitCascade(
            split: SplitModel.fromFirestore(splitDoc),
            creatorUid: widget.user.uid,
          );
        } else if (targetMsg != null) {
          final friendShare = targetMsg.friendShare ?? targetMsg.myShare ?? 0.0;
          if (friendShare > 0) {
            await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, widget.friend.uid, -friendShare);
          }
          await FirestoreService.instance.deleteMessage(_chatId, targetId);
        } else if (targetId.isNotEmpty) {
          await FirestoreService.instance.deleteMessage(_chatId, targetId);
        }
      } else if (targetType == 'moneyRequest') {
        if (targetMsg != null) {
          final amt = targetMsg.amount ?? 0.0;
          if (amt > 0) {
            await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, widget.friend.uid, -amt);
          }
        }
        if (targetId.isNotEmpty) {
          await FirestoreService.instance.deleteMessage(_chatId, targetId);
        }
      }

      await FirestoreService.instance.addMessage(_chatId, {
        'type': 'deleteRequestDeclined',
        'senderUid': widget.user.uid,
        'senderName': widget.user.name,
        'targetLabel': reqMsg.targetLabel ?? 'item',
        'approved': true,
        'text': '${widget.user.name} approved delete of "${reqMsg.targetLabel ?? 'item'}"',
        'createdAt': DateTime.now(),
      });

      await FirestoreService.instance.updateMessage(_chatId, reqMsg.id, {
        'status': 'approved',
      });
    } catch (e) {
      debugPrint('Error approving delete request: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _declineDeleteRequest(MessageModel reqMsg) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await FirestoreService.instance.addMessage(_chatId, {
        'type': 'deleteRequestDeclined',
        'senderUid': widget.user.uid,
        'senderName': widget.user.name,
        'targetLabel': reqMsg.targetLabel ?? 'item',
        'approved': false,
        'text': '${widget.user.name} declined delete of "${reqMsg.targetLabel ?? 'item'}"',
        'createdAt': DateTime.now(),
      });

      await FirestoreService.instance.updateMessage(_chatId, reqMsg.id, {
        'status': 'declined',
      });
    } catch (e) {
      debugPrint('Error declining delete request: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Widget _buildRequestMoneyModal() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        _requestAmountFocusNode.unfocus();
        setState(() {
          _showRequestModal = false;
          _requestMoneyError = '';
        });
      },
      child: Container(
        color: Colors.black54,
        alignment: Alignment.center,
        child: GestureDetector(
          onTap: () {}, // Intercept taps inside modal so it doesn't dismiss
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141416) : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: isDark ? Border.all(color: AppColors.borderDark) : null,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Request Money',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ShakeWidget(
                    key: _requestShakeKey,
                    child: TextField(
                      controller: _requestAmountController,
                      focusNode: _requestAmountFocusNode,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        prefixText: '₹ ',
                        prefixStyle: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold),
                        hintText: '0.00',
                        hintStyle: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888888)),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF7F8FC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: isDark ? Colors.white : Colors.black, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  if (_requestMoneyError.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _requestMoneyError,
                      style: const TextStyle(
                        color: Color(0xFFEF4444),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: _requestNoteController,
                    style: TextStyle(color: isDark ? Colors.white : Colors.black),
                    decoration: InputDecoration(
                      hintText: 'Note (optional)',
                      hintStyle: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888888)),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF7F8FC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: isDark ? Colors.white : Colors.black, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            _requestAmountFocusNode.unfocus();
                            setState(() {
                              _showRequestModal = false;
                              _requestMoneyError = '';
                            });
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark ? Colors.white70 : Colors.black87,
                            side: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _handleSendMoneyRequest,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark ? Colors.white : Colors.black,
                            foregroundColor: isDark ? Colors.black : Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('Send', style: TextStyle(fontWeight: FontWeight.bold)),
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
    );
  }

  Widget _buildPartialPayModal(double maxAmount) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: isDark ? Border.all(color: AppColors.borderDark) : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Partial Payment',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Max ₹${maxAmount.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppColors.textSubDark : const Color(0xFF888888),
                ),
              ),
              const SizedBox(height: 14),
              ShakeWidget(
                key: _partialPayShakeKey,
                child: TextField(
                  controller: _partialPayController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  autofocus: true,
                  style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold),
                    hintText: 'Enter amount',
                    hintStyle: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888888)),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF7F8FC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isDark ? Colors.white : Colors.black, width: 1.5),
                    ),
                  ),
                ),
              ),
              if (_partialPayError.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _partialPayError,
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        _showPartialModal = false;
                        _partialPayError = '';
                      }),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? Colors.white70 : Colors.black87,
                        side: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        final amt = double.tryParse(_partialPayController.text.trim()) ?? 0.0;
                        if (amt <= 0) {
                          setState(() => _partialPayError = 'Please enter a valid amount');
                          _partialPayShakeKey.currentState?.shake();
                          HapticFeedback.vibrate();
                          return;
                        }
                        if (amt > maxAmount + 0.01) {
                          setState(() => _partialPayError = 'Amount cannot exceed ${Formatters.currency(maxAmount)}');
                          _partialPayShakeKey.currentState?.shake();
                          HapticFeedback.vibrate();
                          return;
                        }
                        if (amt > 999999.0) {
                          setState(() => _partialPayError = 'Amount cannot exceed ₹9,99,999');
                          _partialPayShakeKey.currentState?.shake();
                          HapticFeedback.vibrate();
                          return;
                        }
                        setState(() {
                          _showPartialModal = false;
                          _partialPayError = '';
                        });
                        _partialPayController.clear();
                        _openPaymentSheet(amt);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : Colors.black,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Pay', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildSplitDeleteReasonModal() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: isDark ? Border.all(color: AppColors.borderDark) : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _splitDeleteTarget?.type == 'moneyRequest' ? 'Request to cancel money request' : 'Request to delete split',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black),
              ),
              const SizedBox(height: 6),
              Text(
                _splitDeleteTarget?.type == 'moneyRequest'
                    ? 'Explain to ${widget.friend.name} why this money request should be cancelled:'
                    : 'Explain to the creator why this split should be deleted:',
                style: TextStyle(fontSize: 12, color: isDark ? AppColors.textSubDark : const Color(0xFF888888)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _deleteReasonController,
                maxLines: 2,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration: InputDecoration(
                  hintText: 'Reason (e.g. wrong amount, duplicate)…',
                  hintStyle: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888888)),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF7F8FC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: isDark ? const BorderSide(color: AppColors.borderDark) : BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: isDark ? Colors.white : Colors.black, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _showSplitDeleteReasonModal = false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? Colors.white70 : Colors.black87,
                        side: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isBusy
                          ? null
                          : () async {
                              final reason = _deleteReasonController.text.trim();
                              if (reason.isEmpty || _splitDeleteTarget == null || _isBusy) return;

                              setState(() => _isBusy = true);
                              try {
                                final targetId = _splitDeleteTarget!.id;
                                // Verify no duplicate pending delete request already exists
                                final existingPending = await FirebaseFirestore.instance
                                    .collection('chats')
                                    .doc(_chatId)
                                    .collection('messages')
                                    .where('type', isEqualTo: 'deleteRequest')
                                    .where('targetMsgId', isEqualTo: targetId)
                                    .where('status', isEqualTo: 'pending')
                                    .limit(1)
                                    .get();

                                if (existingPending.docs.isNotEmpty) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('A delete request is already pending for this item.')),
                                    );
                                    setState(() {
                                      _showSplitDeleteReasonModal = false;
                                      _splitDeleteTarget = null;
                                      _deleteReasonController.clear();
                                    });
                                  }
                                  return;
                                }

                                final isMoneyReq = _splitDeleteTarget!.type == 'moneyRequest';
                                await FirestoreService.instance.addMessage(_chatId, {
                                  'type': 'deleteRequest',
                                  'senderUid': widget.user.uid,
                                  'senderName': widget.user.name,
                                  'targetMsgId': targetId,
                                  'targetType': isMoneyReq ? 'moneyRequest' : 'split',
                                  'targetLabel': isMoneyReq
                                      ? '₹${(_splitDeleteTarget!.amount ?? 0).toStringAsFixed(2)} request'
                                      : (_splitDeleteTarget!.splitName ?? 'split'),
                                  if (_splitDeleteTarget!.splitDocId != null)
                                    'splitDocId': _splitDeleteTarget!.splitDocId,
                                  if (_splitDeleteTarget!.splitName != null)
                                    'splitName': _splitDeleteTarget!.splitName,
                                  'reason': reason,
                                  'status': 'pending',
                                  'createdAt': DateTime.now(),
                                });

                                if (mounted) {
                                  setState(() {
                                    _showSplitDeleteReasonModal = false;
                                    _splitDeleteTarget = null;
                                    _deleteReasonController.clear();
                                  });
                                }
                              } catch (e) {
                                debugPrint('Error sending delete request: $e');
                              } finally {
                                if (mounted) setState(() => _isBusy = false);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : Colors.black,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Send', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DelayedSpinner extends StatefulWidget {
  const _DelayedSpinner();

  @override
  State<_DelayedSpinner> createState() => _DelayedSpinnerState();
}

class _DelayedSpinnerState extends State<_DelayedSpinner> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return const Center(child: CircularProgressIndicator());
  }
}
