import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/model/model_service.dart';
import '../../../core/ai/stt_service.dart';

/// Approximate download sizes, in MB (Whisper Tiny f32 / Gemma 4 E2B).
const _kWhisperMB = 151.0;
const _kLlmMB = 2590.0;

class DownloadCheckScreen extends StatefulWidget {
  const DownloadCheckScreen({super.key});

  @override
  State<DownloadCheckScreen> createState() => _DownloadCheckScreenState();
}

class _DownloadCheckScreenState extends State<DownloadCheckScreen> {
  bool llmReady = false;
  bool whisperReady = false;
  bool isChecking = true;
  bool isDownloading = false;
  double llmProgress = 0.0;
  double whisperProgress = 0.0;
  bool llmError = false;
  bool whisperError = false;

  bool get allReady => llmReady && whisperReady;

  @override
  void initState() {
    super.initState();
    _checkModels();
  }

  Future<void> _checkModels() async {
    setState(() => isChecking = true);
    try {
      final llm = await ModelService.instance.isModelInstalled();
      final whisper = await SttService.instance.isInstalled();
      setState(() {
        llmReady = llm;
        whisperReady = whisper;
        isChecking = false;
      });
    } catch (e) {
      setState(() {
        llmReady = false;
        whisperReady = false;
        isChecking = false;
      });
    }
  }

  Future<void> _downloadModels() async {
    setState(() {
      isDownloading = true;
      llmError = false;
      whisperError = false;
    });
    try {
      if (!llmReady) {
        await ModelService.instance.downloadModel(
          onProgress: (progress) {
            setState(() {
              llmProgress = progress / 100.0;
              if (progress >= 100) {
                llmReady = true;
              }
            });
          },
        );
      }
      if (!whisperReady) {
        // Idempotent: skips files already on disk and (re-)sets the model as
        // the active STT model. A stall cancels + retries once, then throws.
        await SttService.instance.install(
          onModelProgress: (progress) {
            if (!mounted) return;
            setState(() {
              whisperProgress = progress / 100.0;
              if (progress >= 100) {
                whisperReady = true;
              }
            });
          },
          onTokenizerProgress: (progress) {
            // Tokenizer (~2 MB) downloads after the model — keep the bar at
            // its highest value instead of jumping backwards.
            if (!mounted) return;
            setState(() {
              final tokenizerProgress = progress / 100.0;
              if (tokenizerProgress > whisperProgress) {
                whisperProgress = tokenizerProgress;
              }
            });
          },
        );
        if (mounted) {
          setState(() {
            whisperReady = true;
            whisperProgress = 1.0;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          // Flag whichever model was still pending when the failure hit.
          if (!llmReady) llmError = true;
          if (!whisperReady) whisperError = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Download failed: $e\nTap "Download Models" to retry.',
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isDownloading = false);
      }
    }
  }

  double get _downloadedMb =>
      (whisperReady ? _kWhisperMB : whisperProgress * _kWhisperMB) +
      (llmReady ? _kLlmMB : llmProgress * _kLlmMB);

  double get _totalMb => _kWhisperMB + _kLlmMB;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.paddingMd),
                child: Column(
                  children: [
                    const SizedBox(height: AppSpacing.spaceMd),
                    _buildEmblem(),
                    const SizedBox(height: AppSpacing.spaceMd),
                    _buildSetupPill(),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(
                      'Setting up local AI',
                      style: AppTypography.headlineLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Text(
                        'Whisper and LiteRT-LM models are downloaded once and saved securely on your device. Audio will never leave your phone.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceXl),
                    _buildOverallProgress(),
                    const SizedBox(height: AppSpacing.spaceLg),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'ACOUSTIC & INTELLIGENCE MODULES',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    ModelDownloadCard(
                      title: 'Speech-to-Text Engine',
                      subtitle: 'Whisper Tiny • 30 s window',
                      icon: Icons.mic,
                      iconBackgroundColor: AppColors.surfaceContainerLow,
                      iconForegroundColor: AppColors.primary,
                      status: whisperError
                          ? ModelDownloadStatus.error
                          : whisperReady
                          ? ModelDownloadStatus.ready
                          : isDownloading
                          ? ModelDownloadStatus.downloading
                          : ModelDownloadStatus.pending,
                      progress: whisperProgress,
                      sizeText: whisperError
                          ? 'Download failed'
                          : whisperReady
                          ? '151 MB / 151 MB'
                          : '${(whisperProgress * _kWhisperMB).toInt()} MB / 151 MB',
                    ),
                    const SizedBox(height: AppSpacing.spaceMd),
                    ModelDownloadCard(
                      title: 'Local Reasoning LLM',
                      subtitle: 'LiteRT-LM Gemma 4 E2B',
                      icon: Icons.psychology,
                      iconBackgroundColor: AppColors.secondaryFixed,
                      iconForegroundColor: AppColors.secondary,
                      status: llmError
                          ? ModelDownloadStatus.error
                          : llmReady
                          ? ModelDownloadStatus.ready
                          : isDownloading
                          ? ModelDownloadStatus.downloading
                          : ModelDownloadStatus.pending,
                      progress: llmProgress,
                      sizeText: llmError
                          ? 'Download failed'
                          : llmReady
                          ? '2.59 GB / 2.59 GB'
                          : '${(llmProgress * _kLlmMB).toInt()} MB / 2590 MB',
                    ),
                    const SizedBox(height: AppSpacing.spaceLg),
                    _buildStorageProfile(),
                  ],
                ),
              ),
            ),
            _buildBottomPanel(),
          ],
        ),
      ),
    );
  }

  Widget _buildEmblem() {
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceContainerHigh,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: const Icon(
              Icons.security,
              size: 42,
              color: AppColors.primary,
            ),
          ),
          Positioned(
            bottom: -4,
            right: -4,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.tertiary,
                border: Border.all(color: AppColors.background, width: 2),
              ),
              child: const Icon(
                Icons.verified_user,
                size: 16,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetupPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHighest,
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
          const Icon(Icons.shield_outlined, size: 14, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            'Local AI Engine Setup',
            style: AppTypography.labelMd.copyWith(color: AppColors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildOverallProgress() {
    final fraction = allReady
        ? 1.0
        : (_downloadedMb / _totalMb).clamp(0.0, 1.0);
    return Container(
      width: double.infinity,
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
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.downloading, size: 20, color: AppColors.primary),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Text(
                  'Overall Progress',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '${_downloadedMb.toInt()} MB / ${_totalMb.toInt()} MB '
                '(${(fraction * 100).toInt()}%)',
                style: AppTypography.labelMd.copyWith(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          ClipRRect(
            borderRadius: AppRounded.borderRadiusFull,
            child: SizedBox(
              height: 10,
              child: Stack(
                children: [
                  Container(color: AppColors.surfaceContainerHigh),
                  FractionallySizedBox(
                    widthFactor: fraction,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary,
                            AppColors.primaryContainer,
                            AppColors.secondaryContainer,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt, size: 14, color: AppColors.tertiary),
                  const SizedBox(width: 4),
                  Text(
                    'Local NVMe Encrypted Storage',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (isDownloading && !allReady)
                Text(
                  'Est. remaining: ${_estimateRemaining()}',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _estimateRemaining() {
    final remainingMb = _totalMb - _downloadedMb;
    if (remainingMb <= 0) return '0s';
    // Assume a conservative 8 MB/s on-device storage download speed.
    final seconds = (remainingMb / 8).ceil();
    if (seconds < 60) return '${seconds}s';
    return '${(seconds / 60).ceil()} min';
  }

  Widget _buildStorageProfile() {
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storage, size: 16, color: AppColors.primary),
              const SizedBox(width: AppSpacing.spaceSm),
              Text(
                'Storage & Performance Profile',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.paddingSm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: AppRounded.borderRadiusLg,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'REQUIRED LOCAL STORAGE',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      '~2.74 GB Total',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                Text(
                  'Whisper STT (151 MB) + LiteRT-LM Gemma 4 E2B (2.59 GB) '
                  'saved to encrypted on-device storage.',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.paddingSm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: AppRounded.borderRadiusLg,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.speed, size: 18, color: AppColors.tertiary),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Device Chipset Speed',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Local AI execution depends directly on your device chipset. A typical 30-second audio clip processes in roughly 4–6 seconds.',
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
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPanel() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.paddingMd,
        AppSpacing.spaceSm,
        AppSpacing.paddingMd,
        AppSpacing.paddingLg,
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: allReady
                  ? () => context.go('/')
                  : isDownloading
                  ? null
                  : _downloadModels,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryContainer,
                foregroundColor: AppColors.onPrimary,
                disabledBackgroundColor: AppColors.surfaceContainer,
                disabledForegroundColor: AppColors.onSurfaceVariant,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRounded.borderRadiusXl,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    allReady ? 'Continue to App' : 'Download Models',
                    style: AppTypography.labelLg.copyWith(
                      color: isDownloading
                          ? AppColors.onSurfaceVariant
                          : AppColors.onPrimary,
                    ),
                  ),
                  if (allReady) ...[
                    const SizedBox(width: AppSpacing.spaceXs),
                    const Icon(Icons.arrow_forward, size: 18),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            allReady
                ? '100% Offline & Private • No Remote Cloud Storage'
                : 'Wi-Fi download recommended for first run',
            style: AppTypography.bodySm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (allReady) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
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
                  const Icon(
                    Icons.lock_outline,
                    size: 15,
                    color: AppColors.tertiary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '100% Offline & Private • No Remote Cloud Storage',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.tertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
