import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

class MoneyRequestCard extends StatefulWidget {
  final MessageModel message;
  final bool isMe;
  final String timeStr;
  final String? status; // 'seen', 'sent', or null
  final VoidCallback? onRequestDelete;
  final VoidCallback onLongPress;

  const MoneyRequestCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.timeStr,
    this.status,
    this.onRequestDelete,
    required this.onLongPress,
  });

  @override
  State<MoneyRequestCard> createState() => _MoneyRequestCardState();
}

class _MoneyRequestCardState extends State<MoneyRequestCard> {
  bool _showActionBtn = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = widget.message.amount ?? 0.0;
    final note = widget.message.note;

    return Align(
      alignment: widget.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () {
          widget.onLongPress();
          if (!widget.isMe && widget.onRequestDelete != null) {
            setState(() => _showActionBtn = !_showActionBtn);
          }
        },
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          width: 250,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              left: BorderSide(
                color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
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
              // Top badge row
              Row(
                children: [
                  Text(
                    '₹',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF252540) : const Color(0xFFEEF0FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      widget.isMe ? 'YOU REQUESTED' : 'REQUESTING',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Large bold amount
              Text(
                Formatters.currency(amount),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: isDark ? const Color(0xFFF0F0FF) : const Color(0xFF1A1A2E),
                ),
              ),

              // Note in quotes
              if (note != null && note.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF252540) : const Color(0xFFF5F6FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '"$note"',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 4),
              // Subtitle
              Text(
                widget.isMe
                    ? 'from ${widget.message.receiverName ?? 'friend'}'
                    : '${widget.message.senderName} is asking you',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? const Color(0xFF6666AA) : const Color(0xFFAAAAAA),
                ),
              ),

              // Long-press reveal button
              if (_showActionBtn && !widget.isMe && widget.onRequestDelete != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() => _showActionBtn = false);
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
}
