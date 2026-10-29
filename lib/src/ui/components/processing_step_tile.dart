import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum ProcessingStepStatus { pending, inProgress, completed }

/// One pipeline stage as an independent card (mockup style: white surface,
/// radius 12, shadow-sm — no timeline connector):
/// - completed: `#6FFBBE` indicator + filled check `#005236`
/// - in-progress: `#8455EF` indicator + white spinner
/// - pending: `schedule` icon `#737686` on `#E2E7FF`
/// with a right-aligned status chip ("Done • 1.2 s" / "Processing 68%" /
/// "Queued").
class ProcessingStepTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final ProcessingStepStatus status;
  final String? statusChip;

  const ProcessingStepTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.status,
    this.statusChip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildIndicator(),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.labelLg.copyWith(
                    color: status == ProcessingStepStatus.pending
                        ? AppColors.onSurfaceVariant
                        : AppColors.onSurface,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.spaceXs),
                  Text(
                    subtitle!,
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (statusChip != null) ...[
            const SizedBox(width: AppSpacing.spaceSm),
            _buildStatusChip(statusChip!),
          ],
        ],
      ),
    );
  }

  Widget _buildIndicator() {
    switch (status) {
      case ProcessingStepStatus.pending:
        return Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surfaceContainerHigh,
          ),
          child: const Icon(Icons.schedule, color: AppColors.outline, size: 20),
        );
      case ProcessingStepStatus.inProgress:
        return Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.secondaryContainer,
          ),
          child: const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
        );
      case ProcessingStepStatus.completed:
        return Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.tertiaryFixed,
          ),
          child: const Icon(
            Icons.check_circle,
            color: AppColors.onTertiaryFixedVariant,
            size: 20,
          ),
        );
    }
  }

  Widget _buildStatusChip(String text) {
    final Color foreground;
    final Color background;
    switch (status) {
      case ProcessingStepStatus.completed:
        foreground = AppColors.tertiary;
        background = AppColors.tertiaryFixed.withValues(alpha: 0.6);
      case ProcessingStepStatus.inProgress:
        foreground = AppColors.onSecondaryContainer;
        background = AppColors.secondaryFixedDim.withValues(alpha: 0.5);
      case ProcessingStepStatus.pending:
        foreground = AppColors.onSurfaceVariant;
        background = AppColors.surfaceContainerHigh;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRounded.borderRadiusFull,
      ),
      child: Text(
        text,
        style: AppTypography.labelSm.copyWith(color: foreground),
      ),
    );
  }
}
