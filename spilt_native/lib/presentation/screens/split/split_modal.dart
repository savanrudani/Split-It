import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/chat_id.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/firestore_service.dart';
import 'widgets/general_calculator.dart';

class SplitModal extends StatefulWidget {
  final UserModel user;
  final List<FriendModel> friends;
  final List<FriendModel> preSelectedFriends;
  final VoidCallback onClose;

  const SplitModal({
    super.key,
    required this.user,
    required this.friends,
    this.preSelectedFriends = const [],
    required this.onClose,
  });

  @override
  State<SplitModal> createState() => _SplitModalState();
}

class _SplitModalState extends State<SplitModal> {
  // step: 'friends' -> 'form' -> 'preview'
  late String _step;
  late List<FriendModel> _selectedFriends;
  String _friendSearch = '';

  final _splitNameController = TextEditingController();
  final _manualTotalController = TextEditingController();
  final _noteController = TextEditingController();

  String _splitType = 'equal'; // 'equal', 'custom+equal', 'custom'
  final Map<String, TextEditingController> _customControllers = {};
  final Map<String, TextEditingController> _extraControllers = {};

  bool _loading = false;
  String _error = '';

  // Preview data
  Map<String, double> _splitDetails = {};

  @override
  void initState() {
    super.initState();
    _selectedFriends = List.from(widget.preSelectedFriends);
    _step = _selectedFriends.isNotEmpty ? 'form' : 'friends';
    _initParticipantControllers();
  }

  void _initParticipantControllers() {
    // Creator 'me'
    _customControllers.putIfAbsent('me', () => TextEditingController());
    _extraControllers.putIfAbsent('me', () => TextEditingController());

    for (final f in _selectedFriends) {
      _customControllers.putIfAbsent(f.uid, () => TextEditingController());
      _extraControllers.putIfAbsent(f.uid, () => TextEditingController());
    }
  }

  @override
  void dispose() {
    _splitNameController.dispose();
    _manualTotalController.dispose();
    _noteController.dispose();
    for (final c in _customControllers.values) {
      c.dispose();
    }
    for (final c in _extraControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _total => double.tryParse(_manualTotalController.text.trim()) ?? 0.0;

  void _toggleFriend(FriendModel friend) {
    setState(() {
      final exists = _selectedFriends.any((f) => f.uid == friend.uid);
      if (exists) {
        _selectedFriends.removeWhere((f) => f.uid == friend.uid);
      } else {
        _selectedFriends.add(friend);
      }
      _initParticipantControllers();
    });
  }

  void _handlePreview() {
    setState(() => _error = '');
    final name = _splitNameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give this split a name.');
      return;
    }
    if (_total <= 0) {
      setState(() => _error = 'Enter a valid total amount.');
      return;
    }
    if (_selectedFriends.isEmpty) {
      setState(() => _error = 'Select at least one friend.');
      return;
    }

    final int totalParticipants = _selectedFriends.length + 1; // + me
    final Map<String, double> details = {};

    if (_splitType == 'equal') {
      final share = _total / totalParticipants;
      details['me'] = share;
      for (final f in _selectedFriends) {
        details[f.uid] = share;
      }
    } else if (_splitType == 'custom+equal') {
      double totalExtra = 0.0;
      final meExtra = double.tryParse(_extraControllers['me']?.text ?? '') ?? 0.0;
      totalExtra += meExtra;

      for (final f in _selectedFriends) {
        final ext = double.tryParse(_extraControllers[f.uid]?.text ?? '') ?? 0.0;
        totalExtra += ext;
      }

      if (totalExtra > _total) {
        setState(() => _error = 'Extra amounts (₹${totalExtra.toStringAsFixed(2)}) exceed total (₹${_total.toStringAsFixed(2)}).');
        return;
      }

      final remainder = _total - totalExtra;
      final equalPart = remainder / totalParticipants;

      details['me'] = meExtra + equalPart;
      for (final f in _selectedFriends) {
        final ext = double.tryParse(_extraControllers[f.uid]?.text ?? '') ?? 0.0;
        details[f.uid] = ext + equalPart;
      }
    } else {
      // Custom exact
      double lockedTotal = 0.0;
      int unfilled = 0;

      final meVal = double.tryParse(_customControllers['me']?.text ?? '');
      if (meVal != null) {
        lockedTotal += meVal;
      } else {
        unfilled++;
      }

      for (final f in _selectedFriends) {
        final val = double.tryParse(_customControllers[f.uid]?.text ?? '');
        if (val != null) {
          lockedTotal += val;
        } else {
          unfilled++;
        }
      }

      final autoShare = unfilled > 0 ? ((_total - lockedTotal) / unfilled).clamp(0.0, _total) : 0.0;
      double sum = 0.0;

      final meShare = meVal ?? autoShare;
      details['me'] = meShare;
      sum += meShare;

      for (final f in _selectedFriends) {
        final val = double.tryParse(_customControllers[f.uid]?.text ?? '');
        final share = val ?? autoShare;
        details[f.uid] = share;
        sum += share;
      }

      if ((sum - _total).abs() > 0.01) {
        setState(() => _error = 'Amounts must add up to ₹${_total.toStringAsFixed(2)}. Currently ₹${sum.toStringAsFixed(2)}.');
        return;
      }
    }

    setState(() {
      _splitDetails = details;
      _step = 'preview';
    });
  }

  Future<void> _handleConfirmSplit() async {
    setState(() => _loading = true);

    try {
      final name = _splitNameController.text.trim();
      final note = _noteController.text.trim();
      final allNames = [widget.user.name, ..._selectedFriends.map((f) => f.name)];

      // 1. Update ledger & send message to each friend
      for (final f in _selectedFriends) {
        final friendShare = _splitDetails[f.uid] ?? 0.0;
        await FirestoreService.instance.updateLedgerAfterSplit(widget.user.uid, f.uid, friendShare);

        final cid = getChatId(widget.user.uid, f.uid);
        await FirestoreService.instance.addMessage(cid, {
          'type': 'split',
          'senderUid': widget.user.uid,
          'senderName': widget.user.name,
          'splitName': name,
          'note': note,
          'total': _total,
          'splitType': _splitType,
          'allParticipants': allNames,
          'myShare': friendShare,
          'creatorShare': _splitDetails['me'] ?? 0.0,
          'friendShare': friendShare,
          'createdAt': DateTime.now(),
        });
      }

      // 2. Save split document
      final remappedDetails = <String, double>{
        widget.user.uid: _splitDetails['me'] ?? 0.0,
      };
      for (final f in _selectedFriends) {
        remappedDetails[f.uid] = _splitDetails[f.uid] ?? 0.0;
      }

      await FirestoreService.instance.saveSplit({
        'createdBy': widget.user.uid,
        'createdByName': widget.user.name,
        'splitName': name,
        'note': note,
        'participants': [widget.user.uid, ..._selectedFriends.map((f) => f.uid)],
        'splitDetails': remappedDetails,
        'total': _total,
        'splitType': _splitType,
      });

      widget.onClose();
    } catch (_) {
      setState(() {
        _loading = false;
        _error = 'Failed to save split. Try again.';
        _step = 'form';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: Colors.black54,
      alignment: Alignment.bottomCenter,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Accent Line
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Title Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    if (_step != 'friends')
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () {
                          setState(() {
                            _error = '';
                            if (_step == 'preview') {
                              _step = 'form';
                            } else {
                              _step = 'friends';
                            }
                          });
                        },
                      ),
                    Expanded(
                      child: Text(
                        _step == 'friends'
                            ? 'Select Friends'
                            : (_step == 'form' ? 'Create Split' : 'Split Preview'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.textDark : AppColors.textLight,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: widget.onClose,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: isDark ? AppColors.borderDark : AppColors.borderLight),

              // Step Content
              Expanded(
                child: _step == 'friends'
                    ? _buildStepFriends()
                    : (_step == 'form' ? _buildStepForm() : _buildStepPreview()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Step 1: Select Friends ─────────────────────────────────────────────────
  Widget _buildStepFriends() {
    final filtered = widget.friends.where((f) {
      if (_friendSearch.isEmpty) return true;
      return f.name.toLowerCase().contains(_friendSearch.toLowerCase());
    }).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Search friends…',
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
            onChanged: (val) => setState(() => _friendSearch = val),
          ),
        ),

        // Selected friends chips row
        if (_selectedFriends.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _selectedFriends.map((f) {
                return Container(
                  padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A35) : const Color(0xFFEEF0FF),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2A2A55) : const Color(0xFFDDE2FF),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      UserAvatar(name: f.name, photo: f.photo, size: 24, showBorder: false),
                      const SizedBox(width: 6),
                      Text(
                        f.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => _toggleFriend(f),
                        child: Icon(
                          Icons.close,
                          size: 14,
                          color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),

        // Friend List
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No friends found',
                    style: TextStyle(
                      color: isDark ? Colors.white54 : const Color(0xFF888888),
                      fontSize: 14,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final friend = filtered[index];
                    final isSel = _selectedFriends.any((f) => f.uid == friend.uid);

                    return InkWell(
                      onTap: () => _toggleFriend(friend),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSel
                              ? (isDark ? const Color(0xFF1A1A35) : const Color(0xFFEEF0FF))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSel
                                ? const Color(0xFF667EEA)
                                : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Stack(
                              children: [
                                UserAvatar(
                                  name: friend.name,
                                  photo: friend.photo,
                                  size: 40,
                                  showBorder: false,
                                ),
                                if (isSel)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 16,
                                      height: 16,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: AppColors.twoColorGradient,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        '✓',
                                        style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                friend.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                ),
                              ),
                            ),
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: isSel ? AppColors.twoColorGradient : null,
                                border: Border.all(
                                  color: isSel ? AppColors.gradientStart : const Color(0xFFCCCCCC),
                                  width: 2,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: isSel
                                  ? const Text('✓', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Bottom Action
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border(top: BorderSide(color: Colors.grey.withValues(alpha: 0.2))),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onClose,
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _selectedFriends.isEmpty
                      ? null
                      : () => setState(() => _step = 'form'),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.gradientStart),
                  child: Text(
                    'Next (${_selectedFriends.length}) →',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Step 2: Form & Calculator ──────────────────────────────────────────────
  Widget _buildStepForm() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Selected participants chips strip (matching React .sm-sel-chips-form)
          Container(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._selectedFriends.map((f) {
                  return Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1A1A35) : const Color(0xFFEEF0FF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark ? const Color(0xFF2A2A55) : const Color(0xFFDDE2FF),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        UserAvatar(name: f.name, photo: f.photo, size: 22, showBorder: false),
                        const SizedBox(width: 6),
                        Text(
                          f.name,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                // You chip
                Container(
                  padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A35) : const Color(0xFFF7F8FC),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.accentPurple,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      UserAvatar(name: widget.user.name, photo: widget.user.photo, size: 22, showBorder: false),
                      const SizedBox(width: 6),
                      Text(
                        'You',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFA78BFA) : AppColors.accentPurple,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // General Calculator
          const GeneralCalculator(),

          // Split Name
          const Text('Split Name', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          TextField(
            controller: _splitNameController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'e.g. Dinner, Groceries, Movie',
              filled: true,
              fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 14),

          // Total Amount
          const Text('Total Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          TextField(
            controller: _manualTotalController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              prefixText: '₹ ',
              hintText: '0.00',
              filled: true,
              fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),

          // Split Mode Selector
          const Text('Split Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildModeChip('Equal', 'equal'),
              const SizedBox(width: 8),
              _buildModeChip('Custom+Equal', 'custom+equal'),
              const SizedBox(width: 8),
              _buildModeChip('Custom', 'custom'),
            ],
          ),
          const SizedBox(height: 14),

          // Custom Input breakdown
          if (_splitType != 'equal') ...[
            Text(
              _splitType == 'custom+equal' ? 'Extra personal charges (remainder split equally):' : 'Specify exact amount per person:',
              style: const TextStyle(fontSize: 12, color: Color(0xFF888888)),
            ),
            const SizedBox(height: 8),
            _buildParticipantInputs(),
            const SizedBox(height: 14),
          ],

          // Note
          const Text('Note (optional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          TextField(
            controller: _noteController,
            decoration: InputDecoration(
              hintText: 'Add an optional note…',
              filled: true,
              fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),

          if (_error.isNotEmpty) ...[
            Text(_error, style: const TextStyle(color: AppColors.negativeRed, fontSize: 13)),
            const SizedBox(height: 12),
          ],

          // Next Button
          Container(
            height: 50,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ElevatedButton(
              onPressed: _handlePreview,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Preview Split →', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeChip(String label, String mode) {
    final isSel = _splitType == mode;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _splitType = mode),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSel ? AppColors.gradientStart : (isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSel ? AppColors.gradientStart : (isDark ? const Color(0xFF2A2A45) : const Color(0xFFE0E0E0))),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSel ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF555555)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildParticipantInputs() {
    final isCustomEqual = _splitType == 'custom+equal';
    final controllers = isCustomEqual ? _extraControllers : _customControllers;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // You (creator)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              UserAvatar(name: widget.user.name, photo: widget.user.photo, size: 28, showBorder: false),
              const SizedBox(width: 8),
              const Text('You:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const Spacer(),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: controllers['me'],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    hintText: '0.00',
                    filled: true,
                    fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Friends
        for (final f in _selectedFriends)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                UserAvatar(name: f.name, photo: f.photo, size: 28, showBorder: false),
                const SizedBox(width: 8),
                Expanded(child: Text('${f.name}:', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 10),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: controllers[f.uid],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      prefixText: '₹ ',
                      hintText: '0.00',
                      filled: true,
                      fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ── Step 3: Preview ────────────────────────────────────────────────────────
  Widget _buildStepPreview() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFEEEEEE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _splitNameController.text.trim(),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Total: ${Formatters.currency(_total)} · ${_splitType.toUpperCase()}',
                  style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : const Color(0xFF888888)),
                ),
                if (_noteController.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('📌 ${_noteController.text.trim()}', style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : const Color(0xFF666666))),
                ],
                Divider(height: 24, color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFE8ECFF)),

                // Per-person shares with DPs
                const Text('Breakdown:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 10),

                // You (creator) share row
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A35) : const Color(0xFFEEF0FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF667EEA)),
                  ),
                  child: Row(
                    children: [
                      UserAvatar(name: widget.user.name, photo: widget.user.photo, size: 28, showBorder: false),
                      const SizedBox(width: 10),
                      const Text('You (Creator)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF667EEA))),
                      const Spacer(),
                      Text(
                        Formatters.currency(_splitDetails['me'] ?? 0.0),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF667EEA)),
                      ),
                    ],
                  ),
                ),

                // Friends share rows
                for (final f in _selectedFriends)
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFE8ECFF)),
                    ),
                    child: Row(
                      children: [
                        UserAvatar(name: f.name, photo: f.photo, size: 28, showBorder: false),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            f.name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : const Color(0xFF333333),
                            ),
                          ),
                        ),
                        Text(
                          Formatters.currency(_splitDetails[f.uid] ?? 0.0),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _loading ? null : () => setState(() => _step = 'form'),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: const Text('← Edit'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ElevatedButton(
                    onPressed: _loading ? null : _handleConfirmSplit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Confirm & Split 🚀', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
