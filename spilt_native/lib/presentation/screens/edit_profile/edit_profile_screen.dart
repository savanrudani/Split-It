import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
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
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  final _newUpiController = TextEditingController();

  final _nameShakeKey = GlobalKey<ShakeWidgetState>();
  final _phoneShakeKey = GlobalKey<ShakeWidgetState>();
  final _newUpiShakeKey = GlobalKey<ShakeWidgetState>();
  final _upiListShakeKey = GlobalKey<ShakeWidgetState>();

  late List<UpiEntry> _upiIds;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _phoneController = TextEditingController(text: widget.user.phone);
    _upiIds = List.from(widget.user.upiIds);
    if (_upiIds.isEmpty && widget.user.upi.isNotEmpty) {
      _upiIds.add(UpiEntry(id: widget.user.upi, label: 'Primary', active: true));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _newUpiController.dispose();
    super.dispose();
  }

  void _setActiveUpi(int index) {
    setState(() {
      for (int i = 0; i < _upiIds.length; i++) {
        _upiIds[i] = _upiIds[i].copyWith(active: i == index);
      }
    });
  }

  void _addUpiId() {
    final newId = _newUpiController.text.trim();
    if (newId.isEmpty) {
      _newUpiShakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Enter a UPI ID to add.');
      return;
    }
    if (_upiIds.any((u) => u.id == newId)) {
      _newUpiShakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
      setState(() => _error = 'UPI ID already added.');
      return;
    }

    setState(() {
      _error = '';
      _upiIds.add(UpiEntry(id: newId, label: 'Secondary', active: _upiIds.isEmpty));
      _newUpiController.clear();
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
      _newUpiShakeKey.currentState?.shake();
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
          onPressed: widget.onBack,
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
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.cardDark : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _upiIds[i].active ? AppColors.brandRed : (isDark ? AppColors.borderDark : const Color(0xFFEEEEEE)),
                            width: _upiIds[i].active ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Radio<int>(
                              value: i,
                              groupValue: _upiIds.indexWhere((u) => u.active),
                              onChanged: (_) => _setActiveUpi(i),
                              activeColor: AppColors.brandRed,
                            ),
                            Expanded(
                              child: Text(
                                _upiIds[i].id,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: _upiIds[i].active ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ),
                            if (_upiIds[i].active)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.brandRed.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text('Primary', style: TextStyle(fontSize: 11, color: AppColors.brandRed, fontWeight: FontWeight.bold)),
                              ),
                            if (_upiIds.length > 1)
                              IconButton(
                                icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                                onPressed: () => _removeUpiId(i),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Add New UPI ID Row
              ShakeWidget(
                key: _newUpiShakeKey,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newUpiController,
                        decoration: InputDecoration(
                          hintText: 'Add another UPI ID…',
                          filled: true,
                          fillColor: isDark ? AppColors.cardDark : Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0))),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _addUpiId,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : Colors.black,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      child: const Text('+ Add', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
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
