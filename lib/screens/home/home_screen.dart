import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../config/theme.dart';
import '../../providers/app_blocker_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/extensions.dart';
import '../../widgets/common/daily_goal_dialog.dart';
import '../../widgets/tasks/task_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final tasksAsync = ref.watch(tasksProvider);
    final analytics = ref.watch(analyticsProvider);
    final settings = ref.watch(settingsProvider);
    final blocking = ref.watch(blockingProvider);
    final perms = ref.watch(permissionsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final displayName = profile?.displayName.split(' ').first ?? 'there';
    final allTasks = tasksAsync.valueOrNull ?? [];
    final pending = allTasks.where((t) => !t.isCompleted).take(3).toList();
    final pendingCount = allTasks.where((t) => !t.isCompleted).length;
    final overdueCount = allTasks.where((t) => t.isOverdue).length;

    final dailyGoalMins = settings.dailyFocusGoalMinutes;
    final focusProgress = (analytics.totalFocusMinutesToday / dailyGoalMins).clamp(0.0, 1.0);
    final dateLabel = DateFormat('EEE, MMM d').format(DateTime.now()).toUpperCase();
    final selectedCount = blocking.selectedPackages.length;
    final appsLabel = '$selectedCount ${selectedCount == 1 ? 'app' : 'apps'} selected';

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ─── Header ───────────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            'assets/images/app_logo.jpg',
                            width: 30,
                            height: 30,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          dateLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                        const Spacer(),
                        // Streak Pill
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🔥', style: TextStyle(fontSize: 12)),
                              const SizedBox(width: 4),
                              Text(
                                '${analytics.currentStreak}d',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.warning,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            context.push('/profile');
                          },
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                            child: Text(
                              displayName.isEmpty ? '?' : displayName[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${greetingByTime()}, $displayName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── Hero Bento Card: Daily Focus Goal ────────────────────
                    _HeroFocusCard(
                      isDark: isDark,
                      focusMinutesToday: analytics.totalFocusMinutesToday,
                      dailyGoalMins: dailyGoalMins,
                      progress: focusProgress,
                      score: analytics.productivityScore.round(),
                      defaultFocusDuration: settings.defaultFocusDuration,
                      onEditGoal: () => showDailyFocusGoalDialog(context, ref, dailyGoalMins),
                      onStartFocus: () {
                        HapticFeedback.lightImpact();
                        context.go('/timer');
                      },
                    ),

                    const SizedBox(height: 14),

                    // ─── 2-Column Interactive Bento Row ───────────────────────
                    Row(
                      children: [
                        Expanded(
                          child: _BentoTile(
                            isDark: isDark,
                            icon: blocking.strictMode && blocking.isActive
                                ? Icons.lock_rounded
                                : Icons.shield_rounded,
                            accentColor: blocking.isActive
                                ? (blocking.strictMode ? AppColors.warning : AppColors.success)
                                : AppColors.primary,
                            title: 'App Shield',
                            value: blocking.isActive
                                ? (blocking.strictMode ? 'Strict' : 'Active')
                                : 'Off',
                            subtitle: appsLabel,
                            trailing: Icon(
                              blocking.isActive
                                  ? Icons.toggle_on_rounded
                                  : Icons.toggle_off_outlined,
                              color: blocking.isActive
                                  ? AppColors.success
                                  : const Color(0xFF9CA3AF),
                              size: 28,
                            ),
                            onTap: () async {
                              HapticFeedback.mediumImpact();
                              if (!perms.allGranted || blocking.selectedPackages.isEmpty) {
                                context.go('/blocker');
                                return;
                              }
                              if (blocking.isActive) {
                                context.go('/blocker');
                              } else {
                                await ref.read(blockingProvider.notifier).startBlocking();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('🛡️ App Shield activated!'),
                                      backgroundColor: AppColors.success,
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _BentoTile(
                            isDark: isDark,
                            icon: Icons.check_circle_rounded,
                            accentColor: overdueCount > 0 ? AppColors.error : AppColors.success,
                            title: 'Task Queue',
                            value: '$pendingCount left',
                            subtitle: overdueCount > 0
                                ? '$overdueCount overdue'
                                : '${analytics.completedTasksTotal} completed',
                            trailing: Icon(
                              Icons.add_circle_outline_rounded,
                              color: AppColors.primary.withValues(alpha: 0.8),
                              size: 22,
                            ),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              context.go('/tasks/add');
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ─── Up Next Tasks ────────────────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Up Next',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                        ),
                        TextButton(
                          onPressed: () => context.go('/tasks'),
                          child: const Text('View all →'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    if (pending.isEmpty)
                      _EmptyTasksCard(
                        isDark: isDark,
                        onAdd: () => context.go('/tasks/add'),
                      )
                    else
                      ...pending.map(
                        (task) => TaskCard(
                          task: task,
                          onComplete: () {
                            HapticFeedback.lightImpact();
                            ref.read(tasksProvider.notifier).completeTask(task.id);
                          },
                          onDelete: () =>
                              ref.read(tasksProvider.notifier).deleteTask(task.id),
                          onTap: () => context.go('/tasks'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared Card Decoration ───────────────────────────────────────────────────

BoxDecoration _bentoDecoration(bool isDark, {double radius = 20}) {
  return BoxDecoration(
    color: isDark ? AppColors.surfaceDark : AppColors.surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: isDark
          ? AppColors.surfaceVariantDark.withValues(alpha: 0.8)
          : AppColors.surfaceVariant.withValues(alpha: 0.9),
    ),
    boxShadow: isDark
        ? null
        : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
  );
}

// ─── Subwidgets ───────────────────────────────────────────────────────────────

class _HeroFocusCard extends StatelessWidget {
  final bool isDark;
  final int focusMinutesToday;
  final int dailyGoalMins;
  final double progress;
  final int score;
  final int defaultFocusDuration;
  final VoidCallback onEditGoal;
  final VoidCallback onStartFocus;

  const _HeroFocusCard({
    required this.isDark,
    required this.focusMinutesToday,
    required this.dailyGoalMins,
    required this.progress,
    required this.score,
    required this.defaultFocusDuration,
    required this.onEditGoal,
    required this.onStartFocus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF4F46E5), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, val, _) => SizedBox(
              width: 78,
              height: 78,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: val,
                    strokeWidth: 7.5,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    color: val >= 1.0 ? const Color(0xFF6EE7B7) : Colors.white,
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(val * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const Text(
                          'GOAL',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Daily Focus',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Score $score',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: onEditGoal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$focusMinutesToday / $dailyGoalMins min today',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Icon(
                        Icons.edit_rounded,
                        size: 13,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: onStartFocus,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primaryDark,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 19),
                    label: Text(
                      'Start ${defaultFocusDuration}m Focus',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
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
}

class _BentoTile extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String value;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  const _BentoTile({
    required this.isDark,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: _bentoDecoration(isDark, radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: accentColor.withValues(alpha: 0.12),
                    child: Icon(icon, color: accentColor, size: 17),
                  ),
                  const Spacer(),
                  trailing,
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF9CA3AF)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTasksCard extends StatelessWidget {
  final bool isDark;
  final VoidCallback onAdd;

  const _EmptyTasksCard({required this.isDark, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: _bentoDecoration(isDark, radius: 18),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.success.withValues(alpha: 0.12),
            child: const Icon(Icons.check_rounded, color: AppColors.success, size: 22),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'All clear for now',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
                SizedBox(height: 2),
                Text(
                  'Add a priority task for your next focus block.',
                  style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onAdd,
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}
