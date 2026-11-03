import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum ModelDownloadStatus { pending, downloading, ready, error }

/// Model download card per the mockups: leading 36 px icon box, label-lg
/// title + body-sm subtitle, pill status chip, 6 px progress bar rendered in
/// EVERY state (ready = full tertiary bar) and a per-state footer row.
class ModelDownloadCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final ModelDownloadStatus status;
  final double progress; // 0.0 to 1.0
  final String? sizeText;

  /// Leading icon box (e.g. [Icons.mic] for STT, [Icons.psychology] for LLM).
  final IconData icon;
  final Color iconBackgroundColor;
  final Color iconForegroundColor;

  /// Downloading-state footer right side, e.g. "12.4 MB/s".
  final String? speedText;

  /// Ready/queued-state footer right side (defaults: "Cached Locally" chip /
  /// "Awaiting LLM slot").
  final String? footerNote;

  /// Pending-state chip label and footer (default "Queued"). Lets OPTIONAL
  /// models read as "Optional" instead of queued-for-download — an optional
  /// model never downloads until its own action is tapped.
  final String? pendingLabel;

  const ModelDownloadCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.status,
    this.progress = 0.0,
    this.sizeText,
    required this.icon,
    required this.iconBackgroundColor,
    required this.iconForegroundColor,
    this.speedText,
    this.footerNote,
    this.pendingLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBackgroundColor,
                  borderRadius: AppRounded.borderRadiusLg,
                ),
                child: Icon(icon, size: 20, color: iconForegroundColor),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.labelLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    Text(
                      subtitle,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              _buildStatusChip(),
            ],
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          ClipRRect(
            borderRadius: AppRounded.borderRadiusFull,
            child: LinearProgressIndicator(
              value: _barValue,
              backgroundColor: AppColors.surfaceContainerHigh,
              valueColor: AlwaysStoppedAnimation<Color>(_barColor),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                sizeText ?? _defaultSizeText,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              _buildFooterRight(),
            ],
          ),
        ],
      ),
    );
  }

  double get _barValue => switch (status) {
    ModelDownloadStatus.ready => 1.0,
    ModelDownloadStatus.downloading => progress.clamp(0.0, 1.0),
    ModelDownloadStatus.pending => 0.0,
    ModelDownloadStatus.error => progress.clamp(0.0, 1.0),
  };

  Color get _barColor => switch (status) {
    ModelDownloadStatus.ready => AppColors.tertiary,
    ModelDownloadStatus.downloading => AppColors.secondaryContainer,
    ModelDownloadStatus.pending => AppColors.primaryContainer,
    ModelDownloadStatus.error => AppColors.error,
  };

  String get _defaultSizeText => switch (status) {
    ModelDownloadStatus.ready => 'Download complete',
    ModelDownloadStatus.downloading => '${(progress * 100).toInt()}%',
    ModelDownloadStatus.pending => '0 MB',
    ModelDownloadStatus.error => 'Download failed',
  };

  Widget _buildStatusChip() {
    switch (status) {
      case ModelDownloadStatus.ready:
        return _chip(
          background: AppColors.tertiaryContainer.withValues(alpha: 0.2),
          foreground: AppColors.tertiary,
          icon: Icons.check_circle,
          label: 'Ready',
        );
      case ModelDownloadStatus.downloading:
        return _chip(
          background: AppColors.secondaryFixed,
          foreground: AppColors.onSecondaryFixed,
          label: 'Downloading',
          spinner: true,
        );
      case ModelDownloadStatus.pending:
        return _chip(
          background: AppColors.surfaceContainerHigh,
          foreground: AppColors.onSurfaceVariant,
          icon: pendingLabel == null ? Icons.schedule : null,
          label: pendingLabel ?? 'Queued',
        );
      case ModelDownloadStatus.error:
        return _chip(
          background: AppColors.errorContainer,
          foreground: AppColors.onErrorContainer,
          icon: Icons.error_outline,
          label: 'Error',
        );
    }
  }

  Widget _chip({
    required Color background,
    required Color foreground,
    required String label,
    IconData? icon,
    bool spinner = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRounded.borderRadiusFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (spinner)
            SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                valueColor: AlwaysStoppedAnimation<Color>(foreground),
              ),
            )
          else if (icon != null)
            Icon(icon, size: 13, color: foreground)
          else
            const SizedBox.shrink(),
          const SizedBox(width: 4),
          Text(label, style: AppTypography.labelSm.copyWith(color: foreground)),
        ],
      ),
    );
  }

  Widget _buildFooterRight() {
    if (status == ModelDownloadStatus.downloading && speedText != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.speed, size: 13, color: AppColors.secondary),
          const SizedBox(width: 2),
          Text(
            speedText!,
            style: AppTypography.labelMd.copyWith(color: AppColors.secondary),
          ),
        ],
      );
    }
    if (status == ModelDownloadStatus.ready && footerNote == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerHigh,
          borderRadius: AppRounded.borderRadiusSm,
        ),
        child: Text(
          'Cached Locally',
          style: AppTypography.labelSm.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
      );
    }
    return Text(
      footerNote ?? pendingLabel ?? 'Queued',
      style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
    );
  }
}
