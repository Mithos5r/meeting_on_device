import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';

class PrivacyInfoScreen extends StatelessWidget {
  const PrivacyInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.paddingLg),
          child: Column(
            children: [
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(AppSpacing.paddingXl),
                decoration: BoxDecoration(
                  color: AppColors.greenBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.shield_outlined,
                  size: 80,
                  color: AppColors.airGappedGreen,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceXl),
              Text(
                'Your Privacy is Absolute',
                style: AppTypography.displayLg.copyWith(
                  color: AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.spaceLg),
              Column(
                children: [
                  _buildBulletPoint(
                    Icons.check_circle,
                    'Zero data leaves your device',
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                  _buildBulletPoint(
                    Icons.wifi_off,
                    'No internet connection required during processing',
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                  _buildBulletPoint(
                    Icons.speed,
                    'Local processing may take a few moments depending on hardware capability',
                  ),
                ],
              ),
              const Spacer(),
              AppButton(
                text: 'Get Started',
                onPressed: () => context.go(AppRouter.home),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBulletPoint(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: AppColors.airGappedGreen,
          size: 24,
        ),
        const SizedBox(width: AppSpacing.spaceMd),
        Expanded(
          child: Text(
            text,
            style: AppTypography.bodyLg.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
