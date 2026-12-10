import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../config/theme.dart';
import '../../models/focus_session.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/sessions_provider.dart';
import '../../services/export_service.dart';
import '../../widgets/common/daily_goal_dialog.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(analyticsProvider);
    final sessions = ref.watch(sessionsProvider).valueOrNull ?? [];
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final sessionFocusMins = sessions.fold<int>(0, (sum, s) => sum + s.actualDuration);
    final lifetimeMins = (profile?.lifetimeFocusMinutes ?? 0) > sessionFocusMins
        ? profile!.lifetimeFocusMinutes
        : sessionFocusMins;
    final xp = lifetimeMins + (state.completedTasksTotal * 10);
    final rank = _computeRank(xp);

    final savedBadges = profile?.unlockedBadges ?? const [];
    final hasFirstFocus = savedBadges.contains('first_focus') ||
        sessions.isNotEmpty ||
        (profile?.lifetimeSessions ?? 0) > 0;
    final hasTaskCrusher = savedBadges.contains('task_crusher') || state.completedTasksTotal >= 5;
    final hasStreak3 = savedBadges.contains('streak_3') || state.currentStreak >= 3;
    final hasDeepDiver = savedBadges.contains('deep_diver') || lifetimeMins >= 60;

    final newlyUnlocked = <String>[
      if (hasFirstFocus && !savedBadges.contains('first_focus')) 'first_focus',
      if (hasTaskCrusher && !savedBadges.contains('task_crusher')) 'task_crusher',
      if (hasStreak3 && !savedBadges.contains('streak_3')) 'streak_3',
      if (hasDeepDiver && !savedBadges.contains('deep_diver')) 'deep_diver',
    ];
    if (newlyUnlocked.isNotEmpty && profile != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(firebaseServiceProvider).unlockBadges(profile.uid, newlyUnlocked);
      });
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          physics: const BouncingScrollPhysics(),
          children: [
            // ─── Header ───────────────────────────────────────────────────────
            Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Analytics',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Your focus momentum & milestones',
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 13),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _showExportSheet(context, ref);
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isDark
                            ? AppColors.surfaceVariantDark
                            : AppColors.surfaceVariant,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 20),
                ),
              ],
            ),

            const SizedBox(height: 18),

            // ─── Gamified Focus Rank Hero Card ────────────────────────────────
            _RankHeroCard(
              rank: rank,
              xp: xp,
              streak: state.currentStreak,
              isDark: isDark,
            ),

            const SizedBox(height: 14),

            // ─── 3-Column Bento Stats (Today) ────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => showDailyFocusGoalDialog(
                      context,
                      ref,
                      settings.dailyFocusGoalMinutes,
                    ),
                    child: _MiniStatCard(
                      isDark: isDark,
                      label: 'Focus Today',
                      value: '${state.totalFocusMinutesToday}m',
                      sublabel: 'Goal ${settings.dailyFocusGoalMinutes}m ✎',
                      icon: Icons.timer_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStatCard(
                    isDark: isDark,
                    label: 'Today Tasks',
                    value: '${state.todayCompletionRate.round()}%',
                    sublabel: '${state.todayTasksCompleted}/${state.todayTasksTotal} done',
                    icon: Icons.check_circle_rounded,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStatCard(
                    isDark: isDark,
                    label: 'Score',
                    value: '${state.productivityScore.round()}',
                    sublabel: '0–100 today',
                    icon: Icons.bolt_rounded,
                    color: AppColors.warning,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ─── Focus Trend Chart ────────────────────────────────────────────
            const Text(
              'Focus Trend (Last 7 Days)',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Container(
              height: 215,
              padding: const EdgeInsets.fromLTRB(8, 22, 22, 10),
              decoration: _cardDecoration(isDark),
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: () {
                    final maxM = state.weeklyFocusMinutes.fold<double>(
                        0, (a, b) => a > b ? a : b);
                    return maxM <= 0 ? 30.0 : (maxM * 1.25).ceilToDouble();
                  }(),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (spots) => spots
                          .map(
                            (s) => LineTooltipItem(
                              '${s.y.round()} min',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFE5E7EB),
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        reservedSize: 26,
                        getTitlesWidget: (val, meta) {
                          if (val != val.roundToDouble()) {
                            return const SizedBox.shrink();
                          }
                          const weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                          final idx = val.toInt();
                          if (idx >= 0 && idx < 7) {
                            final day = DateTime.now().subtract(Duration(days: 6 - idx));
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                weekdayLetters[day.weekday - 1],
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        getTitlesWidget: (val, meta) => Text(
                          '${val.toInt()}m',
                          style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
                        ),
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: state.weeklyFocusMinutes
                          .asMap()
                          .entries
                          .map((e) => FlSpot(e.key.toDouble(), e.value))
                          .toList(),
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: AppColors.primary,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.primary.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ─── Gamified Milestones ──────────────────────────────────────────
            const Text(
              'Milestones',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: [
                _MilestoneTile(
                  isDark: isDark,
                  emoji: '🌱',
                  title: 'First Focus',
                  subtitle: 'Complete 1 session',
                  unlocked: hasFirstFocus,
                ),
                _MilestoneTile(
                  isDark: isDark,
                  emoji: '✅',
                  title: 'Task Crusher',
                  subtitle: 'Finish 5 tasks',
                  unlocked: hasTaskCrusher,
                ),
                _MilestoneTile(
                  isDark: isDark,
                  emoji: '🔥',
                  title: '3-Day Streak',
                  subtitle: 'Focus 3 days straight',
                  unlocked: hasStreak3,
                ),
                _MilestoneTile(
                  isDark: isDark,
                  emoji: '🧠',
                  title: 'Deep Diver',
                  subtitle: '60+ focus minutes',
                  unlocked: hasDeepDiver,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ─── Timer & Focus History ────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Timer & Focus History',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                Text(
                  '${sessions.length} sessions (30d)',
                  style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (sessions.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _cardDecoration(isDark),
                child: const Text(
                  'No focus sessions recorded yet. Complete a Timer, Pomodoro, or App Shield session to build your history.',
                  style: TextStyle(color: Color(0xFF6B7280), fontSize: 13, height: 1.4),
                ),
              )
            else
              ...sessions.take(10).map((s) => _SessionHistoryTile(session: s, isDark: isDark)),
          ],
        ),
      ),
    );
  }
}

// ─── Rank Logic & Widgets ─────────────────────────────────────────────────────

class _RankInfo {
  final int level;
  final String title;
  final int currentFloor;
  final int nextTarget;

  const _RankInfo({
    required this.level,
    required this.title,
    required this.currentFloor,
    required this.nextTarget,
  });
}

_RankInfo _computeRank(int xp) {
  if (xp < 60) {
    return const _RankInfo(level: 1, title: 'Starter', currentFloor: 0, nextTarget: 60);
  } else if (xp < 180) {
    return const _RankInfo(level: 2, title: 'Builder', currentFloor: 60, nextTarget: 180);
  } else if (xp < 420) {
    return const _RankInfo(level: 3, title: 'Deep Worker', currentFloor: 180, nextTarget: 420);
  } else if (xp < 900) {
    return const _RankInfo(level: 4, title: 'Monk Mode', currentFloor: 420, nextTarget: 900);
  } else {
    return const _RankInfo(level: 5, title: 'Grandmaster', currentFloor: 900, nextTarget: 1500);
  }
}

BoxDecoration _cardDecoration(bool isDark) {
  return BoxDecoration(
    color: isDark ? AppColors.surfaceDark : AppColors.surface,
    borderRadius: BorderRadius.circular(18),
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
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
  );
}

class _RankHeroCard extends StatelessWidget {
  final _RankInfo rank;
  final int xp;
  final int streak;
  final bool isDark;

  const _RankHeroCard({
    required this.rank,
    required this.xp,
    required this.streak,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final span = (rank.nextTarget - rank.currentFloor).clamp(1, 9999);
    final progress = ((xp - rank.currentFloor) / span).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF4F46E5), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.26),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'LEVEL ${rank.level}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '🔥 $streak day streak',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            rank.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$xp / ${rank.nextTarget} Focus XP',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  final bool isDark;
  final String label;
  final String value;
  final String sublabel;
  final IconData icon;
  final Color color;

  const _MiniStatCard({
    required this.isDark,
    required this.label,
    required this.value,
    required this.sublabel,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: _cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 11.5)),
          const SizedBox(height: 2),
          Text(sublabel, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 10.5)),
        ],
      ),
    );
  }
}

class _SessionHistoryTile extends StatelessWidget {
  final FocusSession session;
  final bool isDark;

  const _SessionHistoryTile({required this.session, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('MMM d, h:mm a').format(session.startTime.toLocal());
    final icon = session.type == SessionType.deepWork
        ? Icons.psychology_rounded
        : Icons.timer_rounded;
    final color = session.type == SessionType.deepWork
        ? AppColors.primary
        : AppColors.success;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: _cardDecoration(isDark),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.sessionName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  timeStr,
                  style: const TextStyle(color: Color(0xFF6B7280), fontSize: 11.5),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${session.actualDuration}m',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneTile extends StatelessWidget {
  final bool isDark;
  final String emoji;
  final String title;
  final String subtitle;
  final bool unlocked;

  const _MilestoneTile({
    required this.isDark,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.unlocked,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: unlocked
            ? AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.07)
            : (isDark ? AppColors.surfaceDark : AppColors.surface),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unlocked
              ? AppColors.primary.withValues(alpha: 0.4)
              : (isDark
                  ? AppColors.surfaceVariantDark.withValues(alpha: 0.8)
                  : AppColors.surfaceVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Text(
                unlocked ? emoji : '🔒',
                style: const TextStyle(fontSize: 20),
              ),
              const Spacer(),
              if (unlocked)
                const Icon(Icons.verified_rounded, color: AppColors.primary, size: 16),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: unlocked ? null : const Color(0xFF9CA3AF),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }
}

void _showExportSheet(BuildContext context, WidgetRef ref) {
  final tasks = ref.read(tasksProvider).valueOrNull ?? [];
  final sessions = ref.read(sessionsProvider).valueOrNull ?? [];
  final exporter = ExportService();

  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          const Text('Export Data', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined, color: AppColors.primary),
            title: const Text('Export Tasks (CSV)'),
            subtitle: Text('${tasks.length} tasks'),
            onTap: () async {
              Navigator.pop(ctx);
              await exporter.exportTasksToCSV(tasks);
            },
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.error),
            title: const Text('Export Tasks (PDF)'),
            subtitle: Text('${tasks.length} tasks'),
            onTap: () async {
              Navigator.pop(ctx);
              await exporter.exportTasksToPDF(tasks);
            },
          ),
          ListTile(
            leading: const Icon(Icons.timer_outlined, color: AppColors.success),
            title: const Text('Export Focus Sessions (CSV)'),
            subtitle: Text('${sessions.length} sessions'),
            onTap: () async {
              Navigator.pop(ctx);
              await exporter.exportSessionsToCSV(sessions);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
