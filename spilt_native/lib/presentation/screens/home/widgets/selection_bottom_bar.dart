import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/avatar_utils.dart';
import '../../../../data/models/friend_model.dart';

class SelectionBottomBar extends StatelessWidget {
  final List<FriendModel> selectedFriends;
  final VoidCallback onCreateSplit;

  const SelectionBottomBar({
    super.key,
    required this.selectedFriends,
    required this.onCreateSplit,
  });

  @override
  Widget build(BuildContext context) {
    final hasSelection = selectedFriends.isNotEmpty;

    return Center(
      child: Container(
        height: 52,
        constraints: const BoxConstraints(minWidth: 160, maxWidth: 320),
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: AppColors.gradientStart.withValues(alpha: 0.5),
              blurRadius: 28,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onCreateSplit,
            borderRadius: BorderRadius.circular(26),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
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
                          for (int i = 0; i < selectedFriends.take(4).length; i++)
                            Align(
                              widthFactor: 0.7,
                              child: UserAvatar(
                                name: selectedFriends[i].name,
                                photo: selectedFriends[i].photo,
                                size: 24,
                                showBorder: true,
                              ),
                            ),
                          if (selectedFriends.length > 4)
                            Container(
                              width: 24,
                              height: 24,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFE8ECFF),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '+${selectedFriends.length - 4}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gradientStart,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Text(
                    'Create Split',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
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
