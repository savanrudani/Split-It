import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/month_year_nav.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/split_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/firestore_service.dart';

class SplitsTabScreen extends StatefulWidget {
  final UserModel user;
  final List<FriendModel> friends;

  const SplitsTabScreen({
    super.key,
    required this.user,
    required this.friends,
  });

  @override
  State<SplitsTabScreen> createState() => _SplitsTabScreenState();
}

class _SplitsTabScreenState extends State<SplitsTabScreen> {
  late int _selMonth;
  late int _selYear;
  SplitModel? _deleteTarget;
  String? _activeMenuSplitId;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selMonth = now.month - 1; // 0-based month (0 = Jan)
    _selYear = now.year;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF7F8FC),
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // Header + Month/Year Nav
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Splits',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.textDark : const Color(0xFF1A1A2E),
                    ),
                  ),
                  const SizedBox(height: 12),
                  MonthYearNav(
                    month: _selMonth,
                    year: _selYear,
                    onMonthChanged: (m) => setState(() => _selMonth = m),
                    onYearChanged: (y) => setState(() => _selYear = y),
                  ),
                ],
              ),
            ),

            // Splits List
            Expanded(
              child: StreamBuilder<List<SplitModel>>(
                stream: FirestoreService.instance.mySplitsStream(widget.user.uid, _selMonth, _selYear),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final splits = snapshot.data ?? [];
                  if (splits.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('🧾', style: TextStyle(fontSize: 48)),
                          const SizedBox(height: 10),
                          Text(
                            'No splits in ${kMonthsFull[_selMonth]} $_selYear.',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFFBBBBBB),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 100),
                    itemCount: splits.length,
                    itemBuilder: (context, index) {
                      final split = splits[index];
                      final isCreator = split.createdBy == widget.user.uid;
                      final myShare = split.splitDetails[widget.user.uid] ??
                          split.splitDetails['me'] ??
                          0.0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: const Border(
                            left: BorderSide(color: Color(0xFF667EEA), width: 4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            InkWell(
                              onLongPress: isCreator
                                  ? () => setState(() => _activeMenuSplitId = split.id)
                                  : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header: Split Name + Total
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      split.splitName,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '₹${split.total.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF667EEA),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),

                              // Creator info
                              Text(
                                'by ${split.createdByName}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFA78BFA),
                                ),
                              ),
                              const SizedBox(height: 2),

                              // Date
                              if (split.createdAt != null)
                                Text(
                                  Formatters.formatDate(split.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFFAAAAAA),
                                  ),
                                ),
                              const SizedBox(height: 6),

                              // My Share & Split type
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'My share: ₹${myShare.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? const Color(0xFFCCCCCC) : const Color(0xFF444444),
                                    ),
                                  ),
                                  if (split.splitType.isNotEmpty)
                                    Text(
                                      split.splitType,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF888888),
                                      ),
                                    ),
                                ],
                              ),

                              if (split.note.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '📌 ${split.note}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF666666),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),

                              // Participant Avatars
                              Row(
                                children: [
                                  for (int i = 0; i < split.participants.take(5).length; i++) ...[
                                    Align(
                                      widthFactor: 0.7,
                                      child: _buildParticipantAvatar(split.participants[i]),
                                    ),
                                  ],
                                  if (split.participants.length > 5) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8ECFF),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '+${split.participants.length - 5}',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF667EEA),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (isCreator && _activeMenuSplitId == split.id)
                              Positioned(
                                top: 4,
                                right: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF2E2E50) : const Color(0xFF1A1A2E),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2))],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () {
                                          setState(() {
                                            _deleteTarget = split;
                                            _activeMenuSplitId = null;
                                          });
                                        },
                                        icon: const Text('🗑️', style: TextStyle(fontSize: 13)),
                                        label: const Text('Delete', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close, size: 14, color: Colors.white70),
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () => setState(() => _activeMenuSplitId = null),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
                ],
              ),

              // Delete Split Confirmation Dialog (Centered in Stack, NEVER full-screen bottomSheet)
              if (_deleteTarget != null)
                ConfirmDialog(
                  iconEmoji: '🗑️',
                  title: 'Delete "${_deleteTarget!.splitName}"?',
                  subtitle: 'This will reverse the ledger amounts for all participants.',
                  cancelText: 'Cancel',
                  confirmText: 'Delete',
                  isDanger: true,
                  isLoading: _isDeleting,
                  onCancel: () => setState(() => _deleteTarget = null),
                  onConfirm: () async {
                    if (_isDeleting) return;
                    setState(() => _isDeleting = true);
                    try {
                      final target = _deleteTarget!;
                      // Reverse ledger for each friend
                      for (final entry in target.splitDetails.entries) {
                        if (entry.key != widget.user.uid && entry.key != 'me') {
                          await FirestoreService.instance.updateLedgerAfterSplit(
                            widget.user.uid,
                            entry.key,
                            -entry.value,
                          );
                        }
                      }
                      // Delete document
                      await FirestoreService.instance.deleteSplitDoc(target.id);
                      if (mounted) setState(() => _deleteTarget = null);
                    } finally {
                      if (mounted) setState(() => _isDeleting = false);
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildParticipantAvatar(String uid) {
    if (uid == widget.user.uid || uid == 'me') {
      return UserAvatar(name: 'You', photo: widget.user.photo, size: 24);
    }
    final friend = widget.friends.where((f) => f.uid == uid).firstOrNull;
    return UserAvatar(
      name: friend?.name ?? 'User',
      photo: friend?.photo,
      size: 24,
    );
  }
}
