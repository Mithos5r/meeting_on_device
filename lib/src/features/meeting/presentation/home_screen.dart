import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../providers/meeting_provider.dart';
import '../models/meeting_session.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _selectedFilter = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  /// Debounce for the search field: filtering on every keystroke rebuilds
  /// the whole list (and searches full transcripts) far too eagerly.
  Timer? _searchDebounce;

  static const _filters = ['All', 'Action items', 'English', 'Spanish'];

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<MeetingSession> _filteredMeetings(List<MeetingSession> meetings) {
    var result = meetings;
    switch (_selectedFilter) {
      case 'Action items':
        result = result.where((m) => m.actionItems.isNotEmpty).toList();
      case 'English':
        // 'auto' outputs English (Whisper default), count it as English.
        result = result
            .where((m) => m.language == 'en' || m.language == 'auto')
            .toList();
      case 'Spanish':
        result = result.where((m) => m.language == 'es').toList();
    }
    if (_searchQuery.trim().isNotEmpty) {
      final query = _searchQuery.trim().toLowerCase();
      result = result
          .where(
            (m) =>
                m.title.toLowerCase().contains(query) ||
                (m.summary ?? '').toLowerCase().contains(query) ||
                (m.fullTranscript ?? '').toLowerCase().contains(query),
          )
          .toList();
    }
    return result;
  }

  Future<void> _showMeetingMenu(MeetingSession meeting) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpacing.spaceSm),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: Text(
                  'Delete meeting',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _deleteMeeting(meeting);
                },
              ),
              const SizedBox(height: AppSpacing.spaceSm),
            ],
          ),
        );
      },
    );
  }

  Future<void> _deleteMeeting(MeetingSession meeting) async {
    await ref.read(meetingProvider.notifier).removeMeeting(meeting.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Meeting deleted'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final meetings = ref.watch(meetingProvider);
    final filtered = _filteredMeetings(meetings);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background.withValues(alpha: 0.85),
        elevation: 0,
        title: Row(
          children: [
            // Brand mark: the app-icon glyph on the same gradient — exact
            // replica of the launcher icon. cacheWidth/Height decodes at
            // 96 px (crisp on @3x) instead of the source's 1024.
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.primary, AppColors.primaryContainer],
                ),
                borderRadius: AppRounded.borderRadiusXl,
              ),
              child: Image.asset(
                'assets/icon/meeting_on_device_icon.png',
                width: 24,
                height: 24,
                cacheWidth: 96,
                cacheHeight: 96,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Meeting On Device',
                  style: AppTypography.labelLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                Text(
                  'Meetings',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.paddingMd),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerHigh,
                borderRadius: AppRounded.borderRadiusFull,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PulsingDot(size: 6, color: AppColors.tertiaryContainer),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.lock_outline,
                    size: 13,
                    color: AppColors.tertiary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '100% Offline',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.tertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Offline status banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.paddingMd,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHigh,
                    borderRadius: AppRounded.borderRadiusXl,
                  ),
                  child: Row(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.tertiaryFixedDim.withValues(
                                alpha: 0.75,
                              ),
                            ),
                          ),
                          const PulsingDot(size: 10, color: AppColors.tertiary),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.lock_outline,
                                  size: 15,
                                  color: AppColors.tertiary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '100% Offline Mode Active',
                                  style: AppTypography.labelMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Neural Engine (NPU) Running • 0 KB Sent',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                // Search bar (functional text filter)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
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
                      const SizedBox(width: AppSpacing.paddingMd),
                      const Icon(
                        Icons.search,
                        size: 20,
                        color: AppColors.outline,
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          inputFormatters: [DeadKeySanitizingFormatter()],
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText:
                                'Search transcripts, topics, action items...',
                            hintStyle: AppTypography.bodyMd.copyWith(
                              color: AppColors.outline,
                            ),
                          ),
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                          onChanged: (value) {
                            _searchDebounce?.cancel();
                            _searchDebounce = Timer(
                              const Duration(milliseconds: 300),
                              () {
                                if (mounted) {
                                  setState(() => _searchQuery = value);
                                }
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainer,
                          borderRadius: AppRounded.borderRadiusLg,
                        ),
                        child: const Icon(
                          Icons.graphic_eq,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                // Functional filter chips (borderless per the design script)
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.spaceSm),
                    itemBuilder: (context, index) {
                      final label = _filters[index];
                      final selected = _selectedFilter == label;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedFilter = label),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.paddingMd,
                            vertical: AppSpacing.spaceXs,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.primary
                                : AppColors.surfaceContainer,
                            borderRadius: AppRounded.borderRadiusFull,
                          ),
                          child: Center(
                            child: Text(
                              label,
                              style: AppTypography.labelMd.copyWith(
                                color: selected
                                    ? AppColors.onPrimary
                                    : AppColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                if (filtered.isEmpty)
                  EmptyState(
                    icon: Icons.mic_none,
                    title: meetings.isEmpty ? 'No meetings yet' : 'No matches',
                    description: meetings.isEmpty
                        ? 'Start your first meeting by tapping the record button below'
                        : 'Try a different search or filter',
                    action: meetings.isEmpty
                        ? AppButton(
                            text: 'Start Recording',
                            icon: Icons.mic,
                            onPressed: () => context.push(AppRouter.recording),
                          )
                        : null,
                  )
                else
                  ListView.builder(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.paddingMd,
                      right: AppSpacing.paddingMd,
                      bottom: 96,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final meeting = filtered[index];
                      return MeetingCard(
                        title: meeting.title,
                        dateTime: meeting.createdAt,
                        durationMinutes: (meeting.durationMs / 60000).round(),
                        language: meeting.language,
                        modelTag: 'Whisper Base + Gemma 4',
                        preview: meeting.previewSummary,
                        actionCount: meeting.actionItems.length,
                        onTap: () => context.push('/meeting/${meeting.id}'),
                        onMoreTap: () => _showMeetingMenu(meeting),
                      );
                    },
                  ),
                // Extended "New Recording" pill, floating above the tab bar.
                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Center(child: _buildNewRecordingPill()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewRecordingPill() {
    return GestureDetector(
      onTap: () => context.push(AppRouter.recording),
      child: Container(
        padding: const EdgeInsets.only(
          left: 14,
          right: 20,
          top: 14,
          bottom: 14,
        ),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: AppRounded.borderRadiusFull,
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.35),
              blurRadius: 20,
              spreadRadius: 2,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.onPrimary.withValues(alpha: 0.2),
              ),
              child: const Icon(
                Icons.mic,
                size: 16,
                color: AppColors.onPrimary,
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Text(
              'New Recording',
              style: AppTypography.labelLg.copyWith(
                color: AppColors.onPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
