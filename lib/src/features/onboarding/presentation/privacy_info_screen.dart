import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../providers/onboarding_provider.dart';

class PrivacyInfoScreen extends ConsumerWidget {
  const PrivacyInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.paddingMd,
            AppSpacing.spaceSm,
            AppSpacing.paddingMd,
            AppSpacing.paddingLg,
          ),
          child: Column(
            children: [
              // Hero section
              _buildHero(),
              const SizedBox(height: AppSpacing.spaceLg),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'ZERO-TRUST GUARANTEES',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user,
                        size: 12,
                        color: AppColors.tertiary,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        'Air-Gapped',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.tertiary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              _buildGuaranteeCard(
                icon: Icons.phonelink_lock_outlined,
                title: 'Zero Data Leaves Device',
                description: 'All audio recordings, transcripts, and embeddings stay strictly inside isolated, sandboxed local application storage.',
                iconBackgroundColor: AppColors.surfaceContainerHigh,
                iconColor: AppColors.primary,
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              _buildGuaranteeCard(
                icon: Icons.airplanemode_active_outlined,
                title: 'Airplane-Mode Ready',
                description: 'No cellular data, Wi-Fi, or internet connection required. Turn off all networking and summarize with total confidence.',
                iconBackgroundColor: AppColors.secondaryFixed,
                iconColor: AppColors.secondary,
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              _buildGuaranteeCard(
                icon: Icons.memory_outlined,
                title: 'On-Device NPU Processing',
                description: 'Quantized Whisper acoustic models and lightweight LLMs run directly on your smartphone\'s dedicated neural silicon.',
                iconBackgroundColor: AppColors.surfaceVariant,
                iconColor: AppColors.primaryContainer,
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              _buildHardwareNotice(),
              const SizedBox(height: AppSpacing.spaceMd),
              _buildIsolationRow(),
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
                      context.go('/');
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
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: AppRounded.borderRadiusFull,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.security, size: 14, color: AppColors.tertiary),
                    const SizedBox(width: 6),
                    Text(
                      '100% Offline & Verified Sandbox',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.spaceXl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.paddingLg),
      clipBehavior: Clip.antiAlias,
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
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Soft ambient auras, clipped by the hero.
          Positioned(
            top: -48,
            left: -48,
            child: _aura(AppColors.secondaryFixed.withValues(alpha: 0.6)),
          ),
          Positioned(
            top: -48,
            right: -48,
            child: _aura(AppColors.tertiaryFixed.withValues(alpha: 0.5)),
          ),
          Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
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
                      color: AppColors.onSurface,
                    ),
                  ),
                  Positioned(
                    bottom: -8,
                    right: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.spaceXs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.tertiaryContainer,
                        borderRadius: AppRounded.borderRadiusFull,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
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
                            'LOCAL',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.onTertiaryContainer,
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
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PulsingDot(size: 8, color: AppColors.tertiary),
                    const SizedBox(width: AppSpacing.spaceXs),
                    Text(
                      'Cryptographically Sandboxed',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.tertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              Text(
                'Your Privacy is Absolute',
                style: AppTypography.headlineLg.copyWith(
                  color: AppColors.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  'Complete ambient meeting intelligence that never touches the cloud or external servers.',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _aura(Color color) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
      child: Container(width: 160, height: 160, color: color),
    );
  }

  Widget _buildHardwareNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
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
          Icon(Icons.info_outline, color: AppColors.primary, size: 20),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hardware Speed Notice',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Local AI execution depends directly on your device chipset. A typical 30-second audio clip processes in roughly 4–6 seconds.',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    height: 19.5 / 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIsolationRow() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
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
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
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
                    color: AppColors.onSurface,
                  ),
                ),
                Text(
                  'Socket permissions blocked',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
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
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PulsingDot(size: 8, color: AppColors.tertiary),
                const SizedBox(width: 4),
                Text(
                  'ENFORCED',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.tertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuaranteeCard({
    required IconData icon,
    required String title,
    required String description,
    required Color iconBackgroundColor,
    required Color iconColor,
  }) {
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
              color: iconBackgroundColor,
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
                    color: AppColors.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    height: 19.5 / 12,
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
