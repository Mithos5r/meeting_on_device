import 'package:flutter/material.dart';
import '../theme/theme.dart';

enum ProcessingStepStatus { pending, inProgress, completed }

class ProcessingStepTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final ProcessingStepStatus status;
  final bool isLast;

  const ProcessingStepTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.status,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              _buildIndicator(),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
                    color: status == ProcessingStepStatus.completed
                        ? AppColors.airGappedGreen
                        : AppColors.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.spaceMd),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: isLast ? 0 : AppSpacing.spaceLg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.bodyLg.copyWith(
                      color: status == ProcessingStepStatus.pending
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                      fontWeight: status == ProcessingStepStatus.inProgress
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: AppSpacing.spaceXs),
                    Text(
                      subtitle!,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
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
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surfaceContainerHigh,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.outline,
              ),
            ),
          ),
        );
      case ProcessingStepStatus.inProgress:
        return Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.lilacBg,
            border: Border.all(color: AppColors.intelligenceLilac),
          ),
          child: const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppColors.intelligenceLilac,
                ),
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
            color: AppColors.airGappedGreen,
          ),
          child: const Icon(
            Icons.check,
            color: Colors.white,
            size: 18,
          ),
        );
    }
  }
}
