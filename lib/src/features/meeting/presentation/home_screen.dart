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
        title: Text(
          'Local AI Meetings',
          style: AppTypography.headlineMd.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: AppColors.textPrimary),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(
              Icons.settings_outlined,
              color: AppColors.textPrimary,
            ),
            onPressed: () {},
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.paddingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PrivacyBadge(),
            const SizedBox(height: AppSpacing.spaceLg),
            Row(
              children: [
                _buildFilterChip('All'),
                const SizedBox(width: AppSpacing.spaceSm),
                _buildFilterChip('Spanish'),
                const SizedBox(width: AppSpacing.spaceSm),
                _buildFilterChip('English'),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceLg),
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
                      itemCount: meetings.length,
                      itemBuilder: (context, index) {
                        final meeting = meetings[index];
                        return MeetingCard(
                          title: meeting.title,
                          dateTime: meeting.createdAt,
                          duration: meeting.durationFormatted,
                          language: meeting.language == 'auto'
                              ? 'Auto'
                              : meeting.language,
                          preview: meeting.previewSummary,
                          onTap: () => context.push('/meeting/${meeting.id}'),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push(AppRouter.recording),
        child: const Icon(Icons.mic, size: 28),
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
            color: isSelected ? AppColors.onPrimary : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
