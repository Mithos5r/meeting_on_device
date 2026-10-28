import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum AppButtonVariant { primary, secondary, success }

class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final IconData? icon;

  const AppButton({
    super.key,
    required this.text,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null || isLoading;

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: isDisabled ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _getBackgroundColor(isDisabled),
          foregroundColor: _getForegroundColor(isDisabled),
          disabledBackgroundColor: AppColors.outlineVariant,
          disabledForegroundColor: AppColors.textSecondary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRounded.borderRadiusMd,
            side: _getBorderSide(isDisabled),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.paddingLg),
        ),
        child: isLoading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _getForegroundColor(isDisabled),
                  ),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: AppSpacing.spaceSm),
                  ],
                  Text(
                    text,
                    style: AppTypography.labelLg.copyWith(
                      color: _getForegroundColor(isDisabled),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Color _getBackgroundColor(bool isDisabled) {
    if (isDisabled) return AppColors.outlineVariant;
    switch (variant) {
      case AppButtonVariant.primary:
        return AppColors.primaryCore;
      case AppButtonVariant.secondary:
        return AppColors.lilacBg;
      case AppButtonVariant.success:
        return AppColors.airGappedGreen;
    }
  }

  Color _getForegroundColor(bool isDisabled) {
    if (isDisabled) return AppColors.textSecondary;
    switch (variant) {
      case AppButtonVariant.primary:
        return AppColors.onPrimary;
      case AppButtonVariant.secondary:
        return AppColors.intelligenceLilac;
      case AppButtonVariant.success:
        return AppColors.onPrimary;
    }
  }

  BorderSide _getBorderSide(bool isDisabled) {
    if (isDisabled) return BorderSide.none;
    switch (variant) {
      case AppButtonVariant.primary:
      case AppButtonVariant.success:
        return BorderSide.none;
      case AppButtonVariant.secondary:
        return BorderSide(
          color: AppColors.intelligenceLilac.withValues(alpha: 0.2),
        );
    }
  }
}
