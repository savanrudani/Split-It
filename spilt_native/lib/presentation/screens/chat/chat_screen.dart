import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/chat_id.dart';
import '../../../core/utils/upi_apps.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/message_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/firestore_service.dart';
import 'widgets/chat_bottom_bar.dart';
import 'widgets/delete_request_card.dart';
import 'widgets/message_bubble.dart';
import 'widgets/money_request_card.dart';
import 'widgets/payment_app_sheet.dart';
import 'widgets/payment_card.dart';
import 'widgets/pending_payment_card.dart';
import 'widgets/split_card.dart';

class ChatScreen extends StatefulWidget {
  final UserModel user;
  final FriendModel friend;
  final VoidCallback onBack;

  const ChatScreen({
    super.key,
    required this.user,
    required this.friend,
    required this.onBack,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  List<UPIAppInfo> _installedApps = [];

  // Dialogs & Modals
  MessageModel? _deleteTarget;
  bool _showDeleteConfirm = false;
  String _deleteScope = 'all'; // 'all' or 'me'

  // Request Money Modal
  final _requestAmountController = TextEditingController();
  final _requestNoteController = TextEditingController();
  bool _showRequestModal = false;

  // Cash Settle Modal
  final _cashAmountController = TextEditingController();
  bool _showCashModal = false;

  // Partial Pay Modal
  final _partialPayController = TextEditingController();
  bool _showPartialModal = false;

  // Delete Request for Split
  MessageModel? _splitDeleteTarget;
  final _deleteReasonController = TextEditingController();
  bool _showSplitDeleteReasonModal = false;

  @override
  void initState() {
    super.initState();
    _loadUPIApps();
    FirestoreService.instance.markChatAsRead(widget.user.uid, widget.friend.uid);
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _requestAmountController.dispose();
    _requestNoteController.dispose();
    _cashAmountController.dispose();
    _partialPayController.dispose();
    _deleteReasonController.dispose();
    super.dispose();
  }

  Future<void> _loadUPIApps() async {
    final apps = await UPIChannel.getInstalledUPIApps();
    if (mounted) setState(() => _installedApps = apps);
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  String get _chatId => getChatId(widget.user.uid, widget.friend.uid);

  // Send normal text message
  Future<void> _handleSendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    _textController.clear();
    await FirestoreService.instance.addMessage(_chatId, {
      'type': 'text',
      'senderUid': widget.user.uid,
      'senderName': widget.user.name,
      'text': text,
      'createdAt': DateTime.now(),
    });
    _scrollToBottom();
  }

  // Open Payment App Sheet
  void _openPaymentSheet(double amount) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PaymentAppSheet(
        friend: widget.friend,
        amount: amount,
        installedApps: _installedApps,
        onPaymentDispatched: ({required double amount, required String friendUid, required String friendName}) async {
          // Send pendingPayment message card
          await FirestoreService.instance.addMessage(_chatId, {
            'type': 'pendingPayment',
            'senderUid': widget.user.uid,
            'senderName': widget.user.name,
            'amount': amount,
            'text': '${widget.user.name} sent ₹${amount.toStringAsFixed(2)} — awaiting confirmation',
            'createdAt': DateTime.now(),
          });
          _scrollToBottom();
        },
      ),
    );
  }

  // Handle Money Request
  Future<void> _handleSendMoneyRequest() async {
    final amt = double.tryParse(_requestAmountController.text.trim()) ?? 0.0;
    if (amt <= 0) return;
    final note = _requestNoteController.text.trim();

    setState(() => _showRequestModal = false);
    _requestAmountController.clear();
    _requestNoteController.clear();

    // Immediately adds to ledger: friend owes me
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
    _scrollToBottom();
  }

  // Handle reminder
  Future<void> _handleRemind(double balance) async {
    await FirestoreService.instance.addMessage(_chatId, {
      'type': 'paymentRequest',
      'senderUid': widget.user.uid,
      'senderName': widget.user.name,
      'amount': balance,
      'upi': widget.user.upi,
      'createdAt': DateTime.now(),
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reminder sent to ${widget.friend.name} 🔔')),
      );
    }
    _scrollToBottom();
  }

  // Confirm payment received
  Future<void> _handlePaymentConfirmed(MessageModel msg) async {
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
  }

  // Dispute payment
  Future<void> _handlePaymentDisputed(MessageModel msg) async {
    final amt = msg.amount ?? 0.0;
    await FirestoreService.instance.updateMessage(_chatId, msg.id, {
      'disputed': true,
      'disputeText': '${widget.user.name} did not receive ₹${amt.toStringAsFixed(2)} — please check your payment app.',
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<Map<String, double>>(
      stream: FirestoreService.instance.ledgerStream(widget.user.uid, [widget.friend.uid]),
      builder: (context, ledgerSnap) {
        final balance = ledgerSnap.data?[widget.friend.uid] ?? 0.0;

        return Scaffold(
          backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
          appBar: _buildAppBar(context, balance),
          body: Stack(
            children: [
              Column(
                children: [
                  // Pending Bar (TO PAY / TO TAKE / SETTLED)
                  _buildPendingBar(balance, isDark),

                  // Messages Stream
                  Expanded(
                    child: StreamBuilder<List<MessageModel>>(
                      stream: FirestoreService.instance.messagesStream(_chatId),
                      builder: (context, msgSnap) {
                        final rawMessages = msgSnap.data ?? [];
                        // Filter out deletedForMe
                        final messages = rawMessages.where((m) => !m.deletedFor.contains(widget.user.uid)).toList();

                        if (msgSnap.connectionState == ConnectionState.waiting && messages.isEmpty) {
                          return const Center(child: CircularProgressIndicator());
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

                        return ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final msg = messages[index];
                            final isMe = msg.senderUid == widget.user.uid;

                            switch (msg.type) {
                              case 'split':
                                return SplitCard(
                                  message: msg,
                                  isMe: isMe,
                                  onLongPress: () => _showSplitOptions(msg, isMe),
                                );
                              case 'pendingPayment':
                                return PendingPaymentCard(
                                  message: msg,
                                  isMe: isMe,
                                  onReceived: () => _handlePaymentConfirmed(msg),
                                  onNotReceived: () => _handlePaymentDisputed(msg),
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );
                              case 'payment':
                                return PaymentCard(
                                  message: msg,
                                  isMe: isMe,
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );
                              case 'moneyRequest':
                                return MoneyRequestCard(
                                  message: msg,
                                  isMe: isMe,
                                  onPay: (amt) => _openPaymentSheet(amt),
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
                              default:
                                return MessageBubble(
                                  message: msg,
                                  isMe: isMe,
                                  onLongPress: () => _showMessageDeleteSheet(msg),
                                );
                            }
                          },
                        );
                      },
                    ),
                  ),

                  // Bottom Action Bar
                  ChatBottomBar(
                    textController: _textController,
                    balance: balance,
                    onPayTap: () => _openPaymentSheet(balance.abs()),
                    onRemindTap: () => _handleRemind(balance),
                    onRequestTap: () => setState(() => _showRequestModal = true),
                    onPartialPayTap: () => setState(() => _showPartialModal = true),
                    onSend: _handleSendMessage,
                  ),
                ],
              ),

              // Request Money Modal
              if (_showRequestModal) _buildRequestMoneyModal(),

              // Cash Settle Modal
              if (_showCashModal) _buildCashModal(balance.abs()),

              // Partial Pay Modal
              if (_showPartialModal) _buildPartialPayModal(),

              // Reason modal for split delete request
              if (_showSplitDeleteReasonModal) _buildSplitDeleteReasonModal(),

              // Delete confirmation dialog
              if (_showDeleteConfirm && _deleteTarget != null)
                ConfirmDialog(
                  iconEmoji: '🗑️',
                  title: _deleteScope == 'all' ? 'Delete for everyone?' : 'Delete for me?',
                  subtitle: 'This action cannot be undone.',
                  cancelText: 'Cancel',
                  confirmText: 'Delete',
                  isDanger: true,
                  onCancel: () => setState(() => _showDeleteConfirm = false),
                  onConfirm: () async {
                    if (_deleteScope == 'all') {
                      await FirestoreService.instance.deleteMessage(_chatId, _deleteTarget!.id);
                    } else {
                      await FirestoreService.instance.deleteMessageForMe(_chatId, _deleteTarget!.id, widget.user.uid);
                    }
                    setState(() {
                      _showDeleteConfirm = false;
                      _deleteTarget = null;
                    });
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, double balance) {
    final friendOwes = balance > 0.009;

    return AppBar(
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.primaryGradient,
        ),
      ),
      iconTheme: const IconThemeData(color: Colors.white),
      elevation: 2,
      shadowColor: const Color(0xFF667EEA).withValues(alpha: 0.3),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.white),
        onPressed: widget.onBack,
      ),
      titleSpacing: 0,
      title: Row(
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.friend.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  widget.friend.phone.isNotEmpty
                      ? widget.friend.phone
                      : (widget.friend.upi.isNotEmpty ? widget.friend.upi : ''),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFE0E0FF),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (friendOwes)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    _cashAmountController.clear();
                    setState(() => _showCashModal = true);
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                    ),
                    child: const Text(
                      '💵 Cash',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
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

  Widget _buildCashModal(double owedAmount) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned.fill(
      child: GestureDetector(
        onTap: () => setState(() => _showCashModal = false),
        child: Container(
          color: Colors.black.withValues(alpha: 0.6),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: GestureDetector(
            onTap: () {},
            child: Material(
              color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              elevation: 12,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Text('💵', style: TextStyle(fontSize: 36))),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        'Cash Settlement',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(
                        'How much did ${widget.friend.name} pay you in cash?',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF888888)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: Text(
                        'Pending: ₹${owedAmount.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF667EEA)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _cashAmountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'Max ₹${owedAmount.toStringAsFixed(2)}',
                        filled: true,
                        fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _showCashModal = false),
                            style: OutlinedButton.styleFrom(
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
                              if (amt <= 0) return;

                              setState(() => _showCashModal = false);
                              _cashAmountController.clear();

                              await FirestoreService.instance.settlePayment(widget.friend.uid, widget.user.uid, amt);
                              await FirestoreService.instance.addMessage(_chatId, {
                                'type': 'payment',
                                'method': 'cash',
                                'senderUid': widget.friend.uid,
                                'senderName': widget.friend.name,
                                'confirmedByUid': widget.user.uid,
                                'confirmedByName': widget.user.name,
                                'amount': amt,
                                'text': 'Cash settled: ₹${amt.toStringAsFixed(2)}',
                                'createdAt': DateTime.now(),
                              });
                              _scrollToBottom();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.gradientStart,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Settle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
    );
  }

  void _showMessageDeleteSheet(MessageModel msg) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Text('🙈', style: TextStyle(fontSize: 20)),
              title: const Text('Delete for me'),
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
              ListTile(
                leading: const Text('🗑️', style: TextStyle(fontSize: 20)),
                title: const Text('Delete for everyone', style: TextStyle(color: AppColors.negativeRed)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _deleteTarget = msg;
                    _deleteScope = 'all';
                    _showDeleteConfirm = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showSplitOptions(MessageModel msg, bool isCreator) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCreator) ...[
              ListTile(
                leading: const Text('🗑️', style: TextStyle(fontSize: 20)),
                title: const Text('Delete Split', style: TextStyle(color: AppColors.negativeRed)),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final friendShare = msg.friendShare ?? msg.myShare ?? 0.0;
                  if (friendShare > 0) {
                    await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, widget.friend.uid, -friendShare);
                  }
                  await FirestoreService.instance.deleteMessage(_chatId, msg.id);
                },
              ),
            ] else ...[
              ListTile(
                leading: const Text('🙋', style: TextStyle(fontSize: 20)),
                title: const Text('Request to delete split'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _splitDeleteTarget = msg;
                    _showSplitDeleteReasonModal = true;
                  });
                },
              ),
            ],
            ListTile(
              leading: const Text('🙈', style: TextStyle(fontSize: 20)),
              title: const Text('Delete for me'),
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _deleteTarget = msg;
                  _deleteScope = 'me';
                  _showDeleteConfirm = true;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showMoneyRequestOptions(MessageModel msg, bool isCreator) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCreator)
              ListTile(
                leading: const Text('🗑️', style: TextStyle(fontSize: 20)),
                title: const Text('Cancel Request', style: TextStyle(color: AppColors.negativeRed)),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final amt = msg.amount ?? 0.0;
                  await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, widget.friend.uid, -amt);
                  await FirestoreService.instance.deleteMessage(_chatId, msg.id);
                },
              ),
            ListTile(
              leading: const Text('🙈', style: TextStyle(fontSize: 20)),
              title: const Text('Delete for me'),
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _deleteTarget = msg;
                  _deleteScope = 'me';
                  _showDeleteConfirm = true;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveDeleteRequest(MessageModel msg) async {
    // Creator approves friend's delete request
    await FirestoreService.instance.deleteMessage(_chatId, msg.targetMsgId ?? '');
    await FirestoreService.instance.updateMessage(_chatId, msg.id, {
      'status': 'approved',
    });
  }

  Future<void> _declineDeleteRequest(MessageModel msg) async {
    await FirestoreService.instance.updateMessage(_chatId, msg.id, {
      'status': 'declined',
    });
  }

  Widget _buildRequestMoneyModal() {
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Request Money', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              TextField(
                controller: _requestAmountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: '0.00',
                  filled: true,
                  fillColor: const Color(0xFFF7F8FC),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _requestNoteController,
                decoration: InputDecoration(
                  hintText: 'Note (optional)',
                  filled: true,
                  fillColor: const Color(0xFFF7F8FC),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _showRequestModal = false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _handleSendMoneyRequest,
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.gradientStart),
                      child: const Text('Send', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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

  Widget _buildPartialPayModal() {
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Partial Payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              TextField(
                controller: _partialPayController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: 'Amount',
                  filled: true,
                  fillColor: const Color(0xFFF7F8FC),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _showPartialModal = false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        final amt = double.tryParse(_partialPayController.text.trim()) ?? 0.0;
                        if (amt > 0) {
                          setState(() => _showPartialModal = false);
                          _partialPayController.clear();
                          _openPaymentSheet(amt);
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.gradientStart),
                      child: const Text('Pay', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Request to delete split', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('Explain to the creator why this split should be deleted:', style: TextStyle(fontSize: 12, color: Color(0xFF888888))),
              const SizedBox(height: 14),
              TextField(
                controller: _deleteReasonController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Reason (e.g. wrong amount, duplicate)…',
                  filled: true,
                  fillColor: const Color(0xFFF7F8FC),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _showSplitDeleteReasonModal = false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        final reason = _deleteReasonController.text.trim();
                        if (reason.isNotEmpty && _splitDeleteTarget != null) {
                          await FirestoreService.instance.addMessage(_chatId, {
                            'type': 'deleteRequest',
                            'senderUid': widget.user.uid,
                            'senderName': widget.user.name,
                            'targetMsgId': _splitDeleteTarget!.id,
                            'targetType': 'split',
                            'targetLabel': _splitDeleteTarget!.splitName ?? 'split',
                            'reason': reason,
                            'status': 'pending',
                            'createdAt': DateTime.now(),
                          });
                          setState(() {
                            _showSplitDeleteReasonModal = false;
                            _splitDeleteTarget = null;
                            _deleteReasonController.clear();
                          });
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.gradientStart),
                      child: const Text('Send', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
