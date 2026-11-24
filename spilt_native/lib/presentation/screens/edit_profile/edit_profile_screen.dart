import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/shake_widget.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/auth_service.dart';

class EditProfileScreen extends StatefulWidget {
  final UserModel user;
  final VoidCallback onBack;

  const EditProfileScreen({
    super.key,
    required this.user,
    required this.onBack,
  });

  @override
  State<EditProfileScreen> createState() => EditProfileScreenState();
}

class EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;

  final _nameShakeKey = GlobalKey<ShakeWidgetState>();
  final _phoneShakeKey = GlobalKey<ShakeWidgetState>();
  final _upiListShakeKey = GlobalKey<ShakeWidgetState>();

  late String _initialName;
  late String _initialPhone;
  late List<UpiEntry> _initialUpiIds;

  late List<UpiEntry> _upiIds;
  int? _expandedIndex;
  bool _saving = false;
  String _error = '';
  bool _isShowingUnsavedDialog = false;

  @override
  void initState() {
    super.initState();
    _initialName = widget.user.name.trim();
    _initialPhone = widget.user.phone.trim();
    _nameController = TextEditingController(text: widget.user.name);
    _phoneController = TextEditingController(text: widget.user.phone);
    _upiIds = List.from(widget.user.upiIds);
    if (_upiIds.isEmpty && widget.user.upi.isNotEmpty) {
      _upiIds.add(UpiEntry(id: widget.user.upi, label: 'Primary', active: true));
    }
    _initialUpiIds = List.from(_upiIds);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool _hasUnsavedChanges() {
    if (_nameController.text.trim() != _initialName) return true;
    if (_phoneController.text.trim() != _initialPhone) return true;
    if (_upiIds.length != _initialUpiIds.length) return true;
    for (int i = 0; i < _upiIds.length; i++) {
      if (_upiIds[i].id != _initialUpiIds[i].id ||
          _upiIds[i].label != _initialUpiIds[i].label ||
          _upiIds[i].active != _initialUpiIds[i].active) {
        return true;
      }
    }
    return false;
  }

  bool handleBackPress() {
    if (_isShowingUnsavedDialog) {
      return true;
    }
    if (_hasUnsavedChanges()) {
      _showUnsavedChangesDialog();
      return true;
    }
    return false;
  }

  void _showUnsavedChangesDialog() {
    if (_isShowingUnsavedDialog) return;
    _isShowingUnsavedDialog = true;
    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          backgroundColor: isDark ? const Color(0xFF16161D) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE5E5EB),
              width: 1.0,
            ),
          ),
          contentPadding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.brandRed.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Text('💾', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(height: 16),
              Text(
                'Save Changes?',
                style: TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : Colors.black,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 24),

              // Button 1: Save & Exit (Red, same button UI)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _handleSave();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandRed,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Save & Exit',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Button 2: Discard Changes (Black in Light Mode, White in Dark Mode, same button UI)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.onBack();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? Colors.white : Colors.black,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Discard Changes',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Button 3: Keep Editing (Black in Light Mode, White in Dark Mode, same button UI)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? Colors.white : Colors.black,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Keep Editing',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ).then((_) {
      if (mounted) {
        _isShowingUnsavedDialog = false;
      }
    });
  }

  void _setActiveUpi(int index) {
    setState(() {
      for (int i = 0; i < _upiIds.length; i++) {
        _upiIds[i] = _upiIds[i].copyWith(active: i == index);
      }
    });
  }

  void _removeUpiId(int index) {
    if (_upiIds.length <= 1) {
      _upiListShakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
      setState(() => _error = 'You must have at least one UPI ID.');
      return;
    }
    setState(() {
      final wasActive = _upiIds[index].active;
      _upiIds.removeAt(index);
      if (wasActive && _upiIds.isNotEmpty) {
        _upiIds[0] = _upiIds[0].copyWith(active: true);
      }
    });
  }

  void _openAddOrEditUpiDialog({int? editIndex}) {
    final isEdit = editIndex != null;
    final initialUpi = isEdit ? _upiIds[editIndex].id : '';
    final initialLabel = isEdit ? _upiIds[editIndex].label : '';

    final upiController = TextEditingController(text: initialUpi);
    final labelController = TextEditingController(text: initialLabel);

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
          backgroundColor: isDark ? const Color(0xFF16161D) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          title: Row(
            children: [
              Icon(
                isEdit ? Icons.edit_rounded : Icons.add_circle_outline_rounded,
                color: AppColors.brandRed,
                size: 22,
              ),
              const SizedBox(width: 10),
              Text(
                isEdit ? 'Edit UPI ID' : 'Add UPI ID',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.textDark : AppColors.textLight,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(ctx).size.width,
            child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UPI ID (VPA)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: upiController,
                  autofocus: true,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'e.g. yourname@okhdfcbank',
                    filled: true,
                    fillColor: isDark ? const Color(0xFF101014) : const Color(0xFFF3F4F6),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark ? AppColors.borderDark : const Color(0xFFE5E7EB),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Bank or App Identifier (Optional)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: labelController,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'e.g. Google Pay, PhonePe, SBI, HDFC',
                    filled: true,
                    fillColor: isDark ? const Color(0xFF101014) : const Color(0xFFF3F4F6),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark ? AppColors.borderDark : const Color(0xFFE5E7EB),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Full-Column Width Centralized Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark ? Colors.white70 : Colors.black87,
                          side: BorderSide(color: isDark ? Colors.white24 : Colors.black26),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          final newId = upiController.text.trim();
                          final newLabel = labelController.text.trim().isNotEmpty
                              ? labelController.text.trim()
                              : 'Primary';

                          if (newId.isEmpty) {
                            HapticFeedback.heavyImpact();
                            return;
                          }

                          // Check for duplicate if adding or changing id to an existing one
                          final duplicate = _upiIds.asMap().entries.any(
                                (e) => e.key != editIndex && e.value.id.toLowerCase() == newId.toLowerCase(),
                              );
                          if (duplicate) {
                            HapticFeedback.heavyImpact();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('This UPI ID already exists.')),
                            );
                            return;
                          }

                          setState(() {
                            if (isEdit) {
                              _upiIds[editIndex] = _upiIds[editIndex].copyWith(
                                id: newId,
                                label: newLabel,
                              );
                              _expandedIndex = null;
                            } else {
                              _upiIds.add(
                                UpiEntry(
                                  id: newId,
                                  label: newLabel,
                                  active: _upiIds.isEmpty,
                                ),
                              );
                            }
                            _error = '';
                          });

                          Navigator.of(ctx).pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          isEdit ? 'Update' : 'Add UPI',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: null,
      );
      },
    );
  }

  Future<void> _handleSave() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '').trim();

    if (name.isEmpty) {
      _nameShakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Enter your name.');
      return;
    }
    if (phone.length != 10) {
      _phoneShakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Enter a valid 10-digit phone number.');
      return;
    }
    if (_upiIds.isEmpty) {
      _upiListShakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Add at least one UPI ID.');
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });

    try {
      final activeUpi = _upiIds.where((u) => u.active).firstOrNull?.id ?? _upiIds.first.id;

      await AuthService.instance.updateProfile(widget.user.uid, {
        'name': name,
        'phone': phone,
        'upi': activeUpi,
        'upiIds': _upiIds.map((u) => u.toMap()).toList(),
      });

      _initialName = name;
      _initialPhone = phone;
      _initialUpiIds = List.from(_upiIds);

      widget.onBack();
    } catch (_) {
      setState(() {
        _saving = false;
        _error = 'Failed to update profile. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (!handleBackPress()) {
              widget.onBack();
            }
          },
        ),
        title: Text(
          'Edit Profile & UPI',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.textDark : AppColors.textLight,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Avatar
              Center(
                child: UserAvatar(
                  name: widget.user.name,
                  photo: widget.user.photo,
                  size: 72,
                ),
              ),
              const SizedBox(height: 24),

              // Name
              const Text('Full Name', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              ShakeWidget(
                key: _nameShakeKey,
                child: TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: isDark ? AppColors.cardDark : Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0))),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Phone
              const Text('Phone Number', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              ShakeWidget(
                key: _phoneShakeKey,
                child: TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: isDark ? AppColors.cardDark : Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0))),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // UPI IDs section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('UPI IDs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const Text('Select primary to receive payments', style: TextStyle(fontSize: 11, color: Color(0xFF888888))),
                ],
              ),
              const SizedBox(height: 8),

              // UPI IDs List
              ShakeWidget(
                key: _upiListShakeKey,
                child: Column(
                  children: [
                    for (int i = 0; i < _upiIds.length; i++) ...[
                      GestureDetector(
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          setState(() {
                            _expandedIndex = (_expandedIndex == i) ? null : i;
                          });
                        },
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (_expandedIndex != null) {
                              setState(() => _expandedIndex = null);
                            }
                            _setActiveUpi(i);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.cardDark : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _upiIds[i].active
                                    ? AppColors.brandRed
                                    : (isDark ? AppColors.borderDark : const Color(0xFFEEEEEE)),
                                width: _upiIds[i].active ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Stack(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Radio<int>(
                                              value: i,
                                              groupValue: _upiIds.indexWhere((u) => u.active),
                                              onChanged: (_) {
                                                if (_expandedIndex != null) {
                                                  setState(() => _expandedIndex = null);
                                                }
                                                _setActiveUpi(i);
                                              },
                                              activeColor: AppColors.brandRed,
                                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  if (_upiIds[i].label.isNotEmpty && _upiIds[i].label != 'Primary')
                                                    Padding(
                                                      padding: const EdgeInsets.only(bottom: 2),
                                                      child: Text(
                                                        _upiIds[i].label.toUpperCase(),
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.w700,
                                                          color: _upiIds[i].active
                                                              ? AppColors.brandRed
                                                              : (isDark ? Colors.white60 : Colors.black54),
                                                          letterSpacing: 0.5,
                                                        ),
                                                      ),
                                                    ),
                                                  Text(
                                                    _upiIds[i].id,
                                                    style: TextStyle(
                                                      fontSize: 14.5,
                                                      fontWeight: _upiIds[i].active ? FontWeight.w700 : FontWeight.w500,
                                                      color: isDark ? AppColors.textDark : AppColors.textLight,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),

                                        // Expanded Actions Row (Visible when Long-Pressed: Full width, centralized)
                                        if (_expandedIndex == i) ...[
                                          const SizedBox(height: 14),
                                          Container(
                                            height: 1,
                                            color: isDark ? Colors.white12 : const Color(0xFFEEEEEE),
                                          ),
                                          const SizedBox(height: 12),
                                          Row(
                                            children: [
                                              // Edit Button (Matching Expense/Splits tabs)
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  onPressed: () => _openAddOrEditUpiDialog(editIndex: i),
                                                  icon: AppSvgIcon('edit', size: 15, forceDark: isDark),
                                                  label: Text(
                                                    'EDIT',
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: FontWeight.w900,
                                                      letterSpacing: 0.8,
                                                      color: isDark ? Colors.white : Colors.black87,
                                                    ),
                                                  ),
                                                  style: OutlinedButton.styleFrom(
                                                    side: BorderSide(
                                                      color: isDark ? Colors.white24 : Colors.black26,
                                                    ),
                                                    padding: const EdgeInsets.symmetric(vertical: 11),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              // Delete Button (Exact trash emoji + DELETE style copied from Expense tab)
                                              Expanded(
                                                child: ElevatedButton(
                                                  onPressed: () {
                                                    if (_upiIds.length <= 1) {
                                                      _upiListShakeKey.currentState?.shake();
                                                      HapticFeedback.heavyImpact();
                                                      setState(() => _error = 'You must have at least one UPI ID.');
                                                      return;
                                                    }
                                                    HapticFeedback.mediumImpact();
                                                    _removeUpiId(i);
                                                    setState(() => _expandedIndex = null);
                                                  },
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: AppColors.brandRed,
                                                    foregroundColor: Colors.white,
                                                    padding: const EdgeInsets.symmetric(vertical: 11),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                    elevation: 0,
                                                  ),
                                                  child: const Row(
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
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),

                                  // Top-Right Primary Notch (Never squishes UPI ID text!)
                                  if (_upiIds[i].active)
                                    Positioned(
                                      top: 0,
                                      right: 14,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.brandRed,
                                          borderRadius: const BorderRadius.only(
                                            bottomLeft: Radius.circular(8),
                                            bottomRight: Radius.circular(8),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.brandRed.withValues(alpha: 0.35),
                                              blurRadius: 4,
                                              offset: const Offset(0, 1),
                                            ),
                                          ],
                                        ),
                                        child: const Text(
                                          'PRIMARY',
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Single Add UPI ID Button Opening Pop-up Dialog (Substantial, Big Card)
              InkWell(
                onTap: () => _openAddOrEditUpiDialog(),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF16161D) : const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2E2E38) : const Color(0xFFDCDFE5),
                      width: 1.2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, size: 22, color: isDark ? Colors.white : Colors.black),
                      const SizedBox(width: 8),
                      Text(
                        'Add UPI ID',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              if (_error.isNotEmpty) ...[
                Text(_error, style: const TextStyle(color: AppColors.negativeRed, fontSize: 13)),
                const SizedBox(height: 14),
              ],

              // Save Button
              Container(
                height: 50,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white : Colors.black,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.15),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _saving ? null : _handleSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _saving
                      ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: isDark ? Colors.black : Colors.white))
                      : Text('Save Changes', style: TextStyle(color: isDark ? Colors.black : Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
