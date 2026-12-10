import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../config/theme.dart';
import '../../providers/app_blocker_provider.dart';
import '../../providers/timer_provider.dart';
import '../../services/timer_service.dart';
import '../../utils/extensions.dart';
import '../../widgets/timer/circular_timer_painter.dart';

class TimerScreen extends ConsumerStatefulWidget {
  const TimerScreen({super.key});

  @override
  ConsumerState<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends ConsumerState<TimerScreen> {
  int _selectedIndex = 1; // Default to Focus Timer

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const labels = ['Stopwatch', 'Timer', 'Pomodoro'];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ─── Header & Segmented Pill Switcher ────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Focus Timer',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceDark
                          : AppColors.surfaceVariant.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: List.generate(labels.length, (i) {
                        final selected = _selectedIndex == i;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedIndex = i);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selected
                                    ? (isDark ? AppColors.primary : AppColors.surface)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: selected && !isDark
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.05),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                labels[i],
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                  color: selected
                                      ? (isDark ? Colors.white : AppColors.onSurface)
                                      : const Color(0xFF6B7280),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),

            // ─── Active Tab Body ─────────────────────────────────────────────
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: const [
                  _StopwatchTab(),
                  _CountdownTab(),
                  _PomodoroTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Stopwatch Tab ────────────────────────────────────────────────────────────

class _StopwatchTab extends ConsumerWidget {
  const _StopwatchTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sw = ref.watch(stopwatchProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        const SizedBox(height: 20),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
          decoration: _timerCardDecoration(isDark),
          child: Column(
            children: [
              Text(
                sw.elapsed.formattedWithMs,
                style: const TextStyle(
                  fontSize: 50,
                  fontWeight: FontWeight.w300,
                  letterSpacing: 2,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ControlBtn(
                    icon: Icons.flag_outlined,
                    color: AppColors.info,
                    onTap: sw.isRunning
                        ? () {
                            HapticFeedback.lightImpact();
                            sw.recordLap();
                          }
                        : null,
                  ),
                  const SizedBox(width: 24),
                  _BigPlayBtn(
                    isRunning: sw.isRunning,
                    color: AppColors.primary,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      sw.isRunning ? sw.pause() : sw.start();
                    },
                  ),
                  const SizedBox(width: 24),
                  _ControlBtn(
                    icon: Icons.refresh_rounded,
                    color: AppColors.error,
                    onTap: sw.isRunning
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            sw.reset();
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
        if (sw.laps.isNotEmpty) ...[
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: sw.laps.length,
              itemBuilder: (ctx, i) {
                final lap = sw.laps[sw.laps.length - 1 - i];
                return ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 15,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: Text(
                      '${lap.number}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  title: Text(
                    lap.elapsed.formattedWithMs,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  trailing: Text(
                    '+ ${lap.lapTime.formatted}',
                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13),
                  ),
                );
              },
            ),
          ),
        ] else
          const Spacer(),
      ],
    );
  }
}

// ─── Countdown Tab ────────────────────────────────────────────────────────────

class _CountdownTab extends ConsumerWidget {
  const _CountdownTab();

  static const _presets = [5, 15, 25, 45, 60];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cd = ref.watch(countdownProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final progressColor = timerProgressColor(cd.progress);
    final selectedMins = cd.totalSeconds ~/ 60;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: _timerCardDecoration(isDark),
            child: Column(
              children: [
                SizedBox(
                  width: 220,
                  height: 220,
                  child: CustomPaint(
                    painter: CircularTimerPainter(
                      progress: cd.phase == TimerPhase.idle ? 1.0 : cd.progress,
                      progressColor: progressColor,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatSeconds(cd.remainingSeconds),
                            style: const TextStyle(
                              fontSize: 44,
                              fontWeight: FontWeight.w300,
                              letterSpacing: 1.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            cd.phase == TimerPhase.completed
                                ? 'Session Complete 🎉'
                                : cd.phase == TimerPhase.running
                                    ? 'Stay focused'
                                    : '$selectedMins min session',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cd.phase == TimerPhase.completed
                                  ? AppColors.success
                                  : const Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ControlBtn(
                      icon: Icons.refresh_rounded,
                      color: AppColors.error,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        cd.reset();
                      },
                    ),
                    const SizedBox(width: 24),
                    _BigPlayBtn(
                      isRunning: cd.phase == TimerPhase.running,
                      color: progressColor,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        if (cd.phase == TimerPhase.running) {
                          ref.read(countdownProvider).pause();
                        } else if (cd.phase != TimerPhase.completed) {
                          ref.read(countdownProvider).start();
                        } else {
                          ref.read(countdownProvider).reset();
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (cd.phase == TimerPhase.idle || cd.phase == TimerPhase.completed)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _presets.map((min) {
                final isSelected = selectedMins == min;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(countdownProvider).setDuration(min);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : (isDark ? AppColors.surfaceDark : AppColors.surface),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark
                                    ? AppColors.surfaceVariantDark
                                    : AppColors.surfaceVariant),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${min}m',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

          const SizedBox(height: 14),
          const _ShieldBanner(),
        ],
      ),
    );
  }
}

// ─── Pomodoro Tab ─────────────────────────────────────────────────────────────

class _PomodoroTab extends ConsumerWidget {
  const _PomodoroTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pom = ref.watch(pomodoroProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWork = pom.phase == PomodoroPhase.work;

    final phaseColor = isWork ? AppColors.primary : AppColors.success;
    final phaseLabel = switch (pom.phase) {
      PomodoroPhase.work => 'Deep Work',
      PomodoroPhase.shortBreak => 'Short Break',
      PomodoroPhase.longBreak => 'Long Break',
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
            decoration: _timerCardDecoration(isDark),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: phaseColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    phaseLabel,
                    style: TextStyle(
                      color: phaseColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 210,
                  height: 210,
                  child: CustomPaint(
                    painter: CircularTimerPainter(
                      progress: pom.timerPhase == TimerPhase.idle ? 1.0 : pom.progress,
                      progressColor: phaseColor,
                    ),
                    child: Center(
                      child: Text(
                        formatSeconds(pom.remainingSeconds),
                        style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w300,
                          letterSpacing: 1.5,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(pom.sessionsBeforeLongBreak, (i) {
                    final done = i < pom.completedSessions % pom.sessionsBeforeLongBreak;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      width: done ? 26 : 18,
                      height: 8,
                      decoration: BoxDecoration(
                        color: done ? AppColors.primary : AppColors.outlineColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 6),
                Text(
                  '${pom.completedSessions} sessions completed',
                  style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ControlBtn(
                      icon: Icons.refresh_rounded,
                      color: AppColors.error,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        pom.reset();
                      },
                    ),
                    const SizedBox(width: 24),
                    _BigPlayBtn(
                      isRunning: pom.timerPhase == TimerPhase.running,
                      color: phaseColor,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        if (pom.timerPhase == TimerPhase.running) {
                          ref.read(pomodoroProvider).pause();
                        } else {
                          ref.read(pomodoroProvider).start();
                        }
                      },
                    ),
                    const SizedBox(width: 24),
                    _ControlBtn(
                      icon: Icons.skip_next_rounded,
                      color: AppColors.warning,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        pom.skipPhase();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const _ShieldBanner(),
        ],
      ),
    );
  }
}

// ─── Shared Controls ──────────────────────────────────────────────────────────

BoxDecoration _timerCardDecoration(bool isDark) {
  return BoxDecoration(
    color: isDark ? AppColors.surfaceDark : AppColors.surface,
    borderRadius: BorderRadius.circular(24),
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
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
  );
}

class _ShieldBanner extends ConsumerWidget {
  const _ShieldBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocking = ref.watch(blockingProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = blocking.isActive;

    return GestureDetector(
      onTap: () => context.go('/blocker'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: active
              ? AppColors.success.withValues(alpha: 0.1)
              : (isDark ? AppColors.surfaceDark : AppColors.surface),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active
                ? AppColors.success.withValues(alpha: 0.35)
                : (isDark ? AppColors.surfaceVariantDark : AppColors.surfaceVariant),
          ),
        ),
        child: Row(
          children: [
            Icon(
              active ? Icons.shield_rounded : Icons.shield_outlined,
              color: active ? AppColors.success : AppColors.primary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                active
                    ? 'App Shield is active (${blocking.selectedPackages.length} blocked)'
                    : 'Pair with App Shield to block distractions',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active ? AppColors.success : null,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: Color(0xFF9CA3AF)),
          ],
        ),
      ),
    );
  }
}

class _BigPlayBtn extends StatelessWidget {
  final bool isRunning;
  final Color color;
  final VoidCallback? onTap;

  const _BigPlayBtn({required this.isRunning, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(
          isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
          color: Colors.white,
          size: 36,
        ),
      ),
    );
  }
}

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _ControlBtn({required this.icon, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.3 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 24),
        ),
      ),
    );
  }
}
