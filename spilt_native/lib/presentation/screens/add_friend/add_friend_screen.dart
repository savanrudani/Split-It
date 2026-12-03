import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/contacts_service.dart';
import '../../../data/services/firestore_service.dart';

class AddFriendScreen extends StatefulWidget {
  final UserModel user;
  final List<FriendModel> existingFriends;
  final VoidCallback onBack;

  const AddFriendScreen({
    super.key,
    required this.user,
    required this.existingFriends,
    required this.onBack,
  });

  @override
  State<AddFriendScreen> createState() => _AddFriendScreenState();
}

class _AddFriendScreenState extends State<AddFriendScreen> {
  final _searchController = TextEditingController();
  List<UserModel> _searchResults = [];
  bool _searching = false;
  String _searchError = '';

  List<DeviceContactUser> _contactSuggestions = [];
  bool _loadingSuggestions = false;

  static bool _isRealPhone(String norm) =>
      norm.isNotEmpty && !RegExp(r'^0+$').hasMatch(norm);

  List<DeviceContactUser> get _nonFriendSuggestions {
    final myUid = widget.user.uid;
    final myNormPhone = Formatters.normalizePhone(widget.user.phone);
    final myEmail = widget.user.email.toLowerCase().trim();
    final friendUids = widget.existingFriends.map((f) => f.uid).toSet();
    final friendPhones = widget.existingFriends
        .map((f) => Formatters.normalizePhone(f.phone))
        .where(_isRealPhone)
        .toSet();

    return _contactSuggestions.where((cu) {
      // 1. Never show oneself
      if (cu.user.uid == myUid) return false;
      final normPhone = Formatters.normalizePhone(cu.user.phone);
      if (_isRealPhone(myNormPhone) && normPhone == myNormPhone) return false;
      if (myEmail.isNotEmpty && cu.user.email.toLowerCase().trim() == myEmail) return false;

      // 2. Never show existing friends
      if (friendUids.contains(cu.user.uid)) return false;
      if (_isRealPhone(normPhone) && friendPhones.contains(normPhone)) return false;

      return true;
    }).toList();
  }

  final Map<String, String> _requestStatus = {}; // uid -> 'idle' | 'loading' | 'sent'

  @override
  void initState() {
    super.initState();
    _loadContactSuggestions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadContactSuggestions() async {
    setState(() => _loadingSuggestions = true);
    final results = await ContactsService.instance.fetchContactUsers(
      widget.user.uid,
      widget.user.phone,
    );
    if (mounted) {
      setState(() {
        _contactSuggestions = results;
        _loadingSuggestions = false;
      });
    }
  }

  Future<void> _handleSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _searching = true;
      _searchError = '';
    });

    try {
      List<UserModel> found = [];
      if (RegExp(r'^\d+$').hasMatch(query)) {
        found = await FirestoreService.instance.searchUsersByPhone(query);
      } else {
        found = await FirestoreService.instance.searchUsersByName(query);
      }

      // Also merge any contact suggestions whose contactName or phone matches query
      final lower = query.toLowerCase();
      final contactMatches = _contactSuggestions.where((c) {
        return c.contactName.toLowerCase().contains(lower) ||
            c.user.name.toLowerCase().contains(lower) ||
            c.user.phone.contains(lower);
      }).map((c) => c.user);

      for (final u in contactMatches) {
        if (!found.any((x) => x.uid == u.uid)) {
          found.add(u);
        }
      }

      final myUid = widget.user.uid;
      final myNormPhone = Formatters.normalizePhone(widget.user.phone);
      final myEmail = widget.user.email.toLowerCase().trim();

      setState(() {
        _searchResults = found.where((u) {
          if (u.uid == myUid) return false;
          final norm = Formatters.normalizePhone(u.phone);
          if (_isRealPhone(myNormPhone) && norm == myNormPhone) return false;
          if (myEmail.isNotEmpty && u.email.toLowerCase().trim() == myEmail) return false;
          return true;
        }).toList();
        if (_searchResults.isEmpty) {
          _searchError = 'No users found.';
        }
        _searching = false;
      });
    } catch (_) {
      setState(() {
        _searching = false;
        _searchError = 'Search failed. Check your connection.';
      });
    }
  }

  Future<void> _sendRequest(UserModel targetUser) async {
    setState(() => _requestStatus[targetUser.uid] = 'loading');

    await FirestoreService.instance.sendFriendRequest(
      widget.user.uid,
      widget.user,
      targetUser.uid,
    );

    setState(() => _requestStatus[targetUser.uid] = 'sent');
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
          'Add Friend',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.textDark : AppColors.textLight,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            // Search Input Row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Enter phone or name…',
                      hintStyle: const TextStyle(color: Color(0xFF999999), fontSize: 14),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      filled: true,
                      fillColor: isDark ? AppColors.cardDark : Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: isDark ? Colors.white : Colors.black, width: 2)),
                    ),
                    onSubmitted: (_) => _handleSearch(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _searching ? null : _handleSearch,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? Colors.white : Colors.black,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  child: _searching
                      ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: isDark ? Colors.black : Colors.white))
                      : const Text('Search', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search Results
            if (_searchError.isNotEmpty) ...[
              Center(
                child: Text(_searchError, style: const TextStyle(color: Color(0xFF888888), fontSize: 13)),
              ),
              const SizedBox(height: 16),
            ],

            if (_searchResults.isNotEmpty) ...[
              Text(
                'Search Results',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.textDark : AppColors.textLight,
                ),
              ),
              const SizedBox(height: 8),
              ..._searchResults.map((u) {
                final match = _contactSuggestions.where((c) => c.user.uid == u.uid).toList();
                final label = match.isNotEmpty ? match.first.contactName : null;
                return _buildUserRow(u, label: label);
              }),
              const Divider(height: 32),
            ],

            // Contacts Suggestions
            Text(
              'People You May Know',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.textDark : AppColors.textLight,
              ),
            ),
            const SizedBox(height: 8),

            if (_loadingSuggestions)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_nonFriendSuggestions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    _contactSuggestions.isEmpty
                        ? 'No contacts found on SpiltPay.'
                        : 'All your contacts on SpiltPay are already friends!',
                    style: const TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
                  ),
                ),
              )
            else
              ..._nonFriendSuggestions.map((cu) => _buildUserRow(cu.user, label: cu.contactName)),
          ],
        ),
      ),
    );
  }

  Widget _buildUserRow(UserModel targetUser, {String? label}) {
    final isFriend = widget.existingFriends.any((f) => f.uid == targetUser.uid);
    final status = _requestStatus[targetUser.uid] ?? (isFriend ? 'friend' : 'idle');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          UserAvatar(
            name: targetUser.name,
            photo: targetUser.photo,
            size: 42,
            showBorder: false,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label ?? targetUser.name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.textDark : AppColors.textLight,
                  ),
                ),
                Text(
                  targetUser.phone,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF888888)),
                ),
              ],
            ),
          ),
          if (status == 'friend')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF8F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('Friends', style: TextStyle(color: AppColors.positiveGreen, fontSize: 12, fontWeight: FontWeight.bold)),
            )
          else if (status == 'sent')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2E1A1A) : const Color(0xFFFFECEE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('Requested', style: TextStyle(color: AppColors.brandRed, fontSize: 12, fontWeight: FontWeight.bold)),
            )
          else if (status == 'loading')
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            ElevatedButton(
              onPressed: () => _sendRequest(targetUser),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? Colors.white : Colors.black,
                foregroundColor: isDark ? Colors.black : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                minimumSize: Size.zero,
              ),
              child: const Text('+ Add', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}
