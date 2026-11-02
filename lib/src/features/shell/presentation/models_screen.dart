import 'package:flutter/material.dart';

import '../../../ui/theme/theme.dart';
import '../../../core/ai/stt_service.dart';
import '../../../core/model/model_service.dart';

/// Installed local models overview (bottom-nav destination). No dedicated
/// mockup exists — kept minimal and neutral within the design language.
class ModelsScreen extends StatefulWidget {
  const ModelsScreen({super.key});

  @override
  State<ModelsScreen> createState() => _ModelsScreenState();
}

class _ModelsScreenState extends State<ModelsScreen> {
  bool _whisperInstalled = false;
  bool _llmInstalled = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final whisper = await SttService.instance.isInstalled();
    final llm = await ModelService.instance.isModelInstalled();
    if (mounted) {
      setState(() {
        _whisperInstalled = whisper;
        _llmInstalled = llm;
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Models',
          style: AppTypography.headlineSm.copyWith(color: AppColors.onSurface),
        ),
      ),
      body: _checking
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.paddingMd),
              children: [
                _modelCard(
                  icon: Icons.mic,
                  iconBackgroundColor: AppColors.surfaceContainerLow,
                  iconForegroundColor: AppColors.primary,
                  title: 'Whisper Base',
                  subtitle: 'Speech-to-text • 30 s window • 99 languages',
                  size: '290 MB',
                  installed: _whisperInstalled,
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                _modelCard(
                  icon: Icons.psychology,
                  iconBackgroundColor: AppColors.secondaryFixed,
                  iconForegroundColor: AppColors.secondary,
                  title: 'Gemma 4 E2B',
                  subtitle: 'Local reasoning LLM • LiteRT-LM • 2048 context',
                  size: '2.59 GB',
                  installed: _llmInstalled,
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.paddingMd),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRounded.borderRadiusXl,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: AppColors.tertiary,
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Text(
                          'Models live in encrypted on-device storage. They never sync, upload, or phone home.',
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _modelCard({
    required IconData icon,
    required Color iconBackgroundColor,
    required Color iconForegroundColor,
    required String title,
    required String subtitle,
    required String size,
    required bool installed,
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
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBackgroundColor,
              borderRadius: AppRounded.borderRadiusLg,
            ),
            child: Icon(icon, size: 20, color: iconForegroundColor),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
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
                  subtitle,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: installed
                      ? AppColors.tertiaryContainer.withValues(alpha: 0.2)
                      : AppColors.surfaceContainerHigh,
                  borderRadius: AppRounded.borderRadiusFull,
                ),
                child: Text(
                  installed ? 'Ready' : 'Missing',
                  style: AppTypography.labelSm.copyWith(
                    color: installed
                        ? AppColors.tertiary
                        : AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                size,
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
}
