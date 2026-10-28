import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../providers/onboarding_provider.dart';

class PrivacyInfoScreen extends ConsumerWidget {
  const PrivacyInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            child: Column(
              children: [
                // Hero section
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.paddingLg),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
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
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.surfaceWhite,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.shield_outlined,
                              size: 64,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.spaceXs,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.tertiaryContainer,
                                borderRadius: AppRounded.borderRadiusFull,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 14,
                                    color: AppColors.onTertiaryContainer,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    'Local',
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.onTertiaryContainer,
                                      letterSpacing: 0.05,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.spaceMd),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.paddingMd,
                          vertical: AppSpacing.spaceXs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: AppRounded.borderRadiusFull,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.airGappedGreen,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.spaceXs),
                            Text(
                              'Cryptographically Sandboxed',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.airGappedGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.spaceSm),
                      Text(
                        'Your Privacy is Absolute',
                        style: AppTypography.headlineLg.copyWith(
                          color: AppColors.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.spaceXs),
                      Text(
                        'Complete ambient meeting intelligence that never touches the cloud or external servers.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ZERO-TRUST GUARANTEES',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.textSecondary,
                        letterSpacing: 0.05,
                      ),
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.verified_user,
                          size: 12,
                          color: AppColors.airGappedGreen,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Air-Gapped',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.airGappedGreen,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                _buildGuaranteeCard(
                  Icons.phonelink_lock_outlined,
                  'Zero Data Leaves Device',
                  'All audio recordings, transcripts, and embeddings stay strictly inside isolated, sandboxed local application storage.',
                  AppColors.primaryCore,
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                _buildGuaranteeCard(
                  Icons.airplanemode_active_outlined,
                  'Airplane-Mode Ready',
                  'No cellular data, Wi-Fi, or internet connection required. Turn off all networking and summarize with total confidence.',
                  AppColors.intelligenceLilac,
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                _buildGuaranteeCard(
                  Icons.memory_outlined,
                  'On-Device NPU Processing',
                  'Quantized Whisper acoustic models and lightweight LLMs run directly on your smartphone\'s dedicated neural silicon.',
                  AppColors.primaryContainer,
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.paddingMd),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    borderRadius: AppRounded.borderRadiusXl,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppColors.primaryCore,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hardware Speed Notice',
                              style: AppTypography.labelLg.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Local AI execution depends directly on your device chipset. A typical 30-second audio clip processes in roughly 4–6 seconds.',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.paddingMd),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRounded.borderRadiusXl,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.tertiaryContainer,
                        ),
                        child: Icon(
                          Icons.verified,
                          color: AppColors.onTertiaryContainer,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Strict Local Isolation',
                              style: AppTypography.labelLg.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              'Socket permissions blocked',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spaceSm,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: AppRounded.borderRadiusFull,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.airGappedGreen,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Enforced',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.airGappedGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () async {
                      await ref
                          .read(onboardingProvider.notifier)
                          .completeOnboarding();
                      if (context.mounted) {
                        context.go(AppRouter.downloadCheck);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: AppColors.onPrimary,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRounded.borderRadiusXl,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Get Started',
                          style: AppTypography.labelLg.copyWith(
                            color: AppColors.onPrimary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.spaceXs),
                        const Icon(Icons.arrow_forward, size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.paddingMd,
                    vertical: AppSpacing.spaceSm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    borderRadius: AppRounded.borderRadiusFull,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.security,
                        size: 14,
                        color: AppColors.airGappedGreen,
                      ),
                      const SizedBox(width: AppSpacing.spaceXs),
                      Text(
                        '100% Offline & Verified Sandbox',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGuaranteeCard(
    IconData icon,
    String title,
    String description,
    Color iconColor,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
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
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: AppRounded.borderRadiusLg,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: AppSpacing.spaceMd),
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
                const SizedBox(height: 2),
                Text(
                  description,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.textSecondary,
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
