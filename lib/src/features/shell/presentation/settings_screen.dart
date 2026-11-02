import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../core/router/app_router.dart';
import '../../../core/storage/app_reset.dart';
import '../../meeting/providers/meeting_provider.dart';
import '../../onboarding/providers/onboarding_provider.dart';

/// Settings destination (bottom-nav). No dedicated mockup exists — minimal,
/// informational, within the design language — plus the destructive
/// "delete all content" zone.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _wiping = false;

  Future<void> _confirmAndWipe() async {
    if (_wiping) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete all content?'),
        content: const Text(
          'This permanently removes:\n\n'
          '• All meetings, notes and transcripts\n'
          '• All audio recordings\n'
          '• The downloaded AI models — speech-to-text and LLM, default or '
          'custom (they must be downloaded again)\n'
          '• All app preferences, including the transcription language\n\n'
          'The app then restarts into its initial setup screen, as if it '
          'was just installed. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _wiping = true);
    try {
      await AppReset.wipeAll();
      // Fresh in-memory state, the deterministic way: reload the meetings
      // from the now-empty store (NOT ref.invalidate — Riverpod re-runs
      // build() on the SAME notifier instance, and a provider refresh
      // mid-navigation left the app in a broken state once already), and
      // put the onboarding flag back to false so the router redirect
      // enforces the fresh-install flow from the privacy screen.
      await ref.read(meetingProvider.notifier).loadMeetings();
      await ref.read(onboardingProvider.notifier).resetOnboarding();
      if (mounted) {
        context.go(AppRouter.privacyInfo);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _wiping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete everything: $e')),
        );
      }
    }
  }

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
          const SizedBox(height: AppSpacing.spaceLg),
          _dangerSection(),
        ],
      ),
    );
  }

  /// Destructive zone: full wipe of everything the app has stored.
  Widget _dangerSection() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: AppRounded.borderRadiusXl,
        border: Border.all(color: AppColors.errorContainer),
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
          Icon(Icons.delete_forever, size: 20, color: AppColors.error),
          const SizedBox(width: AppSpacing.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delete all content',
                  style: AppTypography.labelLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Meetings, notes, audio, downloaded models and preferences. '
                  'Restores the app to a fresh install.',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          if (_wiping)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            TextButton(
              onPressed: _confirmAndWipe,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.error,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text('Delete'),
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
