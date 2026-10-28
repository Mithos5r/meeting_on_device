import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum ChatBubbleType { user, ai }

class ChatBubble extends StatelessWidget {
  final String message;
  final ChatBubbleType type;
  final DateTime? timestamp;

  const ChatBubble({
    super.key,
    required this.message,
    required this.type,
    this.timestamp,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = type == ChatBubbleType.user;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          left: isUser ? AppSpacing.spaceXl : 0,
          right: isUser ? 0 : AppSpacing.spaceXl,
          bottom: AppSpacing.spaceMd,
        ),
        padding: const EdgeInsets.all(AppSpacing.paddingMd),
        decoration: BoxDecoration(
          color: isUser ? AppColors.blueBg : AppColors.lilacBg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: Border.all(
            color: isUser
                ? AppColors.primaryCore.withValues(alpha: 0.2)
                : AppColors.intelligenceLilac.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            if (timestamp != null) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              Text(
                _formatTime(timestamp!),
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
