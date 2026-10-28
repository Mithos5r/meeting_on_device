import 'package:flutter/material.dart';
import '../theme/theme.dart';

class PrivacyBadge extends StatelessWidget {
  final String text;

  const PrivacyBadge({
    super.key,
    this.text = '100% Offline & Private',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceSm,
        vertical: AppSpacing.spaceXs,
      ),
      decoration: BoxDecoration(
        color: AppColors.greenBg,
        borderRadius: AppRounded.borderRadiusFull,
        border: Border.all(
          color: AppColors.airGappedGreen.withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline,
            size: 14,
            color: AppColors.airGappedGreen,
          ),
          const SizedBox(width: AppSpacing.spaceXs),
          Text(
            text,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.airGappedGreen,
              letterSpacing: 0.05,
            ),
          ),
        ],
      ),
    );
  }
}
