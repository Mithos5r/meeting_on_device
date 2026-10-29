import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum AppButtonVariant { primary, secondary, success }

/// Design-system button: 48 px tall, radius 12, label-lg text.
///
/// Variants per the component-kit mockup: primary `#2563EB` bg / white text,
/// secondary `#F2F3FF` bg / `#8455EF` text, success `#007D55` bg / white text.
/// Disabled uses `#EAEDFF` / `#434655`. While loading the label stays visible
/// beside the spinner.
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
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => _getBackgroundColor(states, isDisabled),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => _getForegroundColor(states, isDisabled),
          ),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppRounded.borderRadiusXl),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.paddingLg),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading) ...[
              SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _getForegroundColor(const {}, isDisabled),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
            ] else if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: AppSpacing.spaceSm),
            ],
            Text(
              text,
              style: AppTypography.labelLg.copyWith(
                color: _getForegroundColor(const {}, isDisabled),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getBackgroundColor(Set<WidgetState> states, bool isDisabled) {
    if (isDisabled) return AppColors.surfaceContainer;
    final pressed = states.contains(WidgetState.pressed);
    switch (variant) {
      case AppButtonVariant.primary:
        return pressed
            ? AppColors.primaryCoreHover
            : AppColors.primaryContainer;
      case AppButtonVariant.secondary:
        return AppColors.surfaceContainerLow;
      case AppButtonVariant.success:
        return AppColors.tertiaryContainer;
    }
  }

  Color _getForegroundColor(Set<WidgetState> states, bool isDisabled) {
    if (isDisabled) return AppColors.onSurfaceVariant;
    switch (variant) {
      case AppButtonVariant.primary:
        return AppColors.onPrimary;
      case AppButtonVariant.secondary:
        return AppColors.secondaryContainer;
      case AppButtonVariant.success:
        return AppColors.onPrimary;
    }
  }
}
