import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/avatar_utils.dart';
import '../../../../data/models/friend_model.dart';

class SelectionBottomBar extends StatelessWidget {
  final List<FriendModel> selectedFriends;
  final VoidCallback onCreateSplit;

  static const MethodChannel _audioChannel = MethodChannel('com.spiltapp/share');

  const SelectionBottomBar({
    super.key,
    required this.selectedFriends,
    required this.onCreateSplit,
  });

  void _handleTap() {
    // Play crisp mechanical click sound as requested
    _audioChannel.invokeMethod('playClickSound').catchError((_) {});
    onCreateSplit();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSelection = selectedFriends.isNotEmpty;

    // Dark theme: White button with black text. Light theme: Black button with white text.
    final btnBg = isDark ? Colors.white : Colors.black;
    final btnText = isDark ? Colors.black : Colors.white;

    return Center(
      child: Container(
        height: 52,
        constraints: const BoxConstraints(minWidth: 160, maxWidth: 320),
        decoration: BoxDecoration(
          color: btnBg,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.2),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _handleTap,
            borderRadius: BorderRadius.circular(26),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasSelection) ...[
                    // Avatar stack
                    SizedBox(
                      height: 28,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < selectedFriends.take(3).length; i++)
                            Align(
                              widthFactor: 0.7,
                              child: UserAvatar(
                                name: selectedFriends[i].name,
                                photo: selectedFriends[i].photo,
                                size: 24,
                                showBorder: true,
                              ),
                            ),
                          if (selectedFriends.length > 3)
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark ? const Color(0xFFDDDDDD) : const Color(0xFF333333),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '+${selectedFriends.length - 3}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.black : Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'CREATE ',
                          style: TextStyle(
                            color: btnText,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const TextSpan(
                          text: 'SPLIT',
                          style: TextStyle(
                            color: AppColors.brandRed,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
