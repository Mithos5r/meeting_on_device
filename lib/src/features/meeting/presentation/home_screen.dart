import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../providers/meeting_provider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final meetings = ref.watch(meetingProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background.withValues(alpha: 0.85),
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primaryCore,
                borderRadius: AppRounded.borderRadiusMd,
              ),
              child: const Icon(Icons.mic, color: Colors.white, size: 18),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Meeting On Device',
                  style: AppTypography.labelLg.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Meetings',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: AppSpacing.paddingMd),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceSm,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: AppRounded.borderRadiusFull,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.airGappedGreen,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.lock_outline,
                  size: 13,
                  color: AppColors.airGappedGreen,
                ),
                const SizedBox(width: 4),
                Text(
                  '100% Offline',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.airGappedGreen,
                  ),
                ),
              ],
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
                    vertical: AppSpacing.spaceSm,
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
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.airGappedGreen,
                            ),
                          ),
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.airGappedGreen.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.lock_outline,
                                  size: 15,
                                  color: AppColors.airGappedGreen,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '100% Offline Mode Active',
                                  style: AppTypography.labelMd.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Neural Engine (NPU) Running • 0 KB Sent',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                // Search bar
                Container(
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
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search transcripts, topics, action items...',
                      hintStyle: AppTypography.bodyMd.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        color: AppColors.textSecondary,
                      ),
                      suffixIcon: Container(
                        margin: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainer,
                          borderRadius: AppRounded.borderRadiusLg,
                        ),
                        child: Icon(
                          Icons.graphic_eq,
                          color: AppColors.primaryCore,
                          size: 18,
                        ),
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.paddingMd,
                        vertical: AppSpacing.spaceSm,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                // Filter chips
                Row(
                  children: [
                    _buildFilterChip('All'),
                    const SizedBox(width: AppSpacing.spaceSm),
                    _buildFilterChip('English'),
                    const SizedBox(width: AppSpacing.spaceSm),
                    _buildFilterChip('Spanish'),
                  ],
                ),
                const SizedBox(height: AppSpacing.spaceMd),
              ],
            ),
          ),
          Expanded(
            child: meetings.isEmpty
                ? EmptyState(
                    icon: Icons.mic_none,
                    title: 'No meetings yet',
                    description: 'Start your first meeting by tapping the microphone button below',
                    action: AppButton(
                      text: 'Start Recording',
                      icon: Icons.mic,
                      onPressed: () => context.push(AppRouter.recording),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.paddingMd,
                    ),
                    itemCount: meetings.length,
                    itemBuilder: (context, index) {
                      final meeting = meetings[index];
                      return _buildMeetingCard(context, meeting);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push(AppRouter.recording),
        backgroundColor: AppColors.primaryCore,
        child: const Icon(Icons.mic, size: 28, color: Colors.white),
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final isSelected = selectedFilter == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedFilter = label;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.paddingMd,
          vertical: AppSpacing.spaceSm,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryCore : AppColors.surfaceWhite,
          borderRadius: AppRounded.borderRadiusFull,
          border: Border.all(
            color: isSelected ? AppColors.primaryCore : AppColors.borderLight,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.labelMd.copyWith(
            color: isSelected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildMeetingCard(BuildContext context, meeting) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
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
      child: InkWell(
        onTap: () => context.push('/meeting/${meeting.id}'),
        borderRadius: AppRounded.borderRadiusXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 12,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${meeting.createdAt.day}/${meeting.createdAt.month}/${meeting.createdAt.year}, ${meeting.createdAt.hour.toString().padLeft(2, '0')}:${meeting.createdAt.minute.toString().padLeft(2, '0')}',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        ' • ${meeting.durationFormatted}',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spaceSm,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryFixed,
                          borderRadius: AppRounded.borderRadiusFull,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.language,
                              size: 11,
                              color: AppColors.onSecondaryFixed,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              meeting.language == 'auto'
                                  ? 'Auto'
                                  : meeting.language,
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.onSecondaryFixed,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.more_vert, color: AppColors.textSecondary, size: 18),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Text(
              meeting.title,
              style: AppTypography.headlineSm.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceSm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryFixed,
                    borderRadius: AppRounded.borderRadiusSm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt,
                        size: 12,
                        color: AppColors.onPrimaryFixed,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        'Whisper-S + LiteRT',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onPrimaryFixed,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.paddingSm),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: AppRounded.borderRadiusLg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: 14,
                        color: AppColors.intelligenceLilac,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Local Synthesis',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.intelligenceLilac,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    meeting.previewSummary,
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceSm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryFixed,
                    borderRadius: AppRounded.borderRadiusFull,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 13,
                        color: AppColors.onSecondaryFixedVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '3 Action items',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSecondaryFixedVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
