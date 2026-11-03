import 'dart:io';

import 'package:flutter/material.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/ai/embedder_service.dart';
import '../../../core/ai/retrieval_service.dart';
import '../../../core/ai/stt_service.dart';
import '../../../core/downloads/http_model_downloader.dart';
import '../../../core/model/embedder_model_config.dart';
import '../../../core/model/model_config.dart';
import '../../../core/model/model_preferences.dart';
import '../../../core/model/model_service.dart';
import '../../../core/model/whisper_model_config.dart';

/// Local models manager (bottom-nav destination): the active STT/LLM, the
/// bundled alternatives (Whisper Base/Tiny, Gemma), and custom models from
/// direct HuggingFace file URLs. Every switch follows the same flow:
/// download → validate → activate → remove the previous model's file.
class ModelsScreen extends StatefulWidget {
  const ModelsScreen({super.key});

  @override
  State<ModelsScreen> createState() => _ModelsScreenState();
}

class _ModelsScreenState extends State<ModelsScreen> {
  String? _activeSttFile;
  String _llmFileName = kDefaultModel.fileName;
  bool _llmInstalled = false;
  bool _tinyOnDisk = false;
  bool _baseOnDisk = false;
  bool _embedderInstalled = false;
  bool _checking = true;

  /// Label of the swap operation in flight; null = idle.
  String? _op;
  int _progress = 0;
  String? _error;

  bool get _sttBusy => _op == 'stt';
  bool get _llmBusy => _op == 'llm';
  bool get _embedderBusy => _op == 'embedder';
  bool get _anyBusy => _op != null;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final activeStt = await SttService.instance.installedModelFileName();
    final llm = ModelService.instance;
    final llmInstalled = await llm.isModelInstalled();
    final embedderInstalled = await EmbedderService.instance.isInstalled();
    final dir = await appModelsDirectory();
    final tinyOnDisk = await isHealthyModelFile(
      File('${dir.path}/${kWhisperModel.legacyTinyFileName}'),
    );
    final baseOnDisk = await isHealthyModelFile(
      File('${dir.path}/${kWhisperModel.modelFileName}'),
    );
    if (!mounted) return;
    setState(() {
      _activeSttFile = activeStt;
      _llmFileName = llm.config.fileName;
      _llmInstalled = llmInstalled;
      _embedderInstalled = embedderInstalled;
      _tinyOnDisk = tinyOnDisk;
      _baseOnDisk = baseOnDisk;
      _checking = false;
    });
  }

  // ---------------------------------------------------------------------
  // Swap operations.
  // ---------------------------------------------------------------------

  /// Both models coexist (disk + memory) until the new one activates —
  /// the user must confirm that before a multi-GB download starts.
  Future<bool> _confirmSwap(String title, String detail) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(
          'Until the switch finishes, the current model and the new one '
          'coexist on disk and in memory — the new file downloads '
          'completely before the old one is removed.\n\n$detail',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _swapStt({
    required String modelUrl,
    required String tokenizerUrl,
    required String confirmDetail,
  }) async {
    if (_anyBusy) return;
    final confirmed = await _confirmSwap(
      'Switch Speech-to-Text model?',
      confirmDetail,
    );
    if (!confirmed) return;

    setState(() {
      _op = 'stt';
      _progress = 0;
      _error = null;
    });
    try {
      await SttService.instance.swapTo(
        modelUrl: modelUrl,
        tokenizerUrl: tokenizerUrl,
        onModelProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onTokenizerProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      final isDefault =
          modelUrl == kWhisperModel.modelUrl &&
          tokenizerUrl == kWhisperModel.tokenizerUrl;
      await ModelPreferences.setSttUrls(
        model: isDefault ? null : modelUrl,
        tokenizer: isDefault ? null : tokenizerUrl,
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Switch failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _op = null;
          _progress = 0;
        });
      }
      await _check();
    }
  }

  Future<void> _swapLlm({
    required ModelConfig config,
    required String confirmDetail,
  }) async {
    if (_anyBusy) return;
    final confirmed = await _confirmSwap(
      'Switch reasoning LLM?',
      confirmDetail,
    );
    if (!confirmed) return;

    setState(() {
      _op = 'llm';
      _progress = 0;
      _error = null;
    });
    try {
      await ModelService.instance.swapTo(
        config,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      final isDefault = config.fileName == kDefaultModel.fileName;
      await ModelPreferences.setLlmUrl(isDefault ? null : config.url);
    } catch (e) {
      if (mounted) setState(() => _error = 'Switch failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _op = null;
          _progress = 0;
        });
      }
      await _check();
    }
  }

  // ---------------------------------------------------------------------
  // Embedder (optional, additive — powers semantic search in Ask AI).
  // ---------------------------------------------------------------------

  Future<void> _installEmbedder() async {
    if (_anyBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Install EmbeddingGemma 2?'),
        content: Text(
          'A ${kEmbedderModel.sizeLabel} on-device embedding model that '
          'upgrades Ask AI to semantic search (understanding paraphrases, '
          'not just keywords). It coexists with the other models and only '
          'uses memory while searching.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _op = 'embedder';
      _progress = 0;
      _error = null;
    });
    try {
      await EmbedderService.instance.install(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Install failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _op = null;
          _progress = 0;
        });
      }
      await _check();
    }
  }

  Future<void> _uninstallEmbedder() async {
    if (_anyBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove EmbeddingGemma 2?'),
        content: const Text(
          'Ask AI falls back to keyword search (still on-device, still '
          'grounded in the transcript).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _op = 'embedder';
      _error = null;
    });
    try {
      await EmbedderService.instance.uninstall();
      // Semantic vectors cached for open chats are invalid without the
      // embedder — drop them (lexical indexes rebuild instantly).
      RetrievalService.instance.clearCache();
    } catch (e) {
      if (mounted) setState(() => _error = 'Remove failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _op = null;
          _progress = 0;
        });
      }
      await _check();
    }
  }

  // ---------------------------------------------------------------------
  // Custom model forms.
  // ---------------------------------------------------------------------

  /// Direct HuggingFace file-link validation (public repos only — no
  /// token support, by decision).
  String? _validateHfFileUrl(String url, String extension) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.isScheme('https')) {
      return 'Enter a valid HTTPS URL';
    }
    if (uri.host != 'huggingface.co') {
      return 'Only huggingface.co links are supported';
    }
    if (!uri.path.contains('/resolve/main/')) {
      return 'Must be a direct file link: …/resolve/main/<file>';
    }
    if (!uri.path.toLowerCase().endsWith(extension)) {
      return 'The file must be a $extension';
    }
    return null;
  }

  Future<({String model, String tokenizer})?> _showCustomSttForm() async {
    final modelController = TextEditingController(text: kWhisperModel.modelUrl);
    final tokenizerController = TextEditingController(
      text: kWhisperModel.tokenizerUrl,
    );
    String? error;

    return showModalBottomSheet<({String model, String tokenizer})>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            void submit() {
              final modelError = _validateHfFileUrl(
                modelController.text,
                '.tflite',
              );
              final tokenizerError = _validateHfFileUrl(
                tokenizerController.text,
                '.json',
              );
              if (modelError != null || tokenizerError != null) {
                setSheetState(() => error = modelError ?? tokenizerError);
                return;
              }
              Navigator.pop(sheetContext, (
                model: modelController.text.trim(),
                tokenizer: tokenizerController.text.trim(),
              ));
            }

            return Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.paddingMd,
                right: AppSpacing.paddingMd,
                top: AppSpacing.paddingLg,
                bottom:
                    MediaQuery.of(sheetContext).viewInsets.bottom +
                    AppSpacing.paddingLg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Custom Speech-to-Text',
                    style: AppTypography.headlineSm.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),
                  Text(
                    'Direct HuggingFace file links (resolve/main/…), public '
                    'repos only. Fields are pre-filled with the bundled '
                    'model as an example.',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                  TextField(
                    controller: modelController,
                    autofocus: true,
                    inputFormatters: [DeadKeySanitizingFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Model URL (.tflite)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                  TextField(
                    controller: tokenizerController,
                    inputFormatters: [DeadKeySanitizingFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Tokenizer URL (tokenizer.json)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(
                      error!,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.spaceMd),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      TextButton(onPressed: submit, child: const Text('Add')),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<String?> _showCustomLlmForm() async {
    final controller = TextEditingController(text: kDefaultModel.url);
    String? error;

    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            void submit() {
              final urlError = _validateHfFileUrl(controller.text, '.litertlm');
              if (urlError != null) {
                setSheetState(() => error = urlError);
                return;
              }
              Navigator.pop(sheetContext, controller.text.trim());
            }

            return Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.paddingMd,
                right: AppSpacing.paddingMd,
                top: AppSpacing.paddingLg,
                bottom:
                    MediaQuery.of(sheetContext).viewInsets.bottom +
                    AppSpacing.paddingLg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Custom reasoning LLM',
                    style: AppTypography.headlineSm.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),
                  Text(
                    'Direct HuggingFace file link to a Gemma-family '
                    '.litertlm export (resolve/main/…), public repos only. '
                    'Pre-filled with the bundled model as an example.',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    inputFormatters: [DeadKeySanitizingFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Model URL (.litertlm)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(
                      error!,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.spaceMd),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      TextButton(onPressed: submit, child: const Text('Add')),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ---------------------------------------------------------------------
  // UI.
  // ---------------------------------------------------------------------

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
                _sectionLabel('SPEECH-TO-TEXT'),
                const SizedBox(height: AppSpacing.spaceSm),
                _sttBaseCard(),
                const SizedBox(height: AppSpacing.spaceMd),
                _sttTinyCard(),
                const SizedBox(height: AppSpacing.spaceMd),
                _sttCustomCard(),
                const SizedBox(height: AppSpacing.spaceLg),
                _sectionLabel('REASONING LLM'),
                const SizedBox(height: AppSpacing.spaceSm),
                _llmGemmaCard(),
                const SizedBox(height: AppSpacing.spaceMd),
                _llmCustomCard(),
                const SizedBox(height: AppSpacing.spaceLg),
                _sectionLabel('SEARCH'),
                const SizedBox(height: AppSpacing.spaceSm),
                _embedderCard(),
                const SizedBox(height: AppSpacing.spaceLg),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.paddingMd),
                    decoration: BoxDecoration(
                      color: AppColors.errorContainer.withValues(alpha: 0.3),
                      borderRadius: AppRounded.borderRadiusLg,
                    ),
                    child: Text(
                      _error!,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                ],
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

  Widget _sectionLabel(String label) {
    return Text(
      label,
      style: AppTypography.labelSm.copyWith(
        color: AppColors.onSurfaceVariant,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }

  // ------------------------- STT cards -------------------------

  Widget _sttBaseCard() {
    final active = _activeSttFile == kWhisperModel.modelFileName;
    return _modelCard(
      icon: Icons.mic,
      iconBackgroundColor: AppColors.surfaceContainerLow,
      iconForegroundColor: AppColors.primary,
      title: 'Whisper Base (default)',
      subtitle: 'Speech-to-text • 30 s window • 99 languages',
      size: kWhisperModel.sizeLabel,
      status: _sttBusy
          ? _progressBox()
          : active
          ? _activeChip()
          : _actionChip(
              _baseOnDisk ? 'Switch (on disk)' : 'Download & switch',
              _anyBusy
                  ? null
                  : () => _swapStt(
                      modelUrl: kWhisperModel.modelUrl,
                      tokenizerUrl: kWhisperModel.tokenizerUrl,
                      confirmDetail:
                          'Whisper Base, ${kWhisperModel.sizeLabel}, '
                          'multilingual.',
                    ),
            ),
    );
  }

  Widget _sttTinyCard() {
    final active = _activeSttFile == kWhisperModel.legacyTinyFileName;
    return _modelCard(
      icon: Icons.mic_none,
      iconBackgroundColor: AppColors.surfaceContainerLow,
      iconForegroundColor: AppColors.onSurfaceVariant,
      title: 'Whisper Tiny',
      subtitle: 'Lighter • less robust on long recordings',
      size: '151 MB',
      status: _sttBusy
          ? _progressBox()
          : active
          ? _activeChip()
          : _actionChip(
              _tinyOnDisk ? 'Switch (on disk)' : 'Download & switch',
              _anyBusy
                  ? null
                  : () => _swapStt(
                      modelUrl: kWhisperModel.legacyTinyUrl,
                      tokenizerUrl: kWhisperModel.tokenizerUrl,
                      confirmDetail:
                          'Whisper Tiny, 151 MB — lighter but '
                          'less accurate, especially on long or non-English '
                          'audio.',
                    ),
            ),
    );
  }

  Widget _sttCustomCard() {
    final customActive =
        _activeSttFile != null &&
        _activeSttFile != kWhisperModel.modelFileName &&
        _activeSttFile != kWhisperModel.legacyTinyFileName;

    if (!customActive) {
      return _modelCard(
        icon: Icons.add_link,
        iconBackgroundColor: AppColors.surfaceContainerLow,
        iconForegroundColor: AppColors.onSurfaceVariant,
        title: 'Custom STT',
        subtitle: 'Any Whisper .tflite + tokenizer from HuggingFace',
        size: 'HF file',
        status: _actionChip(
          'Add URL',
          _anyBusy
              ? null
              : () async {
                  final urls = await _showCustomSttForm();
                  if (urls == null) return;
                  await _swapStt(
                    modelUrl: urls.model,
                    tokenizerUrl: urls.tokenizer,
                    confirmDetail:
                        'Custom STT “${urls.model.split('/').last}” — size unknown '
                        'until downloaded.',
                  );
                },
        ),
      );
    }

    return _modelCard(
      icon: Icons.link,
      iconBackgroundColor: AppColors.tertiaryFixed,
      iconForegroundColor: AppColors.onTertiaryFixed,
      title: 'Custom STT (active)',
      subtitle: _activeSttFile ?? '',
      size: 'HF file',
      status: _sttBusy ? _progressBox() : _activeChip(),
    );
  }

  // ------------------------- LLM cards -------------------------

  Widget _llmGemmaCard() {
    final active = _llmFileName == kDefaultModel.fileName;
    return _modelCard(
      icon: Icons.psychology,
      iconBackgroundColor: AppColors.secondaryFixed,
      iconForegroundColor: AppColors.secondary,
      title: 'Gemma 4 E2B (default)',
      subtitle: 'Local reasoning LLM • LiteRT-LM • 2048 context',
      size: kDefaultModel.sizeLabel,
      status: _llmBusy
          ? _progressBox()
          : active
          ? _activeChip(installed: _llmInstalled)
          : _actionChip(
              'Switch back',
              _anyBusy
                  ? null
                  : () {
                      _swapLlm(
                        config: kDefaultModel,
                        confirmDetail:
                            'Back to Gemma 4 E2B (${kDefaultModel.sizeLabel}).',
                      );
                    },
            ),
    );
  }

  Widget _llmCustomCard() {
    final customActive = _llmFileName != kDefaultModel.fileName;

    if (!customActive) {
      return _modelCard(
        icon: Icons.add_link,
        iconBackgroundColor: AppColors.secondaryFixed,
        iconForegroundColor: AppColors.onSecondaryFixed,
        title: 'Custom LLM',
        subtitle: 'Gemma-family .litertlm from HuggingFace',
        size: 'HF file',
        status: _actionChip(
          'Add URL',
          _anyBusy
              ? null
              : () async {
                  final url = await _showCustomLlmForm();
                  if (url == null) return;
                  await _swapLlm(
                    config: CustomLlmModel(url: url),
                    confirmDetail:
                        'Custom LLM “${url.split('/').last}” — size unknown until '
                        'downloaded.',
                  );
                },
        ),
      );
    }

    return _modelCard(
      icon: Icons.link,
      iconBackgroundColor: AppColors.tertiaryFixed,
      iconForegroundColor: AppColors.onTertiaryFixed,
      title: 'Custom LLM (active)',
      subtitle: _llmFileName,
      size: 'HF file',
      status: _llmBusy ? _progressBox() : _activeChip(installed: _llmInstalled),
    );
  }

  // ------------------------- embedder card -------------------------

  /// Additive semantic-search embedder (Fase 8): installed or not, with
  /// its own install/remove flow — it never replaces another model, so
  /// there is no coexistence warning, just a download confirmation.
  Widget _embedderCard() {
    return _modelCard(
      icon: Icons.manage_search,
      iconBackgroundColor: AppColors.tertiaryFixed,
      iconForegroundColor: AppColors.onTertiaryFixed,
      title: 'EmbeddingGemma 2 (optional)',
      subtitle: _embedderInstalled
          ? 'Installed — Ask AI runs semantic + keyword search'
          : 'Upgrades Ask AI to semantic search • additive',
      size: kEmbedderModel.sizeLabel,
      status: _embedderBusy
          ? _progressBox()
          : _embedderInstalled
          ? _actionChip('Remove', _anyBusy ? null : _uninstallEmbedder)
          : _actionChip('Install', _anyBusy ? null : _installEmbedder),
    );
  }

  // ------------------------- shared pieces -------------------------

  Widget _activeChip({bool installed = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.tertiaryContainer.withValues(alpha: 0.2),
        borderRadius: AppRounded.borderRadiusFull,
      ),
      child: Text(
        installed ? 'Active' : 'Missing file',
        style: AppTypography.labelSm.copyWith(color: AppColors.tertiary),
      ),
    );
  }

  Widget _actionChip(String label, VoidCallback? onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: AppTypography.labelSm.copyWith(
          color: onTap == null ? AppColors.outline : AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _progressBox() {
    return SizedBox(
      width: 110,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          LinearProgressIndicator(
            value: _progress <= 0 ? null : _progress / 100,
            minHeight: 4,
            backgroundColor: AppColors.surfaceContainerHigh,
            color: AppColors.primary,
          ),
          const SizedBox(height: 4),
          Text(
            _progress > 0 ? '$_progress%' : 'Starting…',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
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
    required Widget status,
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              status,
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
