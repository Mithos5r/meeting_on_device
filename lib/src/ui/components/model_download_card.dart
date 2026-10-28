import 'package:flutter/material.dart';
import '../theme/theme.dart';

enum ModelDownloadStatus { pending, downloading, ready, error }

class ModelDownloadCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final ModelDownloadStatus status;
  final double progress; // 0.0 to 1.0
  final String? sizeText;

  const ModelDownloadCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.status,
    this.progress = 0.0,
    this.sizeText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRounded.borderRadiusXl,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.headlineSm.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    Text(
                      subtitle,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusIcon(),
            ],
          ),
          if (status == ModelDownloadStatus.downloading) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            ClipRRect(
              borderRadius: AppRounded.borderRadiusFull,
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: AppColors.surfaceContainerHigh,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.primaryCore,
                ),
                minHeight: 8,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  sizeText ?? '${(progress * 100).toInt()}%',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  status.name.toUpperCase(),
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primaryCore,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusIcon() {
    switch (status) {
      case ModelDownloadStatus.pending:
        return Container(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerHigh,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.download_outlined,
            color: AppColors.textSecondary,
            size: 20,
          ),
        );
      case ModelDownloadStatus.downloading:
        return Container(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          decoration: BoxDecoration(
            color: AppColors.blueBg,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.downloading,
            color: AppColors.primaryCore,
            size: 20,
          ),
        );
      case ModelDownloadStatus.ready:
        return Container(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          decoration: BoxDecoration(
            color: AppColors.greenBg,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check_circle_outline,
            color: AppColors.airGappedGreen,
            size: 20,
          ),
        );
      case ModelDownloadStatus.error:
        return Container(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          decoration: BoxDecoration(
            color: AppColors.errorContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.error_outline,
            color: AppColors.error,
            size: 20,
          ),
        );
    }
  }
}
