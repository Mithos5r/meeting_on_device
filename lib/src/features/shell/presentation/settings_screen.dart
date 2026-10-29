import 'package:flutter/material.dart';

import '../../../ui/theme/theme.dart';

/// Settings destination (bottom-nav). No dedicated mockup exists — minimal,
/// informational, within the design language.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Settings',
          style: AppTypography.headlineSm.copyWith(color: AppColors.onSurface),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.paddingMd),
        children: [
          _section(
            icon: Icons.lock_outline,
            iconColor: AppColors.tertiary,
            title: 'Privacy',
            body:
                'Recording, transcription, and analysis run entirely on this '
                'device. No data is uploaded, ever.',
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          _section(
            icon: Icons.wifi_off,
            iconColor: AppColors.tertiary,
            title: 'Offline mode',
            body:
                'The app needs the network only once, to download the local '
                'AI models. Everything after that is air-gapped.',
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          _section(
            icon: Icons.info_outline,
            iconColor: AppColors.primary,
            title: 'About',
            body: 'Meeting On Device • 0.1.0 • Private Ambient Intelligence',
          ),
        ],
      ),
    );
  }

  Widget _section({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String body,
  }) {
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: AppSpacing.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.labelLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
