import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum ChatBubbleType { user, ai }

/// Chat bubble per the meeting-details mockup:
/// - user: solid `#004AC6`, white text, radius 16 with a small tail corner,
///   timestamp white @75 % inside the bubble.
/// - AI: white surface, `#131B2E` text, optional "Local LLM" header with a
///   response-time chip and an optional source-citation footer.
class ChatBubble extends StatelessWidget {
  final String message;
  final ChatBubbleType type;
  final DateTime? timestamp;

  /// AI only: small chip after the "Local LLM" header, e.g. "0.8s".
  final String? responseTime;

  /// AI only: source citation, e.g. "Sourced from Minute 06:14 - 07:02".
  final String? sourceNote;

  const ChatBubble({
    super.key,
    required this.message,
    required this.type,
    this.timestamp,
    this.responseTime,
    this.sourceNote,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = type == ChatBubbleType.user;
    final maxWidth = MediaQuery.of(context).size.width * 0.85;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: EdgeInsets.only(
          left: isUser ? AppSpacing.spaceXl : 0,
          right: isUser ? 0 : AppSpacing.spaceXl,
          bottom: AppSpacing.spaceMd,
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? AppColors.primary : AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          boxShadow: isUser
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser) _buildAiHeader(),
            Text(
              message,
              style: AppTypography.bodyMd.copyWith(
                color: isUser ? AppColors.onPrimary : AppColors.onSurface,
              ),
            ),
            if (sourceNote != null) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              Row(
                children: [
                  Icon(
                    Icons.history_edu,
                    size: 14,
                    color: AppColors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      sourceNote!,
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (timestamp != null) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  _formatTime(timestamp!),
                  style: AppTypography.labelSm.copyWith(
                    color: isUser
                        ? Colors.white.withValues(alpha: 0.75)
                        : AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAiHeader() {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceXs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome, size: 16, color: AppColors.secondary),
          const SizedBox(width: 4),
          Text(
            'Local LLM',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.secondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (responseTime != null) ...[
            const SizedBox(width: AppSpacing.spaceXs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerHigh,
                borderRadius: AppRounded.borderRadiusFull,
              ),
              child: Text(
                responseTime!,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
