import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../ui/theme/theme.dart';
import 'app_router.dart';

/// Scaffold shell around the three tab destinations (Meetings / Models /
/// Settings) with the design's bottom navigation bar. The center Record
/// circle pushes the recording flow on top of the shell.
class AppShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Expanded(child: navigationShell),
          _BottomTabBar(shell: navigationShell),
        ],
      ),
    );
  }
}

class _BottomTabBar extends StatelessWidget {
  final StatefulNavigationShell shell;

  const _BottomTabBar({required this.shell});

  @override
  Widget build(BuildContext context) {
    final index = shell.currentIndex;
    // 'pb-safe': extend the bar's surface under the iOS home indicator while
    // keeping the tab content above it (a plain SafeArea would leave the
    // indicator floating on a bare strip).
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.9),
        border: const Border(
          top: BorderSide(color: AppColors.outlineVariant, width: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            _tabItem(
              context: context,
              icon: Icons.mic,
              label: 'Meetings',
              selected: index == 0,
              onTap: () => _goBranch(0),
            ),
            _recordButton(context),
            _tabItem(
              context: context,
              icon: Icons.memory,
              label: 'Models',
              selected: index == 1,
              onTap: () => _goBranch(1),
            ),
            _tabItem(
              context: context,
              icon: Icons.tune,
              label: 'Settings',
              selected: index == 2,
              onTap: () => _goBranch(2),
            ),
          ],
        ),
      ),
    );
  }

  void _goBranch(int index) {
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  Widget _tabItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final color = selected ? AppColors.primary : AppColors.onSurfaceVariant;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTypography.labelSm.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Center 44 px primary circle with a `+`, lifted slightly above the bar.
  Widget _recordButton(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push(AppRouter.recording),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.translate(
              offset: const Offset(0, -10),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary,
                  border: Border.all(color: AppColors.background, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.add,
                  size: 24,
                  color: AppColors.onPrimary,
                ),
              ),
            ),
            const SizedBox(height: 1),
            Text(
              'Record',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
