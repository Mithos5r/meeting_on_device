import 'package:flutter/material.dart';

import 'audio_waveform_widget.dart';
import '../theme/theme.dart';

/// Meeting list card per the meetings-dashboard mockup: date + language pills,
/// 2-line title, engine tag chips, "Local Synthesis" preview box, action-item
/// pill (real count) and a mini waveform sparkline before the chevron.
class MeetingCard extends StatelessWidget {
  final String title;
  final DateTime dateTime;

  /// Total duration in minutes (shown inside the date pill).
  final int durationMinutes;

  /// Whisper language code ('auto', 'en', 'es', …).
  final String language;

  /// Engine tag, e.g. "Whisper Tiny + Gemma 4".
  final String modelTag;

  final String preview;

  /// Number of action items; `< 0` renders "No pending follow-ups".
  final int actionCount;

  final VoidCallback onTap;
  final VoidCallback? onMoreTap;

  const MeetingCard({
    super.key,
    required this.title,
    required this.dateTime,
    required this.durationMinutes,
    required this.language,
    required this.modelTag,
    required this.preview,
    required this.actionCount,
    required this.onTap,
    this.onMoreTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: AppRounded.borderRadiusXl,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRounded.borderRadiusXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.spaceSm,
                    runSpacing: 4,
                    children: [_datePill(), _languagePill()],
                  ),
                ),
                if (onMoreTap != null)
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: onMoreTap,
                      icon: const Icon(
                        Icons.more_vert,
                        size: 18,
                        color: AppColors.outline,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: AppTypography.headlineSm.copyWith(
                color: AppColors.onSurface,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: 4,
              children: [_modelTag(), _verifiedChip()],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: AppRounded.borderRadiusLg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 14,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Local Synthesis',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    preview,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: _actionPill()),
                const SizedBox(width: AppSpacing.spaceSm),
                const WaveformSparkline(),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.outline,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _datePill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: AppRounded.borderRadiusFull,
      ),
      child: Text(
        '${_relativeDate()} • ${_time12h()}'
        '${durationMinutes > 0 ? ' ($durationMinutes min)' : ''}',
        style: AppTypography.labelSm.copyWith(
          color: AppColors.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _languagePill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed,
        borderRadius: AppRounded.borderRadiusFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.language,
            size: 11,
            color: AppColors.onSecondaryFixed,
          ),
          const SizedBox(width: 2),
          Text(
            _languageLabel,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSecondaryFixed,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modelTag() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primaryFixed,
        borderRadius: AppRounded.borderRadiusMd,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt, size: 12, color: AppColors.onPrimaryFixed),
          const SizedBox(width: 2),
          Text(
            modelTag,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onPrimaryFixed,
            ),
          ),
        ],
      ),
    );
  }

  Widget _verifiedChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: AppRounded.borderRadiusMd,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_user, size: 12, color: AppColors.tertiary),
          const SizedBox(width: 2),
          Text(
            'Local int8 Quantized',
            style: AppTypography.labelSm.copyWith(color: AppColors.tertiary),
          ),
        ],
      ),
    );
  }

  Widget _actionPill() {
    if (actionCount <= 0) {
      return Text(
        'No pending follow-ups',
        style: AppTypography.labelSm.copyWith(color: AppColors.outline),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed,
        borderRadius: AppRounded.borderRadiusFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_circle,
            size: 13,
            color: AppColors.onSecondaryFixedVariant,
          ),
          const SizedBox(width: 4),
          Text(
            '$actionCount Action item${actionCount == 1 ? '' : 's'}',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSecondaryFixedVariant,
            ),
          ),
        ],
      ),
    );
  }

  String get _languageLabel => switch (language.toLowerCase()) {
    'auto' => 'Auto',
    'en' => 'English (US)',
    'es' => 'Spanish (ES)',
    'fr' => 'French (FR)',
    'de' => 'German (DE)',
    'it' => 'Italian (IT)',
    'pt' => 'Portuguese (PT)',
    _ => language.toUpperCase(),
  };

  String _relativeDate() {
    final now = DateTime.now();
    final local = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final today = DateTime(now.year, now.month, now.day);
    final difference = today.difference(local).inDays;
    if (difference == 0) return 'Today';
    if (difference == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dateTime.month - 1]} ${dateTime.day}';
  }

  String _time12h() {
    final hour = dateTime.hour == 0
        ? 12
        : dateTime.hour > 12
        ? dateTime.hour - 12
        : dateTime.hour;
    final suffix = dateTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour:${dateTime.minute.toString().padLeft(2, '0')} $suffix';
  }
}
