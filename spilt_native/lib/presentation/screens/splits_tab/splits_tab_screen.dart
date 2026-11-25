import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/upi_apps.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/fluid_split_painter.dart';
import '../../../core/widgets/month_year_nav.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/split_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/contacts_service.dart';
import '../../../data/services/firestore_service.dart';
import '../split/split_modal.dart';

class SplitsTabScreen extends StatefulWidget {
  final UserModel user;
  final List<FriendModel> friends;
  final bool isActive;
  final void Function(SplitModel)? onEditSplit;

  const SplitsTabScreen({
    super.key,
    required this.user,
    required this.friends,
    this.isActive = true,
    this.onEditSplit,
  });

  @override
  State<SplitsTabScreen> createState() => _SplitsTabScreenState();
}

class _SplitsTabScreenState extends State<SplitsTabScreen> with SingleTickerProviderStateMixin {
  late int _selMonth;
  late int _selYear;
  SplitModel? _deleteTarget;
  SplitModel? _editTarget;
  bool _isDeleting = false;
  late Stream<List<SplitModel>> _splitsStream;

  // Multi-selection map preserving selections across months
  final Map<String, SplitModel> _selectedSplits = {};
  late AnimationController _splitController;
  late Animation<double> _splitAnim;

  // Cache for participant profiles loaded from Firestore
  static final Map<String, UserModel> _cachedProfiles = {};
  static final Set<String> _fetchingProfiles = {};

  ({String name, String? photo}) _resolveParticipantInfo(String rawUid) {
    final uid = (rawUid == 'me') ? widget.user.uid : rawUid;
    if (uid == widget.user.uid) {
      return (name: 'You', photo: widget.user.photo);
    }
    // 1. Direct match in widget.friends
    for (final f in widget.friends) {
      if (f.uid == uid) {
        return (name: f.name, photo: f.photo.isNotEmpty ? f.photo : null);
      }
    }
    // 2. Normalized phone match in widget.friends
    final cleanUid = Formatters.normalizePhone(uid);
    if (cleanUid.length >= 10) {
      for (final f in widget.friends) {
        final cleanFPhone = Formatters.normalizePhone(f.phone);
        if (cleanFPhone.isNotEmpty && (cleanFPhone.endsWith(cleanUid) || cleanUid.endsWith(cleanFPhone))) {
          return (name: f.name, photo: f.photo.isNotEmpty ? f.photo : null);
        }
      }
    }
    // 3. Match from cached Firestore profiles (real registered SplitIt username)
    final cached = _cachedProfiles[uid];
    if (cached != null) {
      final realName = cached.name.trim();
      if (realName.isNotEmpty) {
        return (name: realName, photo: cached.photo.isNotEmpty ? cached.photo : null);
      }
    }
    // 4. Match from ContactsService matched users (using registered user.name, NOT local address book name)
    final contactMatch = ContactsService.instance.getContactByUid(uid) ??
        (cleanUid.length >= 10 ? ContactsService.instance.getContactByPhone(cleanUid) : null);
    if (contactMatch != null) {
      final realName = contactMatch.user.name.trim();
      if (realName.isNotEmpty) {
        return (name: realName, photo: contactMatch.user.photo.isNotEmpty ? contactMatch.user.photo : null);
      }
    }
    // 5. Trigger background fetch if not already in progress
    if (!_fetchingProfiles.contains(uid)) {
      _fetchingProfiles.add(uid);
      FirestoreService.instance.getUser(uid).then((profile) {
        _fetchingProfiles.remove(uid);
        if (profile != null) {
          _cachedProfiles[uid] = profile;
          if (mounted) setState(() {});
        }
      });
    }
    return (name: 'User', photo: null);
  }

  void _prefetchProfilesForSplits(List<SplitModel> splits) {
    for (final s in splits) {
      for (final p in s.participants) {
        _resolveParticipantInfo(p);
      }
      _resolveParticipantInfo(s.createdBy);
    }
  }

  // Guidance tooltip state when tapping idle pill
  bool _showIdleTooltip = false;
  Timer? _tooltipTimer;

  void _showIdleGuidanceTooltip() {
    _tooltipTimer?.cancel();
    setState(() => _showIdleTooltip = true);
    _tooltipTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _showIdleTooltip = false);
    });
  }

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

    _splitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
      reverseDuration: const Duration(milliseconds: 300),
    );
    _splitAnim = CurvedAnimation(
      parent: _splitController,
      curve: Curves.linear,
      reverseCurve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant SplitsTabScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      if (_selectedSplits.isNotEmpty || _splitController.value > 0) {
        setState(() {
          _selectedSplits.clear();
          if (_showIdleTooltip) {
            _tooltipTimer?.cancel();
            _showIdleTooltip = false;
          }
        });
        _splitController.reset();
      }
    }
    if (oldWidget.user.uid != widget.user.uid) {
      _updateSplitsStream();
    }
  }

  @override
  void dispose() {
    _tooltipTimer?.cancel();
    _splitController.dispose();
    super.dispose();
  }

  void _toggleSplitSelection(SplitModel split) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_showIdleTooltip) {
        _tooltipTimer?.cancel();
        _showIdleTooltip = false;
      }
      if (_selectedSplits.containsKey(split.id)) {
        _selectedSplits.remove(split.id);
        if (_selectedSplits.isEmpty) {
          if (_splitController.value > 0) {
            _splitController.reverse();
          } else {
            _splitController.reset();
          }
        } else if (_selectedSplits.length == 1) {
          final remaining = _selectedSplits.values.first;
          if (remaining.createdBy == widget.user.uid) {
            _splitController.forward();
          } else {
            if (_splitController.value > 0) {
              _splitController.reverse();
            } else {
              _splitController.reset();
            }
          }
        } else {
          // 2+ splits remain: smoothly reverse if open, else reset
          if (_splitController.value > 0) {
            _splitController.reverse();
          } else {
            _splitController.reset();
          }
        }
      } else {
        _selectedSplits[split.id] = split;
        if (_selectedSplits.length == 1) {
          if (split.createdBy == widget.user.uid) {
            _splitController.forward(from: 0.0);
          } else {
            if (_splitController.value > 0) {
              _splitController.reverse();
            } else {
              _splitController.reset();
            }
          }
        } else {
          // 2+ splits selected: smoothly snap the two halves back together into the TOTAL pill
          if (_splitController.value > 0) {
            _splitController.reverse();
          } else {
            _splitController.reset();
          }
        }
      }
    });
  }

  void _deselectAll() {
    if (_selectedSplits.isNotEmpty) {
      final wasSingleCreatorSplit = _selectedSplits.length == 1 &&
          _selectedSplits.values.first.createdBy == widget.user.uid;
      setState(() {
        _selectedSplits.clear();
        if (_showIdleTooltip) {
          _tooltipTimer?.cancel();
          _showIdleTooltip = false;
        }
      });
      if (wasSingleCreatorSplit && _splitController.value > 0) {
        _splitController.reverse();
      } else {
        _splitController.reset();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final padding = MediaQuery.of(context).padding;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF7F8FC),
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  // Header area: Tapping near camera / "My Splits" title will deselect
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _deselectAll,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'My Splits',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.textDark : const Color(0xFF1A1A2E),
                                ),
                              ),
                              if (_selectedSplits.isNotEmpty)
                                InkWell(
                                  onTap: _deselectAll,
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF2C2C34) : const Color(0xFFE5E5EB),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isDark ? const Color(0xFF4A4A58) : const Color(0xFFCDCDD8),
                                        width: 1.2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.close_rounded,
                                          size: 14,
                                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Clear all',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Month/Year Nav (Wrapped in opaque GestureDetector to prevent taps from bubbling to deselect)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {}, // Blocks tap propagation to header deselect
                            child: MonthYearNav(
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
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Splits List (Scrolling or tapping gaps between splits will NEVER deselect)
                  Expanded(
                    child: StreamBuilder<List<SplitModel>>(
                      stream: _splitsStream,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        final splits = snapshot.data ?? [];
                        if (splits.isNotEmpty) {
                          _prefetchProfilesForSplits(splits);
                        }
                        if (splits.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const AppSvgIcon('receipt', size: 56),
                                const SizedBox(height: 12),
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
                          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 130),
                          itemCount: splits.length,
                          itemBuilder: (context, index) {
                            final split = splits[index];
                            final isSelected = _selectedSplits.containsKey(split.id);
                            final myShare = split.splitDetails[widget.user.uid] ??
                                split.splitDetails['me'] ??
                                0.0;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? (isDark ? const Color(0xFF261517) : const Color(0xFFFFF1F1))
                                    : (isDark ? AppColors.cardDark : AppColors.cardLight),
                                borderRadius: BorderRadius.circular(18),
                                border: isSelected
                                    ? Border.all(color: AppColors.brandRed, width: 1.5)
                                    : const Border(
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
                                borderRadius: BorderRadius.circular(18),
                                onTap: () {
                                  if (_selectedSplits.isNotEmpty) {
                                    _toggleSplitSelection(split);
                                  }
                                },
                                onLongPress: () {
                                  HapticFeedback.mediumImpact();
                                  _toggleSplitSelection(split);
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

                                    // Participant Avatars & Identifier Dot
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        // Avatars (Left)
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

                                        // Identifier Dot at bottom right corner
                                        if (split.identifierColor.isNotEmpty)
                                          _buildIdentifierDot(split.identifierColor, isDark),
                                      ],
                                    ),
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

              // Guidance Tooltip positioned directly above the floating button
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                left: 20,
                right: 20,
                bottom: (padding.bottom > 0 ? padding.bottom + 6 : 10) + 64 + 8 + 54,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: _showIdleTooltip ? 1.0 : 0.0,
                  child: IgnorePointer(
                    ignoring: !_showIdleTooltip,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF222228) : const Color(0xFF1E1E24),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? const Color(0xFF383844) : Colors.black26,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('💡', style: TextStyle(fontSize: 14)),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Long press to edit/delete, or select multiple for total',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Dynamic Floating Action Button
              Positioned(
                left: 0,
                right: 0,
                bottom: (padding.bottom > 0 ? padding.bottom + 6 : 10) + 64 + 8,
                child: Center(
                  child: _buildFloatingButton(context, isDark),
                ),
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
                      await FirestoreService.instance.deleteSplitCascade(
                        split: target,
                        creatorUid: widget.user.uid,
                      );
                      if (mounted) {
                        setState(() {
                          _selectedSplits.remove(target.id);
                          _deleteTarget = null;
                          if (_selectedSplits.isEmpty) {
                            if (_splitController.value > 0) {
                              _splitController.reverse();
                            } else {
                              _splitController.reset();
                            }
                          }
                        });
                      }
                    } finally {
                      if (mounted) setState(() => _isDeleting = false);
                    }
                  },
                ),

              // Edit Split Modal fallback (if onEditSplit not provided)
              if (_editTarget != null)
                SplitModal(
                  user: widget.user,
                  friends: widget.friends,
                  isEdit: true,
                  initialSplit: _editTarget,
                  onClose: () => setState(() {
                    _editTarget = null;
                    _selectedSplits.clear();
                    if (_splitController.value > 0) {
                      _splitController.reverse();
                    } else {
                      _splitController.reset();
                    }
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingButton(BuildContext context, bool isDark) {
    final count = _selectedSplits.length;
    final isSingleCreator = count == 1 && _selectedSplits.values.first.createdBy == widget.user.uid;
    final isSingleNonCreator = count == 1 && _selectedSplits.values.first.createdBy != widget.user.uid;
    final isMultiSelect = count >= 2;

    // AnimatedBuilder listens to _splitAnim so every frame during split or reverse-snap rebuilds smoothly
    return AnimatedBuilder(
      animation: _splitAnim,
      builder: (context, _) {
        final t = _splitAnim.value;
        final isSplittingOrSnapping = t > 0.01;

        // If 1 creator split is active OR the button is currently in mid-split/mid-snap (t > 0.01):
        if (isSingleCreator || isSplittingOrSnapping) {
          const currentHeight = 44.0;
          final leftColor = isDark ? Colors.white : Colors.black;
          const rightColor = AppColors.brandRed;

          double currentWidth;
          double currentGap = 0.0;
          double pillW = 120.0;

          if (t < 0.60) {
            final stretchT = (t / 0.60).clamp(0.0, 1.0);
            final stretchFactor = pow(stretchT, 1.35).toDouble();
            final baseW = isMultiSelect ? 160.0 : 172.0;
            currentWidth = baseW + (264.0 - baseW) * stretchFactor;
            pillW = currentWidth / 2;
            currentGap = 0.0;
          } else {
            final snapT = ((t - 0.60) / 0.40).clamp(0.0, 1.0);
            const damping = 5.2;
            const freq = 11.5;
            final settleT = 1.0 - exp(-damping * snapT) * cos(freq * snapT);
            final bouncePulse = sin(snapT * pi) * exp(-4.2 * snapT);

            currentGap = 12.0 * settleT + 22.0 * bouncePulse;
            pillW = 120.0 + 5.0 * (1.0 - settleT);
            currentWidth = pillW * 2 + currentGap;
          }

          // When t < 0.40 and multi-select is active, smoothly display TOTAL with count badge as they snap together
          final showMultiTotalInSnap = isMultiSelect && t < 0.40;

          return SizedBox(
            width: currentWidth,
            height: currentHeight,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: FluidSplitPainter(
                      progress: t,
                      isDark: isDark,
                      leftColor: leftColor,
                      rightColor: rightColor,
                      pillWidth: pillW,
                      gap: currentGap,
                    ),
                  ),
                ),

                if (!showMultiTotalInSnap)
                  // Content: Two Pills (EDIT & DELETE)
                  Row(
                    children: [
                      SizedBox(
                        width: pillW,
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AppSvgIcon('edit', size: 15, forceDark: !isDark),
                              const SizedBox(width: 5),
                              Text(
                                'EDIT',
                                style: TextStyle(
                                  color: isDark ? Colors.black : Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: currentGap),
                      SizedBox(
                        width: pillW,
                        child: const Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('🗑️', style: TextStyle(fontSize: 14)),
                              SizedBox(width: 5),
                              Text(
                                'DELETE',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  // Snapping into TOTAL pill
                  SizedBox(
                    width: currentWidth,
                    height: currentHeight,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 44,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: Text(
                              'TOTAL',
                              style: TextStyle(
                                color: isDark ? Colors.black : Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 5,
                          top: 5,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark ? const Color(0xFF18181B) : Colors.white,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '$count',
                              style: TextStyle(
                                color: isDark ? Colors.white : Colors.black,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Hit region for 1 creator split
                if (isSingleCreator)
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTapUp: (details) {
                          final isLeft = details.localPosition.dx < (currentWidth / 2);
                          HapticFeedback.mediumImpact();
                          if (_selectedSplits.isNotEmpty) {
                            final selected = _selectedSplits.values.first;
                            if (isLeft) {
                              if (widget.onEditSplit != null) {
                                setState(() => _selectedSplits.clear());
                                _splitController.reverse();
                                widget.onEditSplit!(selected);
                              } else {
                                setState(() {
                                  _selectedSplits.clear();
                                  _editTarget = selected;
                                });
                                _splitController.reverse();
                              }
                            } else {
                              setState(() {
                                _selectedSplits.clear();
                                _deleteTarget = selected;
                              });
                              _splitController.reverse();
                            }
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        // State 2: Unified AnimatedContainer for:
        // 1. Idle (172px)
        // 2. Non-creator Warning (274px)
        // 3. Multi-Select TOTAL (160px)
        // Smoothly shrinks/expands between 274 -> 160 -> 172
        final idleIconColor = (isDark ? Colors.black : Colors.white).withValues(alpha: 0.65);
        final targetWidth = isMultiSelect ? 136.0 : (isSingleNonCreator ? 274.0 : 172.0);

        return AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          width: targetWidth,
          height: 44.0,
          clipBehavior: Clip.antiAlias,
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
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () async {
                if (isMultiSelect) {
                  HapticFeedback.mediumImpact();
                  await _showTotalSummarySheet(context, isDark);
                } else if (isSingleNonCreator) {
                  HapticFeedback.lightImpact();
                } else {
                  HapticFeedback.lightImpact();
                  _showIdleGuidanceTooltip();
                }
              },
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: isMultiSelect
                      ? SizedBox(
                          key: const ValueKey('multi_total_layout'),
                          width: 136.0,
                          height: 44.0,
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
                                      fontSize: 12,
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
                                  '$count',
                                  style: TextStyle(
                                    color: isDark ? Colors.white : Colors.black,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : isSingleNonCreator
                          ? Row(
                              key: const ValueKey('not_creator_warning'),
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 15,
                                  color: isDark ? Colors.black87 : Colors.white70,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Only creator can edit or delete',
                                  style: TextStyle(
                                    color: isDark ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              key: const ValueKey('idle_actions'),
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppSvgIcon('edit', size: 15, color: idleIconColor),
                                const SizedBox(width: 14),
                                Text(
                                  'TOTAL',
                                  style: TextStyle(
                                    color: idleIconColor,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Opacity(opacity: 0.65, child: const Text('🗑️', style: TextStyle(fontSize: 13))),
                              ],
                            ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<Uint8List?> _captureSummaryImage(GlobalKey repaintKey) async {
    try {
      final boundary = repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final h = boundary.size.height;
      // Calculate optimal pixelRatio so image height never exceeds GPU texture ceiling (4096px),
      // ensuring 1:1 hardware clarity with zero downsampling and maximum readability.
      double pixelRatio = 3.2;
      if (h * pixelRatio > 4096) {
        pixelRatio = (4096 / h).clamp(2.0, 3.2);
      }
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('Error capturing summary: $e');
      return null;
    }
  }

  Future<void> _showTotalSummarySheet(BuildContext context, bool isDark) async {
    final selectedList = _selectedSplits.values.toList();
    if (selectedList.isEmpty) return;

    // Pre-resolve missing profiles for all participants and payers before opening sheet
    final missingUids = <String>{};
    for (final s in selectedList) {
      final uids = {...s.participants, s.createdBy, ...s.splitDetails.keys};
      for (final rawUid in uids) {
        final uid = (rawUid == 'me') ? widget.user.uid : rawUid;
        if (uid != widget.user.uid) {
          final info = _resolveParticipantInfo(uid);
          if (info.name == 'User') {
            missingUids.add(uid);
          }
        }
      }
    }
    if (missingUids.isNotEmpty) {
      await Future.wait(missingUids.map((uid) async {
        final profile = await FirestoreService.instance.getUser(uid);
        if (profile != null) {
          _cachedProfiles[uid] = profile;
        }
      }));
    }
    if (!context.mounted) return;

    // 1. Math Aggregation
    final grandTotal = selectedList.fold(0.0, (sum, s) => sum + s.total);

    // Payer aggregation
    final Map<String, double> paidTotals = {};
    final Map<String, String> payerNames = {};
    final Map<String, String?> payerPhotos = {};

    for (final s in selectedList) {
      final payerUid = (s.createdBy == 'me') ? widget.user.uid : s.createdBy;
      paidTotals[payerUid] = (paidTotals[payerUid] ?? 0.0) + s.total;
      if (!payerNames.containsKey(payerUid)) {
        final info = _resolveParticipantInfo(payerUid);
        payerNames[payerUid] = (info.name != 'User') ? info.name : s.createdByName;
        payerPhotos[payerUid] = info.photo;
      }
    }

    // Participant share aggregation
    final Map<String, double> shareTotals = {};
    final Map<String, String> participantNames = {};
    final Map<String, String?> participantPhotos = {};

    for (final s in selectedList) {
      for (final entry in s.splitDetails.entries) {
        final rawUid = entry.key;
        final share = entry.value;
        final uid = (rawUid == 'me') ? widget.user.uid : rawUid;
        shareTotals[uid] = (shareTotals[uid] ?? 0.0) + share;

        if (!participantNames.containsKey(uid)) {
          final info = _resolveParticipantInfo(uid);
          participantNames[uid] = info.name;
          participantPhotos[uid] = info.photo;
        }
      }
    }

    // JSON payload for native vector A4 invoice PDF generation
    String buildReportJson(String reportTitle) {
      final data = {
        'title': reportTitle,
        'date': Formatters.formatDate(DateTime.now()),
        'grandTotal': Formatters.currency(grandTotal),
        'payers': [
          for (final entry in paidTotals.entries)
            {
              'name': payerNames[entry.key] ?? 'User',
              'amount': Formatters.currency(entry.value),
            }
        ],
        'shares': [
          for (final entry in shareTotals.entries)
            {
              'name': participantNames[entry.key] ?? 'User',
              'amount': Formatters.currency(entry.value),
            }
        ],
        'splits': [
          for (final s in selectedList)
            {
              'name': s.splitName,
              'amount': Formatters.currency(s.total),
            }
        ],
      };
      return jsonEncode(data);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TripSummaryBottomSheet(
        isDark: isDark,
        selectedList: selectedList,
        grandTotal: grandTotal,
        paidTotals: paidTotals,
        payerNames: payerNames,
        payerPhotos: payerPhotos,
        shareTotals: shareTotals,
        participantNames: participantNames,
        participantPhotos: participantPhotos,
        buildReportJson: buildReportJson,
        onShare: _openShareOptions,
        onSave: _openSaveOptions,
      ),
    );
  }

  void _openShareOptions(
    BuildContext sheetContext,
    bool isDark,
    GlobalKey cardKey,
    String defaultTitle,
    String Function(String) buildReportJson,
  ) {
    showModalBottomSheet(
      context: sheetContext,
      backgroundColor: isDark ? const Color(0xFF1C1C20) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Share Summary',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 14),

                // Option 1: Share as Photo
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF282830) : const Color(0xFFF2F2F7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_outlined, size: 22, color: AppColors.brandRed),
                  ),
                  title: Text(
                    'Share as Photo',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final bytes = await _captureSummaryImage(cardKey);
                    if (bytes != null) {
                      await UPIChannel.shareSummaryImage(
                        base64: base64Encode(bytes),
                        fileName: defaultTitle,
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),

                // Option 2: Share as PDF
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF282830) : const Color(0xFFF2F2F7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.picture_as_pdf_outlined, size: 22, color: AppColors.brandRed),
                  ),
                  title: Text(
                    'Share as PDF',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await UPIChannel.shareSummaryPdf(
                      jsonData: buildReportJson(defaultTitle),
                      fileName: defaultTitle,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openSaveOptions(
    BuildContext sheetContext,
    bool isDark,
    GlobalKey cardKey,
    String defaultTitle,
    String Function(String) buildReportJson,
    void Function(String) onSaved,
  ) {
    showModalBottomSheet(
      context: sheetContext,
      backgroundColor: isDark ? const Color(0xFF1C1C20) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Save Summary',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 14),

                // Option 1: Save as Photo
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF282830) : const Color(0xFFF2F2F7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_outlined, size: 22, color: AppColors.brandRed),
                  ),
                  title: Text(
                    'Save as Photo',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final bytes = await _captureSummaryImage(cardKey);
                    if (bytes != null) {
                      final ok = await UPIChannel.saveQRToGallery(
                        base64: base64Encode(bytes),
                        fileName: defaultTitle,
                      );
                      if (ok) {
                        onSaved('Photo saved to gallery');
                      }
                    }
                  },
                ),
                const SizedBox(height: 8),

                // Option 2: Save as PDF
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF282830) : const Color(0xFFF2F2F7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.picture_as_pdf_outlined, size: 22, color: AppColors.brandRed),
                  ),
                  title: Text(
                    'Save as PDF',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final jsonReport = buildReportJson(defaultTitle);
                    final ok = await UPIChannel.saveSummaryPdf(
                      jsonData: jsonReport,
                      fileName: defaultTitle,
                    );
                    if (ok) {
                      onSaved('PDF saved to Downloads');
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildParticipantAvatar(String uid) {
    final info = _resolveParticipantInfo(uid);
    return UserAvatar(
      name: info.name,
      photo: info.photo,
      size: 24,
    );
  }

  Widget _buildIdentifierDot(String hex, bool isDark) {
    Color? color;
    try {
      final clean = hex.replaceFirst('#', '');
      color = Color(int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16));
    } catch (_) {
      return const SizedBox.shrink();
    }

    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark ? Colors.white30 : Colors.black12,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.5),
            blurRadius: 5,
            offset: const Offset(0, 1),
          ),
        ],
      ),
    );
  }
}

class _TripSummaryBottomSheet extends StatefulWidget {
  final bool isDark;
  final List<SplitModel> selectedList;
  final double grandTotal;
  final Map<String, double> paidTotals;
  final Map<String, String> payerNames;
  final Map<String, String?> payerPhotos;
  final Map<String, double> shareTotals;
  final Map<String, String> participantNames;
  final Map<String, String?> participantPhotos;
  final String Function(String) buildReportJson;
  final void Function(
    BuildContext sheetContext,
    bool isDark,
    GlobalKey cardKey,
    String defaultTitle,
    String Function(String) buildReportJson,
  ) onShare;
  final void Function(
    BuildContext sheetContext,
    bool isDark,
    GlobalKey cardKey,
    String defaultTitle,
    String Function(String) buildReportJson,
    void Function(String) onSaved,
  ) onSave;

  const _TripSummaryBottomSheet({
    required this.isDark,
    required this.selectedList,
    required this.grandTotal,
    required this.paidTotals,
    required this.payerNames,
    required this.payerPhotos,
    required this.shareTotals,
    required this.participantNames,
    required this.participantPhotos,
    required this.buildReportJson,
    required this.onShare,
    required this.onSave,
  });

  @override
  State<_TripSummaryBottomSheet> createState() => _TripSummaryBottomSheetState();
}

class _TripSummaryBottomSheetState extends State<_TripSummaryBottomSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeController;
  late final TextEditingController _titleController;
  late final FocusNode _titleFocusNode;
  late final ScrollController _scrollController;
  final GlobalKey _summaryCardKey = GlobalKey();

  bool _hasTitleError = false;
  String? _inSheetBanner;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _titleController = TextEditingController();
    _titleFocusNode = FocusNode();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _titleController.dispose();
    _titleFocusNode.dispose();
    _scrollController.dispose();
    _bannerTimer?.cancel();
    super.dispose();
  }

  bool _validateTitle() {
    if (_titleController.text.trim().isEmpty) {
      HapticFeedback.heavyImpact();
      _shakeController.forward(from: 0.0);
      setState(() {
        _hasTitleError = true;
      });
      if (_scrollController.hasClients && _scrollController.offset > 0) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
      _titleFocusNode.requestFocus();
      return false;
    }
    return true;
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
        color: isDark ? Colors.white54 : const Color(0xFF888899),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final sheetHeight = MediaQuery.of(context).size.height * 0.88;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Container(
        height: sheetHeight,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141416) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            // Drag Handle & Header
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Summary',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: isDark ? Colors.white70 : Colors.black54,
                    ),
                    onPressed: () => Navigator.pop(context),
                    splashRadius: 18,
                  ),
                ],
              ),
            ),

            // In-Sheet Confirmation Toast Banner (Green only, for saved confirmations)
            if (_inSheetBanner != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B5E20),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _inSheetBanner!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const Divider(height: 1),

            // Scrollable Content
            Expanded(
              child: ListView(
                controller: _scrollController,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  // Graphic Photo / Receipt Card
                  RepaintBoundary(
                    key: _summaryCardKey,
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF16161A) : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? const Color(0xFF282832) : const Color(0xFFE4E4EC),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Brand & Date Header Bar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.brandRed,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'SplitIt',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '• Expense Snapshot',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.white54 : Colors.black45,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF22222A) : const Color(0xFFF0F0F4),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  Formatters.formatDate(DateTime.now()),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isDark ? Colors.white70 : const Color(0xFF555566),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Large Bold Editable Trip Title with placeholder, square red outline & horizontal shake vibration
                          AnimatedBuilder(
                            animation: _shakeController,
                            builder: (context, child) {
                              final val = _shakeController.value;
                              final offset = sin(val * pi * 4) * 8.0 * (1.0 - val);
                              return Transform.translate(
                                offset: Offset(offset, 0),
                                child: child,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _hasTitleError ? AppColors.brandRed : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: TextField(
                                controller: _titleController,
                                focusNode: _titleFocusNode,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                  color: isDark ? Colors.white : const Color(0xFF111116),
                                ),
                                decoration: InputDecoration(
                                  hintText: 'e.g. Goa Trip or Night Out Plan',
                                  hintStyle: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white30 : Colors.black26,
                                  ),
                                  isDense: true,
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                  suffixIcon: Icon(
                                    Icons.edit_rounded,
                                    size: 16,
                                    color: _hasTitleError
                                        ? AppColors.brandRed
                                        : (isDark ? Colors.white38 : Colors.black38),
                                  ),
                                  suffixIconConstraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                ),
                                onTapOutside: (_) => FocusScope.of(context).unfocus(),
                                onChanged: (val) {
                                  if (val.trim().isNotEmpty && _hasTitleError) {
                                    setState(() {
                                      _hasTitleError = false;
                                    });
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${widget.selectedList.length} splits aggregated',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white54 : const Color(0xFF777788),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Divider(height: 1, color: isDark ? const Color(0xFF26262C) : const Color(0xFFEBEBF0)),
                          const SizedBox(height: 14),

                          // Section 1: WHO PAID
                          _buildSectionHeader('WHO PAID', isDark),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF101014) : const Color(0xFFF9F9FB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark ? const Color(0xFF26262C) : const Color(0xFFEBEBF0),
                              ),
                            ),
                            child: Column(
                              children: [
                                for (int i = 0; i < widget.paidTotals.entries.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 10,
                                      color: isDark ? const Color(0xFF26262C) : const Color(0xFFEBEBF0),
                                    ),
                                  Row(
                                    children: [
                                      UserAvatar(
                                        name: widget.payerNames[widget.paidTotals.keys.elementAt(i)] ?? 'User',
                                        photo: widget.payerPhotos[widget.paidTotals.keys.elementAt(i)],
                                        size: 26,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          widget.payerNames[widget.paidTotals.keys.elementAt(i)] ?? 'User',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        Formatters.currency(widget.paidTotals.values.elementAt(i)),
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Section 2: EACH PERSON'S SHARE
                          _buildSectionHeader("EACH PERSON'S SHARE", isDark),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF101014) : const Color(0xFFF9F9FB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark ? const Color(0xFF26262C) : const Color(0xFFEBEBF0),
                              ),
                            ),
                            child: Column(
                              children: [
                                for (int i = 0; i < widget.shareTotals.entries.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 10,
                                      color: isDark ? const Color(0xFF26262C) : const Color(0xFFEBEBF0),
                                    ),
                                  Row(
                                    children: [
                                      UserAvatar(
                                        name: widget.participantNames[widget.shareTotals.keys.elementAt(i)] ?? 'User',
                                        photo: widget.participantPhotos[widget.shareTotals.keys.elementAt(i)],
                                        size: 26,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          widget.participantNames[widget.shareTotals.keys.elementAt(i)] ?? 'User',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        Formatters.currency(widget.shareTotals.values.elementAt(i)),
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Section 3: SELECTED SPLITS
                          _buildSectionHeader('SELECTED SPLITS (${widget.selectedList.length})', isDark),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF101014) : const Color(0xFFF9F9FB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark ? const Color(0xFF26262C) : const Color(0xFFEBEBF0),
                              ),
                            ),
                            child: Column(
                              children: [
                                for (int i = 0; i < widget.selectedList.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 8,
                                      color: isDark ? const Color(0xFF26262C) : const Color(0xFFEBEBF0),
                                    ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          widget.selectedList[i].splitName,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        Formatters.currency(widget.selectedList[i].total),
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Section 4: GRAND TOTAL Card
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF261517) : const Color(0xFFFFF1F1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.brandRed.withValues(alpha: 0.35),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'GRAND TOTAL',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                    color: isDark ? Colors.white70 : const Color(0xFF555555),
                                  ),
                                ),
                                Text(
                                  Formatters.currency(widget.grandTotal),
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.brandRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Fixed Bottom Action Bar: SHARE & SAVE
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).padding.bottom > 0
                    ? MediaQuery.of(context).padding.bottom + 10
                    : 18,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141416) : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: isDark ? const Color(0xFF222228) : const Color(0xFFEEEEF2),
                  ),
                ),
              ),
              child: Row(
                children: [
                  // SHARE Button
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (!_validateTitle()) return;
                        widget.onShare(
                          context,
                          isDark,
                          _summaryCardKey,
                          _titleController.text.trim(),
                          widget.buildReportJson,
                        );
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white : Colors.black,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.10),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.share_rounded,
                              size: 18,
                              color: isDark ? Colors.black : Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Share',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.black : Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // SAVE Button
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (!_validateTitle()) return;
                        widget.onSave(
                          context,
                          isDark,
                          _summaryCardKey,
                          _titleController.text.trim(),
                          widget.buildReportJson,
                          (msg) {
                            setState(() {
                              _inSheetBanner = msg;
                            });
                            _bannerTimer?.cancel();
                            _bannerTimer = Timer(const Duration(seconds: 4), () {
                              if (mounted) setState(() => _inSheetBanner = null);
                            });
                          },
                        );
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white : Colors.black,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.10),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.download_rounded,
                              size: 19,
                              color: isDark ? Colors.black : Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Save',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.black : Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
