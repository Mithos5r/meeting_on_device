import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../providers/meeting_provider.dart';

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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meetings = ref.watch(meetingProvider);
    final meeting = meetings.firstWhere(
      (m) => m.id == widget.meetingId,
      orElse: () => meetings.isNotEmpty
          ? meetings.first
          : throw Exception('Meeting not found'),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              meeting.title,
              style: AppTypography.headlineSm.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              '${meeting.createdAt.day}/${meeting.createdAt.month}/${meeting.createdAt.year} • ${meeting.createdAt.hour.toString().padLeft(2, '0')}:${meeting.createdAt.minute.toString().padLeft(2, '0')}',
              style: AppTypography.bodySm.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share, color: AppColors.textPrimary),
            onPressed: () {},
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primaryCore,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primaryCore,
          labelStyle: AppTypography.labelLg,
          unselectedLabelStyle: AppTypography.labelLg,
          tabs: const [
            Tab(text: 'Summary & Minutes'),
            Tab(text: 'Ask AI / Q&A'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildSummaryTab(meeting), _buildChatTab(meeting)],
      ),
    );
  }

  Widget _buildSummaryTab(dynamic meeting) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Summary',
            style: AppTypography.headlineMd.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            decoration: BoxDecoration(
              color: AppColors.lilacBg,
              borderRadius: AppRounded.borderRadiusXl,
              border: Border.all(
                color: AppColors.intelligenceLilac.withValues(alpha: 0.15),
              ),
            ),
            child: Text(
              meeting.summary ?? 'No summary available',
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceLg),
          Text(
            'Key Points',
            style: AppTypography.headlineMd.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          _buildSummaryCard([
            'Discussed Q4 goals and objectives',
            'Reviewed project timeline and milestones',
            'Allocated resources for upcoming sprints',
          ]),
          const SizedBox(height: AppSpacing.spaceLg),
          Text(
            'Action Items',
            style: AppTypography.headlineMd.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          _buildSummaryCard([
            'Review budget proposal by Friday',
            'Update API documentation',
            'Schedule follow-up meeting next week',
          ]),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(List<String> items) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.lilacBg,
        borderRadius: AppRounded.borderRadiusXl,
        border: Border.all(
          color: AppColors.intelligenceLilac.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items
            .map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• ',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.intelligenceLilac,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildChatTab(dynamic meeting) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.paddingMd),
            children: const [
              ChatBubble(
                message: 'What were the main action items discussed?',
                type: ChatBubbleType.user,
              ),
              ChatBubble(
                message: 'The main action items were: Review budget proposal by Friday, Update API documentation, and Schedule follow-up meeting next week.',
                type: ChatBubbleType.ai,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(AppSpacing.paddingMd),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            border: Border(top: BorderSide(color: AppColors.borderLight)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatController,
                  decoration: const InputDecoration(
                    hintText: 'Ask about this meeting...',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.send),
                color: AppColors.primaryCore,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
