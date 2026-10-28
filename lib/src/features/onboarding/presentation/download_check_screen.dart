import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';

class DownloadCheckScreen extends StatefulWidget {
  const DownloadCheckScreen({super.key});

  @override
  State<DownloadCheckScreen> createState() => _DownloadCheckScreenState();
}

class _DownloadCheckScreenState extends State<DownloadCheckScreen> {
  bool whisperReady = false;
  bool llmReady = false;
  bool isDownloading = false;

  bool get allReady => whisperReady && llmReady;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.paddingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.spaceXl),
              Text(
                'Setting up local AI',
                style: AppTypography.displayLg.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              Text(
                'Models are saved directly on your device for complete privacy',
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceXl),
              ModelDownloadCard(
                title: 'Speech-to-Text Whisper Engine',
                subtitle: 'Whisper Tiny - 39 MB',
                status: whisperReady
                    ? ModelDownloadStatus.ready
                    : isDownloading
                        ? ModelDownloadStatus.downloading
                        : ModelDownloadStatus.pending,
                progress: whisperReady ? 1.0 : 0.3,
                sizeText: whisperReady ? '39 MB / 39 MB' : '12 MB / 39 MB',
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              ModelDownloadCard(
                title: 'Local LLM Engine',
                subtitle: 'LiteRT-LM - 140 MB',
                status: llmReady
                    ? ModelDownloadStatus.ready
                    : ModelDownloadStatus.pending,
                progress: llmReady ? 1.0 : 0.0,
                sizeText: llmReady ? '140 MB / 140 MB' : '0 MB / 140 MB',
              ),
              const SizedBox(height: AppSpacing.spaceLg),
              if (isDownloading)
                Column(
                  children: [
                    ClipRRect(
                      borderRadius: AppRounded.borderRadiusFull,
                      child: LinearProgressIndicator(
                        value: 0.15,
                        backgroundColor: AppColors.surfaceContainerHigh,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.primaryCore,
                        ),
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(
                      'Overall Progress: 15%',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              const Spacer(),
              AppButton(
                text: allReady ? 'Continue' : 'Download Models',
                onPressed: allReady
                    ? () => context.go(AppRouter.privacyInfo)
                    : () {
                        setState(() {
                          isDownloading = true;
                        });
                        // Simulate download
                        Future.delayed(const Duration(seconds: 2), () {
                          if (mounted) {
                            setState(() {
                              whisperReady = true;
                            });
                          }
                        });
                        Future.delayed(const Duration(seconds: 4), () {
                          if (mounted) {
                            setState(() {
                              llmReady = true;
                              isDownloading = false;
                            });
                          }
                        });
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
