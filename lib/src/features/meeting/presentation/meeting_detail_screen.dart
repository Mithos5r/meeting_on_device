import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/ai/ai_manager.dart';
import '../../../core/ai/embedder_service.dart';
import '../../../core/ai/llm_service.dart';
import '../../../core/ai/retrieval_service.dart';
import '../providers/meeting_provider.dart';
import '../models/meeting_session.dart';

class MeetingDetailScreen extends ConsumerStatefulWidget {
  final String meetingId;

  const MeetingDetailScreen({super.key, required this.meetingId});

  @override
  ConsumerState<MeetingDetailScreen> createState() =>
      _MeetingDetailScreenState();
}

class _MeetingDetailScreenState extends ConsumerState<MeetingDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _chatScroll = ScrollController();

  final List<
    ({String message, ChatBubbleType type, DateTime time, String? responseTime})
  >
  _messages = [];

  bool _asking = false;

  /// null = still checking. Whether Q&A retrieval runs hybrid (semantic +
  /// lexical, EmbeddingGemma installed) or lexical only.
  bool? _semanticSearch;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    EmbedderService.instance.isInstalled().then((installed) {
      if (mounted) setState(() => _semanticSearch = installed);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chatController.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  MeetingSession? _findMeeting(List<MeetingSession> meetings) {
    for (final meeting in meetings) {
      if (meeting.id == widget.meetingId) return meeting;
    }
    return null;
  }

  Future<void> _toggleActionItem(MeetingSession meeting, int index) async {
    final updated = meeting.actionItems[index].copyWith(
      completed: !meeting.actionItems[index].completed,
    );
    final items = [...meeting.actionItems];
    items[index] = updated;
    await ref
        .read(meetingProvider.notifier)
        .updateMeeting(meeting.copyWith(actionItems: items));
  }

  /// Rename the meeting via a bottom sheet. The title is LLM-generated on
  /// first processing; the user can always adjust it here.
  Future<void> _editTitle(MeetingSession meeting) async {
    final controller = TextEditingController(text: meeting.title);
    final edited = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        void submit() => Navigator.pop(sheetContext, controller.text.trim());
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
                'Rename meeting',
                style: AppTypography.headlineSm.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              TextField(
                controller: controller,
                autofocus: true,
                inputFormatters: [
                  DeadKeySanitizingFormatter(),
                  LengthLimitingTextInputFormatter(80),
                ],
                decoration: const InputDecoration(
                  hintText: 'Meeting title',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurface,
                ),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  TextButton(onPressed: submit, child: const Text('Save')),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (edited != null && edited.isNotEmpty && edited != meeting.title) {
      await ref
          .read(meetingProvider.notifier)
          .updateMeeting(meeting.copyWith(title: edited));
    }
  }

  Future<void> _ask(MeetingSession meeting) async {
    final question = _chatController.text.trim();
    if (question.isEmpty || _asking) return;

    _chatController.clear();
    setState(() {
      _asking = true;
      _messages.add((
        message: question,
        type: ChatBubbleType.user,
        time: DateTime.now(),
        responseTime: null,
      ));
    });
    _scrollToBottom();

    String answer;
    try {
      await AiManager.instance.loadModels();
      answer = await LlmService().answerQuestion(
        question,
        await _qaContext(meeting, question),
      );
    } catch (e) {
      answer =
          'The local LLM is not available right now. '
          'Make sure the model is downloaded ($e)';
    }

    if (!mounted) return;
    setState(() {
      _asking = false;
      _messages.add((
        message: answer.trim().isEmpty
            ? 'No answer was generated for this question.'
            : answer.trim(),
        type: ChatBubbleType.ai,
        time: DateTime.now(),
        responseTime: null,
      ));
    });
    _scrollToBottom();
  }

  /// Q&A context via hybrid retrieval (Fase 8): the distilled fields first,
  /// then the transcript chunks RELEVANT TO THIS QUESTION (each tagged with
  /// its approximate minute) instead of a fixed opening excerpt — the
  /// 2048-token window holds exactly what the question needs. Falls back
  /// to the transcript opening when nothing scores. The LlmService clamp
  /// stays as the last line of defense.
  Future<String> _qaContext(MeetingSession meeting, String question) {
    return RetrievalService.instance.buildContext(
      cacheKey: meeting.id,
      question: question,
      transcript: meeting.fullTranscript ?? '',
      durationMs: meeting.durationMs,
      summary: meeting.summary ?? '',
      keyPoints: meeting.keyPoints,
      actionItems: meeting.actionItems.map((a) => a.description).toList(),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(
          _chatScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _exportMarkdown(MeetingSession meeting) async {
    final buffer = StringBuffer('# ${meeting.title}\n\n');
    if (meeting.summary != null && meeting.summary!.isNotEmpty) {
      buffer.writeln('## Summary\n${meeting.summary}\n');
    }
    if (meeting.keyPoints.isNotEmpty) {
      buffer.writeln('## Key Takeaways');
      for (final point in meeting.keyPoints) {
        buffer.writeln('- $point');
      }
      buffer.writeln();
    }
    if (meeting.actionItems.isNotEmpty) {
      buffer.writeln('## Action Items');
      for (final item in meeting.actionItems) {
        buffer.writeln('- [${item.completed ? 'x' : ' '}] ${item.description}');
      }
      buffer.writeln();
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (mounted) _copied('Markdown minutes copied to clipboard');
  }

  Future<void> _shareText(MeetingSession meeting) async {
    final text = StringBuffer('${meeting.title}\n\n');
    if (meeting.summary != null && meeting.summary!.isNotEmpty) {
      text.writeln(meeting.summary);
    }
    await SharePlus.instance.share(
      ShareParams(text: text.toString(), title: meeting.title),
    );
  }

  Future<void> _exportAudio(MeetingSession meeting) async {
    final path = meeting.audioPath;
    if (path == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Audio file not available')),
        );
      }
      return;
    }
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], title: '${meeting.title} — audio'),
    );
  }

  void _copied(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meetings = ref.watch(meetingProvider);
    final meeting = _findMeeting(meetings);

    if (meeting == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
            onPressed: () => context.pop(),
          ),
        ),
        body: const Center(
          child: Text('Meeting not found', style: AppTypography.bodyLg),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () => context.pop(),
        ),
        // The meeting title lives in the app bar now — tap it (or the
        // pencil) to rename via a bottom sheet.
        title: GestureDetector(
          onTap: () => _editTitle(meeting),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  meeting.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineSm.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.edit_outlined,
                size: 16,
                color: AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.paddingMd,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProcessedBadge(),
                const SizedBox(height: AppSpacing.spaceSm),
                _buildMetadataRow(meeting),
                const SizedBox(height: AppSpacing.spaceMd),
                _buildExportRow(meeting),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            child: _buildSegmentedTabs(),
          ),
          Expanded(
            child: _tabController.index == 0
                ? _buildSummaryTab(meeting)
                : _buildChatTab(meeting),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed,
        borderRadius: AppRounded.borderRadiusFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt, size: 12, color: AppColors.onSecondaryFixed),
          const SizedBox(width: 4),
          Text(
            'ON-DEVICE PROCESSED',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSecondaryFixed,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataRow(MeetingSession meeting) {
    return Row(
      children: [
        Icon(Icons.calendar_today, size: 14, color: AppColors.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          _dateLabel(meeting.createdAt),
          style: AppTypography.bodySm.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        const Text('•', style: TextStyle(color: AppColors.outlineVariant)),
        const SizedBox(width: AppSpacing.spaceSm),
        Icon(Icons.timer, size: 14, color: AppColors.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          meeting.durationFormatted,
          style: AppTypography.bodySm.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        const Text('•', style: TextStyle(color: AppColors.outlineVariant)),
        const SizedBox(width: AppSpacing.spaceSm),
        Icon(Icons.language, size: 14, color: AppColors.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          meeting.language.toUpperCase(),
          style: AppTypography.bodySm.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  String _dateLabel(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Widget _buildExportRow(MeetingSession meeting) {
    Widget pill(String label, IconData icon, VoidCallback onTap) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerHigh,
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
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.labelMd.copyWith(color: AppColors.primary),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          pill(
            'Export Markdown',
            Icons.description,
            () => _exportMarkdown(meeting),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          pill('Share Summary', Icons.share, () => _shareText(meeting)),
          const SizedBox(width: AppSpacing.spaceSm),
          pill('Export Audio', Icons.audio_file, () => _exportAudio(meeting)),
        ],
      ),
    );
  }

  Widget _buildSegmentedTabs() {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerHigh,
            borderRadius: AppRounded.borderRadiusXxl,
          ),
          child: Row(
            children: [
              _segment(0, 'Summary & Minutes', Icons.summarize),
              _segment(1, 'Ask AI (Local Q&A)', Icons.smart_toy),
            ],
          ),
        );
      },
    );
  }

  Widget _segment(int index, String label, IconData icon) {
    final selected = _tabController.index == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tabController.index = index),
        // Instant color switch: a 150 ms cross-fade used to leave BOTH
        // segments unselected right after a tap (the "gray flash" before
        // the tab actually changes).
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.surfaceContainerLowest
                : Colors.transparent,
            borderRadius: AppRounded.borderRadiusXl,
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? AppColors.primary
                    : AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.labelLg.copyWith(
                    color: selected
                        ? AppColors.primary
                        : AppColors.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardShell({required Widget child}) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: AppRounded.borderRadiusXxl,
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
          Container(
            height: 4,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primaryContainer,
                  AppColors.secondaryContainer,
                  AppColors.tertiaryContainer,
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _cardHeader({
    required IconData icon,
    required Color iconBackground,
    required Color iconColor,
    required String title,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: AppRounded.borderRadiusLg,
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        Expanded(
          child: Text(
            title,
            style: AppTypography.headlineSm.copyWith(
              color: AppColors.onSurface,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }

  Widget _buildSummaryTab(MeetingSession meeting) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.paddingMd,
        0,
        AppSpacing.paddingMd,
        AppSpacing.paddingLg + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildKeyTakeaways(meeting),
          const SizedBox(height: AppSpacing.spaceLg),
          _buildActionItems(meeting),
          const SizedBox(height: AppSpacing.spaceLg),
          if (meeting.notes.isNotEmpty) ...[
            _buildNotesCard(meeting),
            const SizedBox(height: AppSpacing.spaceLg),
          ],
          if (meeting.speakerSegments.isNotEmpty) ...[
            _buildSpeakerBreakdown(meeting),
            const SizedBox(height: AppSpacing.spaceLg),
          ],
        ],
      ),
    );
  }

  Widget _buildKeyTakeaways(MeetingSession meeting) {
    final hasContent =
        (meeting.summary?.isNotEmpty ?? false) || meeting.keyPoints.isNotEmpty;
    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            icon: Icons.auto_awesome,
            iconBackground: AppColors.secondaryFixed,
            iconColor: AppColors.secondary,
            title: 'Key Takeaways',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed,
                borderRadius: AppRounded.borderRadiusFull,
              ),
              child: Text(
                'High Confidence',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSecondaryFixed,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          if (!hasContent)
            Text(
              'No takeaways were generated for this meeting.',
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            )
          else ...[
            if (meeting.summary?.isNotEmpty ?? false)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
                child: Text(
                  meeting.summary!,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurface,
                    height: 1.5,
                  ),
                ),
              ),
            ...meeting.keyPoints.map(
              (point) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: AppRounded.borderRadiusXl,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Text(
                          point,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionItems(MeetingSession meeting) {
    final completed = meeting.actionItems.where((a) => a.completed).length;
    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            icon: Icons.checklist,
            iconBackground: AppColors.surfaceContainerHigh,
            iconColor: AppColors.primary,
            title: 'Action Items',
            trailing: Text(
              '$completed of ${meeting.actionItems.length} Complete',
              style: AppTypography.labelMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          if (meeting.actionItems.isEmpty)
            Text(
              'No action items were detected.',
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            )
          else
            ...meeting.actionItems.asMap().entries.map(
              (entry) => _actionRow(meeting, entry.key, entry.value),
            ),
        ],
      ),
    );
  }

  Widget _actionRow(MeetingSession meeting, int index, ActionItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
      child: InkWell(
        onTap: () => _toggleActionItem(meeting, index),
        borderRadius: AppRounded.borderRadiusXl,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: AppRounded.borderRadiusXl,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: item.completed,
                  onChanged: (_) => _toggleActionItem(meeting, index),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRounded.borderRadiusLg,
                  ),
                  activeColor: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Text(
                  item.description,
                  style: AppTypography.bodyMd.copyWith(
                    color: item.completed
                        ? AppColors.outline
                        : AppColors.onSurface,
                    fontWeight: FontWeight.w600,
                    decoration: item.completed
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The LLM-assigned conversational role for [speaker], if any (matched
  /// by name against the analysis output).
  String? _speakerRole(MeetingSession meeting, String speaker) {
    for (final role in meeting.speakerRoles) {
      if (role.name == speaker) return role.role;
    }
    return null;
  }

  /// Free-form notes written during the recording (Fase 5 creates them;
  /// pre-existing meetings simply have none and skip this card).
  Widget _buildNotesCard(MeetingSession meeting) {
    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            icon: Icons.edit_note,
            iconBackground: AppColors.surfaceContainerHigh,
            iconColor: AppColors.tertiary,
            title: 'Notes',
            trailing: Text(
              '${meeting.notes.length}',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          ...meeting.notes.map(
            (note) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.tertiary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  Expanded(
                    child: Text(
                      note,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeakerBreakdown(MeetingSession meeting) {
    // Talk share per speaker, approximated by attributed text length.
    final totals = <String, int>{};
    for (final segment in meeting.speakerSegments) {
      totals[segment.speakerId] =
          (totals[segment.speakerId] ?? 0) + segment.text.length;
    }
    final totalChars = totals.values.fold<int>(0, (sum, value) => sum + value);
    if (totalChars == 0) return const SizedBox.shrink();

    final speakers = totals.keys.toList();
    final speakerColors = <String, Color>{
      for (var i = 0; i < speakers.length; i++)
        speakers[i]: i == 0 ? AppColors.primary : AppColors.secondary,
    };

    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            icon: Icons.group,
            iconBackground: AppColors.surfaceContainerHigh,
            iconColor: AppColors.primary,
            title: 'Speaker Breakdown',
            trailing: Text(
              '${speakers.length} Participant${speakers.length == 1 ? '' : 's'}',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          ClipRRect(
            borderRadius: AppRounded.borderRadiusFull,
            child: SizedBox(
              height: 12,
              // A Row measures non-flex children with UNBOUNDED width — the
              // FractionallySizedBox this used to build crashed on its first
              // render with real data ("BoxConstraints forces an infinite
              // width"). Expanded flex distributes the bounded width by talk
              // share, matching the mockup's percentage segments.
              child: Row(
                children: [
                  for (final speaker in speakers)
                    Expanded(
                      flex: math.max(
                        1,
                        (totals[speaker]! / totalChars * 1000).round(),
                      ),
                      child: Container(color: speakerColors[speaker]),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Wrap(
            spacing: AppSpacing.spaceMd,
            children: speakers
                .map(
                  (speaker) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: speakerColors[speaker],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$speaker (${(totals[speaker]! * 100 / totalChars).round()}%)',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          ...speakers.asMap().entries.map((entry) {
            final speaker = entry.value;
            final avatarBg = entry.key == 0
                ? AppColors.primaryFixed
                : AppColors.secondaryFixed;
            final avatarFg = entry.key == 0
                ? AppColors.onPrimaryFixed
                : AppColors.onSecondaryFixed;
            final segments = meeting.speakerSegments
                .where((s) => s.speakerId == speaker)
                .toList();
            final bio = segments.map((s) => s.text).join(' ');
            // The LLM-assigned conversational role (Fase 2 data): what
            // this person did in the meeting.
            final role = _speakerRole(meeting, speaker);
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRounded.borderRadiusXl,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: avatarBg,
                      ),
                      child: Center(
                        child: Text(
                          speaker.isEmpty
                              ? '?'
                              : speaker.substring(0, 1).toUpperCase(),
                          style: AppTypography.labelLg.copyWith(
                            color: avatarFg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  speaker,
                                  style: AppTypography.labelLg.copyWith(
                                    color: AppColors.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${(totals[speaker]! * 100 / totalChars).round()}% talk time',
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          if (role != null && role.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              role,
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.tertiary,
                                fontStyle: FontStyle.italic,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            bio,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSurfaceVariant,
                              height: 1.4,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildChatTab(MeetingSession meeting) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _chatScroll,
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            children: [
              // Search-mode callout — REAL since Fase 8: hybrid semantic
              // (EmbeddingGemma installed) or lexical-only retrieval.
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRounded.borderRadiusXxl,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.tertiaryFixed,
                      ),
                      child: const Icon(
                        Icons.verified_user,
                        size: 18,
                        color: AppColors.onTertiaryFixed,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _semanticSearch == null
                                ? 'On-Device Search'
                                : _semanticSearch!
                                ? 'Semantic Search Active'
                                : 'Lexical Search Active',
                            style: AppTypography.labelMd.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          Text(
                            _semanticSearch == null
                                ? 'Answers are grounded in this meeting\'s '
                                      'on-device transcript.'
                                : _semanticSearch!
                                ? 'EmbeddingGemma 2 vectors + lexical match, '
                                      'all on-device. Answers cite minutes '
                                      'like [23].'
                                : 'Keyword match over this meeting\'s '
                                      'transcript, fully on-device. Install '
                                      'EmbeddingGemma (Models tab) for '
                                      'semantic search.',
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_messages.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.spaceXl),
                  child: Text(
                    'Ask a question about this meeting — for example:\n'
                    '"What were the main action items?"',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ..._messages.map(
                  (m) => ChatBubble(
                    message: m.message,
                    type: m.type,
                    timestamp: m.time,
                    responseTime: m.responseTime,
                  ),
                ),
              if (_asking)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.secondaryContainer,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _buildChatInput(meeting),
      ],
    );
  }

  Widget _buildChatInput(MeetingSession meeting) {
    // Keep the input above the iOS home indicator.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.paddingMd),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: AppRounded.borderRadiusXxl,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // Local AI marker — the old decorative dictation mic did
              // nothing.
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: AppRounded.borderRadiusXl,
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: TextField(
                  controller: _chatController,
                  // The simulator + Mac hardware keyboard can emit a dead
                  // key as standalone text ("´ó" when typing "ó").
                  inputFormatters: [DeadKeySanitizingFormatter()],
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: 'Ask a question about this session…',
                    hintStyle: AppTypography.bodyMd.copyWith(
                      color: AppColors.outline,
                    ),
                  ),
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                  onSubmitted: (_) => _ask(meeting),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: AppRounded.borderRadiusXl,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  onPressed: _asking ? null : () => _ask(meeting),
                  icon: const Icon(Icons.send, size: 20, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
