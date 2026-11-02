import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../../core/utils/avatar_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/friend_model.dart';
import '../../../../data/models/message_model.dart';
import '../../../../data/models/user_model.dart';

class SplitCard extends StatefulWidget {
  final MessageModel message;
  final bool isMe;
  final bool settled;
  final String timeStr;
  final String? status; // 'seen', 'sent', or null
  final List<FriendModel> friends;
  final UserModel user;
  final FriendModel partner;
  final VoidCallback? onEdit;
  final VoidCallback? onRequestDelete;
  final VoidCallback onLongPress;

  const SplitCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.settled,
    required this.timeStr,
    this.status,
    this.friends = const [],
    required this.user,
    required this.partner,
    this.onEdit,
    this.onRequestDelete,
    required this.onLongPress,
  });

  @override
  State<SplitCard> createState() => _SplitCardState();
}

class _SplitCardState extends State<SplitCard> {
  bool _showActions = false;
  List<SplitItem> _items = [];
  bool _itemsFetched = false;

  @override
  void initState() {
    super.initState();
    _items = List.from(widget.message.items);
    if (_items.isEmpty && widget.message.splitDocId != null && widget.message.splitDocId!.isNotEmpty) {
      _fetchItemsFromSplitDoc();
    }
  }

  @override
  void didUpdateWidget(covariant SplitCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.message.items.isNotEmpty) {
      _items = List.from(widget.message.items);
    } else if (!_itemsFetched && widget.message.splitDocId != null && widget.message.splitDocId!.isNotEmpty) {
      _fetchItemsFromSplitDoc();
    }
  }

  Future<void> _fetchItemsFromSplitDoc() async {
    _itemsFetched = true;
    try {
      final doc = await FirebaseFirestore.instance.collection('splits').doc(widget.message.splitDocId).get();
      if (doc.exists && mounted) {
        final data = doc.data();
        final rawItems = data?['items'];
        if (rawItems is List && rawItems.isNotEmpty) {
          final fetched = <SplitItem>[];
          for (final i in rawItems) {
            try {
              fetched.add(SplitItem.fromMap(i));
            } catch (_) {}
          }
          if (fetched.isNotEmpty && mounted) {
            setState(() {
              _items = fetched;
            });
          }
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final double total = msg.total ?? 0.0;
    final double myShare = msg.myShare ?? (total / (msg.allParticipants.isNotEmpty ? msg.allParticipants.length : 2));

    return Align(
      alignment: widget.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () {
          widget.onLongPress();
          setState(() => _showActions = !_showActions);
        },
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          width: 270,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: widget.settled
                ? (isDark ? const Color(0xFF0A2A1A) : const Color(0xFFF0FAF4))
                : (isDark ? const Color(0xFF1A1A2E) : Colors.white),
            borderRadius: BorderRadius.circular(16),
            border: Border(
              left: BorderSide(
                color: widget.settled
                    ? const Color(0xFF27AE60)
                    : (isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA)),
                width: 4,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🧾', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isMe ? 'You created a split' : '${msg.senderName} created a split',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFFF0F0FF) : const Color(0xFF1A1A2E),
                          ),
                        ),
                        if (msg.splitName != null && msg.splitName!.isNotEmpty)
                          ShaderMask(
                            shaderCallback: (bounds) => const LinearGradient(
                              colors: [Color(0xFF667EEA), Color(0xFFA78BFA)],
                            ).createShader(bounds),
                            child: Text(
                              msg.splitName!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.settled)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4F7E7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '✓ Settled',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF27AE60),
                        ),
                      ),
                    ),
                  if (_showActions && widget.isMe && widget.onEdit != null && !widget.settled)
                    GestureDetector(
                      onTap: () {
                        setState(() => _showActions = false);
                        widget.onEdit!();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF252540) : const Color(0xFFF0F0F0),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('✏️', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Participants Avatars + Names
              if (msg.allParticipants.isNotEmpty) ...[
                Row(
                  children: [
                    _buildParticipantAvatars(msg.allParticipants, isDark),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        msg.allParticipants.join(', '),
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? const Color(0xFF9999BB) : const Color(0xFF888888),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],

              // Items list if any
              if (_items.isNotEmpty) ...[
                Divider(height: 1, color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFF0F0F0)),
                const SizedBox(height: 6),
                for (final item in _items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? const Color(0xFF9999BB) : const Color(0xFF555555),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          Formatters.currency(item.price),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFF9999BB) : const Color(0xFF555555),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
              ],

              // Total Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? const Color(0xFF9999BB) : const Color(0xFF555555),
                    ),
                  ),
                  Text(
                    Formatters.currency(total),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFFF0F0FF) : const Color(0xFF1A1A2E),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // Your share highlighted container
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF252540) : const Color(0xFFEEF0FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Your share',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                      ),
                    ),
                    Text(
                      Formatters.currency(myShare),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                      ),
                    ),
                  ],
                ),
              ),

              // Note
              if (msg.note != null && msg.note!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A35) : const Color(0xFFF0F4FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '💬 ${msg.note}',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                    ),
                  ),
                ),
              ],

              // Request Delete Button (shown when !isMe and long-pressed)
              if (_showActions && !widget.isMe && widget.onRequestDelete != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() => _showActions = false);
                      widget.onRequestDelete!();
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFF5576C), width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text(
                      '🗑 Request Delete',
                      style: TextStyle(
                        color: Color(0xFFF5576C),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 6),
              // Time and read receipts row
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    widget.timeStr,
                    style: TextStyle(
                      fontSize: 10,
                      color: isDark ? const Color(0xFF6666AA) : const Color(0xFFBBBBBB),
                    ),
                  ),
                  if (widget.isMe && widget.status != null) ...[
                    const SizedBox(width: 3),
                    Text(
                      widget.status == 'seen' ? '✓✓' : '✓',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: widget.status == 'seen'
                            ? const Color(0xFF43E97B)
                            : (isDark ? const Color(0xFF6666AA) : const Color(0xFFAAAAAA)),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildParticipantAvatars(List<String> names, bool isDark) {
    const double size = 22.0;
    final displayed = names.take(5).toList();

    return SizedBox(
      height: size,
      child: Stack(
        children: [
          for (int i = 0; i < displayed.length; i++)
            Positioned(
              left: i * 14.0,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                    width: 2,
                  ),
                ),
                child: UserAvatar(
                  name: displayed[i],
                  photo: _findPhoto(displayed[i]),
                  size: size - 4,
                  showBorder: false,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String? _findPhoto(String name) {
    if (name == 'You') return widget.user.photo;
    if (name == widget.partner.name) return widget.partner.photo;
    final match = widget.friends.where((f) => f.name == name).firstOrNull;
    return match?.photo;
  }
}
