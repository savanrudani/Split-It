import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/month_year_nav.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/split_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/firestore_service.dart';
import '../split/split_modal.dart';

class SplitsTabScreen extends StatefulWidget {
  final UserModel user;
  final List<FriendModel> friends;
  final bool isActive;

  const SplitsTabScreen({
    super.key,
    required this.user,
    required this.friends,
    this.isActive = true,
  });

  @override
  State<SplitsTabScreen> createState() => _SplitsTabScreenState();
}

class _SplitsTabScreenState extends State<SplitsTabScreen> {
  late int _selMonth;
  late int _selYear;
  SplitModel? _deleteTarget;
  SplitModel? _editTarget;
  String? _activeMenuSplitId;
  bool _isDeleting = false;
  late Stream<List<SplitModel>> _splitsStream;

  void _updateSplitsStream() {
    _splitsStream = FirestoreService.instance.mySplitsStream(widget.user.uid, _selMonth, _selYear);
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selMonth = now.month - 1; // 0-based month (0 = Jan)
    _selYear = now.year;
    _updateSplitsStream();
  }

  @override
  void didUpdateWidget(covariant SplitsTabScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      if (_activeMenuSplitId != null) {
        setState(() => _activeMenuSplitId = null);
      }
    }
    if (oldWidget.user.uid != widget.user.uid) {
      _updateSplitsStream();
    }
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
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (_activeMenuSplitId != null) {
                setState(() => _activeMenuSplitId = null);
              }
            },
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
                    onMonthChanged: (m) => setState(() {
                      _selMonth = m;
                      _updateSplitsStream();
                    }),
                    onYearChanged: (y) => setState(() {
                      _selYear = y;
                      _updateSplitsStream();
                    }),
                  ),
                ],
              ),
            ),

            // Splits List
            Expanded(
              child: StreamBuilder<List<SplitModel>>(
                stream: _splitsStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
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
                    key: const PageStorageKey('splits_list_view'),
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
                          color: isDark ? AppColors.cardDark : AppColors.cardLight,
                          borderRadius: BorderRadius.circular(18),
                          border: const Border(
                            left: BorderSide(color: AppColors.brandRed, width: 4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: InkWell(
                          onTap: () {
                            if (_activeMenuSplitId != null) {
                              setState(() => _activeMenuSplitId = null);
                            }
                          },
                          onLongPress: () {
                            setState(() {
                              _activeMenuSplitId = (_activeMenuSplitId == split.id) ? null : split.id;
                            });
                          },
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
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white : AppColors.textLight,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),

                              // Creator info
                              Text(
                                'by ${split.createdByName}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white70 : AppColors.textSubLight,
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
                                        color: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isDark ? AppColors.borderDark : AppColors.borderLight,
                                          width: 2,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '+${split.participants.length - 5}',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? Colors.white : AppColors.textLight,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),

                              // Extended in-card action menu on long press (matches old app)
                              if (_activeMenuSplitId == split.id) ...[
                                const SizedBox(height: 12),
                                Divider(height: 1, color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFF0F0F8)),
                                const SizedBox(height: 10),
                                if (isCreator)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: InkWell(
                                          onTap: () {
                                            setState(() {
                                              _editTarget = split;
                                              _activeMenuSplitId = null;
                                            });
                                          },
                                          borderRadius: BorderRadius.circular(10),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(vertical: 9),
                                            decoration: BoxDecoration(
                                              color: isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F5),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                const AppSvgIcon('edit', size: 14),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Edit',
                                                  style: TextStyle(
                                                    color: isDark ? Colors.white : Colors.black,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: InkWell(
                                          onTap: () {
                                            setState(() {
                                              _deleteTarget = split;
                                              _activeMenuSplitId = null;
                                            });
                                          },
                                          borderRadius: BorderRadius.circular(10),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(vertical: 9),
                                            decoration: BoxDecoration(
                                              color: isDark ? const Color(0xFF2A1515) : const Color(0xFFFEE2E2),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                const AppSvgIcon('delete_on_red', size: 14),
                                                const SizedBox(width: 6),
                                                const Text(
                                                  'Delete',
                                                  style: TextStyle(
                                                    color: AppColors.negativeRed,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    child: Center(
                                      child: Text(
                                        'Only the creator can edit or delete',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: isDark ? const Color(0xFF8888AA) : const Color(0xFF999999),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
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
                  iconWidget: const AppSvgIcon('delete_on_red', size: 40),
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
                      await FirestoreService.instance.deleteSplitCascade(
                        split: target,
                        creatorUid: widget.user.uid,
                      );
                      if (mounted) setState(() => _deleteTarget = null);
                    } finally {
                      if (mounted) setState(() => _isDeleting = false);
                    }
                  },
                ),

              // Edit Split Modal (pre-populated)
              if (_editTarget != null)
                SplitModal(
                  user: widget.user,
                  friends: widget.friends,
                  isEdit: true,
                  initialSplit: _editTarget,
                  onClose: () => setState(() => _editTarget = null),
                ),
            ],
          ),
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
