import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum PrivacyBadgeVariant { offline, airGapped, activeMonitor }

/// Compact privacy pill. Variants per the component-kit mockup:
/// - [PrivacyBadgeVariant.offline]: `#007D55` bg / `#BDFFDB` text, lock icon.
/// - [PrivacyBadgeVariant.airGapped]: cell-tower icon, "Air-Gapped" tone.
/// - [PrivacyBadgeVariant.activeMonitor]: pulsing status dot + shield icon.
class PrivacyBadge extends StatefulWidget {
  final String text;
  final PrivacyBadgeVariant variant;

  const PrivacyBadge({
    super.key,
    this.text = '100% Offline & Private',
    this.variant = PrivacyBadgeVariant.offline,
  });

  @override
  State<PrivacyBadge> createState() => _PrivacyBadgeState();
}

class _PrivacyBadgeState extends State<PrivacyBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    duration: const Duration(seconds: 2),
    vsync: this,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMonitor = widget.variant == PrivacyBadgeVariant.activeMonitor;
    final icon = switch (widget.variant) {
      PrivacyBadgeVariant.airGapped => Icons.cell_tower,
      PrivacyBadgeVariant.activeMonitor => Icons.security,
      PrivacyBadgeVariant.offline => Icons.lock_outline,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceSm,
        vertical: AppSpacing.spaceXs,
      ),
      decoration: BoxDecoration(
        color: AppColors.tertiaryContainer,
        borderRadius: AppRounded.borderRadiusFull,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isMonitor)
            FadeTransition(
              opacity: Tween(begin: 0.4, end: 1.0).animate(
                CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
              ),
              child: Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.only(right: AppSpacing.spaceXs),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.onTertiaryContainer,
                ),
              ),
            )
          else ...[
            Icon(icon, size: 14, color: AppColors.onTertiaryContainer),
            const SizedBox(width: AppSpacing.spaceXs),
          ],
          Text(
            widget.text,
            style: AppTypography.labelMd.copyWith(
              color: AppColors.onTertiaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}
