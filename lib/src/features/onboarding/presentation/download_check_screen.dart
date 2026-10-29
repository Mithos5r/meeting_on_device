import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/model/model_service.dart';
import '../../../core/ai/stt_service.dart';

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
    setState(() => isDownloading = true);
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
        // the active STT model.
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Download failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            child: Column(
              children: [
                const SizedBox(height: AppSpacing.spaceLg),
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.surfaceContainerHigh,
                  ),
                  child: Icon(
                    Icons.security,
                    size: 40,
                    color: AppColors.primaryCore,
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                Text(
                  'Setting up local AI',
                  style: AppTypography.headlineLg.copyWith(
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                Text(
                  'Whisper and LiteRT-LM models are downloaded once and saved securely on your device. Audio will never leave your phone.',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.spaceXl),
                if (isDownloading || (!llmReady || !whisperReady))
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.paddingMd),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRounded.borderRadiusXl,
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Overall Progress',
                              style: AppTypography.labelLg.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              allReady
                                  ? '100%'
                                  : '${((llmProgress + whisperProgress) / 2 * 100).toInt()}%',
                              style: AppTypography.labelLg.copyWith(
                                color: AppColors.primaryCore,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.spaceSm),
                        ClipRRect(
                          borderRadius: AppRounded.borderRadiusFull,
                          child: LinearProgressIndicator(
                            value: allReady
                                ? 1.0
                                : (llmProgress + whisperProgress) / 2,
                            backgroundColor: AppColors.surfaceContainerHigh,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primaryCore,
                            ),
                            minHeight: 8,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.spaceLg),
                ModelDownloadCard(
                  title: 'Speech-to-Text Engine',
                  subtitle: 'Whisper Tiny',
                  status: whisperReady
                      ? ModelDownloadStatus.ready
                      : isDownloading
                      ? ModelDownloadStatus.downloading
                      : ModelDownloadStatus.pending,
                  progress: whisperProgress,
                  sizeText: whisperReady
                      ? '151 MB / 151 MB'
                      : '${(whisperProgress * 151).toInt()} MB / 151 MB',
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                ModelDownloadCard(
                  title: 'Local Reasoning LLM',
                  subtitle: 'LiteRT-LM Gemma 4 E2B',
                  status: llmReady
                      ? ModelDownloadStatus.ready
                      : isDownloading
                      ? ModelDownloadStatus.downloading
                      : ModelDownloadStatus.pending,
                  progress: llmProgress,
                  sizeText: llmReady
                      ? '2.59 GB / 2.59 GB'
                      : '${(llmProgress * 2590).toInt()} MB / 2590 MB',
                ),
                const SizedBox(height: AppSpacing.spaceXl),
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
                      backgroundColor: allReady
                          ? AppColors.primaryContainer
                          : AppColors.primaryCore,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.outlineVariant,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRounded.borderRadiusXl,
                      ),
                    ),
                    child: Text(
                      allReady ? 'Continue to App' : 'Download Models',
                      style: AppTypography.labelLg.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                Text(
                  allReady
                      ? '100% Offline & Private • No Remote Cloud Storage'
                      : 'Wi-Fi download recommended for first run',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
