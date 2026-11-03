import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../ui/theme/theme.dart';
import '../../../core/model/whisper_languages.dart';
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

  /// Default transcription language for NEW recordings. Shares the exact
  /// preference (and picker model) with the record screen — the record
  /// screen's pill overrides per recording, this sets the default.
  WhisperLanguage _language = kWhisperLanguages.first;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(kRecordingLanguagePrefKey);
    if (code != null && mounted) {
      setState(() => _language = whisperLanguageFor(code));
    }
  }

  Future<void> _saveLanguage(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kRecordingLanguagePrefKey, code);
  }

  Future<void> _pickLanguage() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Text(
                'Transcription language',
                style: AppTypography.headlineSm.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Used when transcribing new recordings. Auto uses the '
                "device's language.",
                style: AppTypography.bodySm,
              ),
            ),
            // Flexible + shrinkWrap: sizes to content when it fits, scrolls
            // when the options exceed the sheet's max height (7 tiles + a
            // header overflow a non-scrollable Column by ~44 px).
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final language in kWhisperLanguages)
                    ListTile(
                      title: Text(language.label),
                      leading: Icon(
                        language.code == _language.code
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: AppColors.primary,
                      ),
                      onTap: () {
                        setState(() => _language = language);
                        _saveLanguage(language.code);
                        Navigator.pop(sheetContext);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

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
          _languageSection(),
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

  /// Transcription language: tappable section that opens the picker sheet.
  /// Shares the preference with the record screen — Settings sets the
  /// default, the record-screen pill overrides per recording.
  Widget _languageSection() {
    return GestureDetector(
      onTap: _pickLanguage,
      child: Container(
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
          children: [
            const Icon(
              Icons.record_voice_over,
              size: 20,
              color: AppColors.primary,
            ),
            const SizedBox(width: AppSpacing.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Transcription language',
                    style: AppTypography.labelLg.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_language.label} • default for new recordings',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.onSurfaceVariant,
            ),
          ],
        ),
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
