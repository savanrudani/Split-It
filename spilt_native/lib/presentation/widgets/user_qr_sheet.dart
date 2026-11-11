import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/split_qr_view.dart';
import '../../data/models/friend_model.dart';
import '../../data/models/user_model.dart';
import '../../data/services/firestore_service.dart';

/// Shows the interactive Receive Payment QR sheet for the current user.
///
/// Features:
/// - Custom scannable SplitIt QR code (red eyes, rounded dots, center app icon)
/// - Default mode: Any amount (zero pre-set)
/// - Quick friend selector: Select any friend who owes money to pre-set their exact pending balance
/// - Custom amount input: Type any amount to dynamically update the QR code
void showUserQrBottomSheet(BuildContext context, UserModel user) {
  if (UserQrSheet.isShowing) return;
  UserQrSheet.isShowing = true;

  final isDark = Theme.of(context).brightness == Brightness.dark;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => UserQrSheet(user: user, isDark: isDark),
  ).whenComplete(() {
    UserQrSheet.isShowing = false;
  });
}

class UserQrSheet extends StatefulWidget {
  /// Guard flag to prevent stacking multiple QR sheets when shaken repeatedly
  static bool isShowing = false;

  final UserModel user;
  final bool isDark;

  const UserQrSheet({
    super.key,
    required this.user,
    required this.isDark,
  });

  @override
  State<UserQrSheet> createState() => _UserQrSheetState();
}

class _UserQrSheetState extends State<UserQrSheet> {
  final TextEditingController _amountController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  FriendModel? _selectedFriend;
  bool _isCustomMode = false;
  double? _customAmount;
  bool _copied = false;
  String _dropdownValue = 'default';

  late final List<FriendModel> _owingFriends;
  late final Map<String, double> _ledger;

  @override
  void initState() {
    super.initState();
    _ledger = FirestoreService.instance.cachedLedger;
    final allFriends = FirestoreService.instance.cachedHomeFriends ?? [];

    // Filter to friends who owe money (balance > 0 in two-way ledger)
    _owingFriends = allFriends.where((f) {
      final bal = _ledger[f.uid] ?? 0.0;
      return bal > 0.01;
    }).toList();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String get _activeUpi {
    final active = widget.user.upiIds.where((u) => u.active).firstOrNull?.id;
    if (active != null && active.isNotEmpty) return active;
    if (widget.user.upi.isNotEmpty) return widget.user.upi;
    if (widget.user.upiIds.isNotEmpty && widget.user.upiIds.first.id.isNotEmpty) {
      return widget.user.upiIds.first.id;
    }
    return '';
  }

  double? get _currentAmount {
    if (_isCustomMode) {
      return _customAmount;
    }
    if (_selectedFriend != null) {
      return _ledger[_selectedFriend!.uid];
    }
    return null;
  }

  String get _qrData {
    final upi = _activeUpi;
    final name = widget.user.name;
    final amt = _currentAmount;
    final amtParam = (amt != null && amt > 0) ? '&am=${amt.toStringAsFixed(2)}' : '';
    final noteParam = _selectedFriend != null
        ? '&tn=${Uri.encodeComponent('Split Payment - ${_selectedFriend!.name}')}'
        : '&tn=${Uri.encodeComponent('Split Payment')}';

    return 'upi://pay?pa=${Uri.encodeComponent(upi)}&pn=${Uri.encodeComponent(name)}$amtParam&cu=INR$noteParam';
  }

  void _onDropdownChanged(String? val) {
    if (val == null || val == _dropdownValue) return;
    HapticFeedback.selectionClick();
    setState(() {
      _dropdownValue = val;
      if (val == 'default') {
        _selectedFriend = null;
        _isCustomMode = false;
        _customAmount = null;
        _amountController.clear();
      } else if (val == 'custom') {
        _selectedFriend = null;
        _isCustomMode = true;
        _customAmount = null;
        _amountController.clear();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      } else {
        _selectedFriend = _owingFriends.where((f) => f.uid == val).firstOrNull;
        _isCustomMode = false;
        _customAmount = null;
        _amountController.clear();
      }
    });
  }

  void _onCustomAmountChanged(String val) {
    final parsed = double.tryParse(val.trim());
    setState(() {
      _customAmount = (parsed != null && parsed > 0) ? parsed : null;
    });
  }

  void _copyUpi() {
    if (_activeUpi.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _activeUpi));
    HapticFeedback.selectionClick();
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final upi = _activeUpi;
    final amt = _currentAmount;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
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
        MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 20,
      ),
      child: SingleChildScrollView(
        controller: _scrollController,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF33333E) : const Color(0xFFDDDDDF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Receive Payment',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.textDark : AppColors.textLight,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, size: 20, color: isDark ? Colors.white70 : Colors.black54),
                  onPressed: () => Navigator.of(context).pop(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Scannable Custom QR
            if (upi.isNotEmpty) ...[
              Center(
                child: SplitQrView(
                  data: _qrData,
                  size: 190,
                  padding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Amount / Status Display
            Center(
              child: Column(
                children: [
                  Text(
                    _isCustomMode && _amountController.text.trim().isNotEmpty
                        ? '₹${_amountController.text.trim()}'
                        : ((amt != null && amt > 0) ? Formatters.currency(amt) : 'Any Amount'),
                    style: TextStyle(
                      fontSize: (amt != null && amt > 0 ||
                              (_isCustomMode && _amountController.text.trim().isNotEmpty))
                          ? 22
                          : 16,
                      fontWeight: FontWeight.w800,
                      color: (amt != null && amt > 0 ||
                              (_isCustomMode && _amountController.text.trim().isNotEmpty))
                          ? (isDark ? AppColors.textDark : AppColors.textLight)
                          : (isDark ? AppColors.textSubDark : AppColors.textSubLight),
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (_isCustomMode && _amountController.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    const Text(
                      'Custom Amount',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandRed,
                      ),
                    ),
                  ] else if (_selectedFriend != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Collecting from ${_selectedFriend!.name}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandRed,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // UPI ID Pill with 1-Tap Copy
            if (upi.isNotEmpty)
              Center(
                child: InkWell(
                  onTap: _copyUpi,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark ? const Color(0xFF32323E) : const Color(0xFFDDDDDF),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SvgPicture.asset(
                          'assets/icons/upi.svg',
                          height: 13,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          upi,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.textDark : AppColors.textLight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          _copied ? Icons.check_circle_rounded : Icons.copy_rounded,
                          size: 13,
                          color: _copied
                              ? const Color(0xFF10B981)
                              : (isDark ? AppColors.textSubDark : AppColors.textSubLight),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Center(
                child: Text(
                  'No active UPI ID set',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                  ),
                ),
              ),

            const SizedBox(height: 18),

            // Amount Presets Title
            Text(
              'Set Amount',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 8),

            // Dropdown Selector for Default / Custom / Owing Friends
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? const Color(0xFF32323E) : const Color(0xFFDDDDDF),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _dropdownValue,
                  isExpanded: true,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: isDark ? Colors.white70 : Colors.black54,
                  ),
                  dropdownColor: isDark ? const Color(0xFF1E1E24) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  items: [
                    DropdownMenuItem<String>(
                      value: 'default',
                      child: Row(
                        children: [
                          const Icon(Icons.tune_rounded, size: 16, color: AppColors.brandRed),
                          const SizedBox(width: 10),
                          Text(
                            'Default',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.textDark : AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DropdownMenuItem<String>(
                      value: 'custom',
                      child: Row(
                        children: [
                          const Icon(Icons.edit_outlined, size: 16, color: AppColors.brandRed),
                          const SizedBox(width: 10),
                          Text(
                            'Custom Amount',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.textDark : AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ..._owingFriends.map((f) {
                      final bal = _ledger[f.uid] ?? 0.0;
                      return DropdownMenuItem<String>(
                        value: f.uid,
                        child: Row(
                          children: [
                            const Icon(Icons.person_outline_rounded, size: 16, color: AppColors.brandRed),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${f.name} (₹${bal.toStringAsFixed(0)})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.textDark : AppColors.textLight,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  onChanged: _onDropdownChanged,
                ),
              ),
            ),

            // Custom Amount Input Field (shows when Custom is active)
            if (_isCustomMode) ...[
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF18181E) : const Color(0xFFF6F6F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? const Color(0xFF333340) : const Color(0xFFD6D6DE),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      '₹',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        autofocus: true,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Enter amount to collect',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.normal,
                            color: isDark ? Colors.white38 : Colors.black38,
                          ),
                          border: InputBorder.none,
                        ),
                        onChanged: _onCustomAmountChanged,
                      ),
                    ),
                    if (_amountController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16),
                        onPressed: () {
                          _amountController.clear();
                          _onCustomAmountChanged('');
                        },
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
