import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../services/notification_service.dart';
import '../providers/tasks_provider.dart';
import 'sessions_provider.dart';

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, UserSettings>((ref) {
  // Initialize from loaded profile if available
  final profile = ref.watch(userProfileProvider).valueOrNull;
  return SettingsNotifier(ref, profile?.settings ?? const UserSettings());
});

class SettingsNotifier extends StateNotifier<UserSettings> {
  final Ref _ref;

  SettingsNotifier(this._ref, UserSettings initial) : super(initial) {
    NotificationService().notificationsEnabled = initial.notifications;
    // Auto-sync when profile loads
    _ref.listen(userProfileProvider, (_, next) {
      next.whenData((profile) {
        if (profile != null) {
          state = profile.settings;
          NotificationService().notificationsEnabled = profile.settings.notifications;
        }
      });
    });
  }

  Future<void> toggleDarkMode() async => _update(state.copyWith(darkMode: !state.darkMode));
  Future<void> toggleNotifications() async => _update(state.copyWith(notifications: !state.notifications));
  Future<void> toggleBiometric() async => _update(state.copyWith(biometricAuth: !state.biometricAuth));
  Future<void> setFocusDuration(int minutes) async =>
      _update(state.copyWith(defaultFocusDuration: minutes));
  Future<void> setDailyFocusGoal(int minutes) async =>
      _update(state.copyWith(dailyFocusGoalMinutes: minutes));

  Future<void> addSchedule(BlockSchedule schedule) async {
    final List<BlockSchedule> list = List.from(state.schedules)..add(schedule);
    await _update(state.copyWith(schedules: list));
  }

  Future<void> updateSchedule(BlockSchedule schedule) async {
    final List<BlockSchedule> list = state.schedules.map((s) => s.id == schedule.id ? schedule : s).toList();
    await _update(state.copyWith(schedules: list));
  }

  Future<void> removeSchedule(String id) async {
    final List<BlockSchedule> list = state.schedules.where((s) => s.id != id).toList();
    await _update(state.copyWith(schedules: list));
  }

  Future<void> toggleSchedule(String id) async {
    final List<BlockSchedule> list = state.schedules.map((s) {
      if (s.id == id) return s.copyWith(isEnabled: !s.isEnabled);
      return s;
    }).toList();
    await _update(state.copyWith(schedules: list));
  }

  Future<void> _update(UserSettings settings) async {
    state = settings;
    NotificationService().notificationsEnabled = settings.notifications;
    final profile = _ref.read(userProfileProvider).valueOrNull;
    if (profile != null) {
      final updated = profile.copyWith(settings: settings);
      await _ref.read(firebaseServiceProvider).saveUserProfile(updated);
    }
  }
}

// ─── Analytics (Purely Reactive) ─────────────────────────────────────────────

final analyticsProvider = Provider<AnalyticsState>((ref) {
  final tasks = ref.watch(tasksProvider).valueOrNull ?? [];
  final sessions = ref.watch(sessionsProvider).valueOrNull ?? [];
  final settings = ref.watch(settingsProvider);

  final completed = tasks.where((t) => t.isCompleted).length;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  bool isSameDay(DateTime d) =>
      d.year == today.year && d.month == today.month && d.day == today.day;

  // Today-only tasks: created today, due today, or completed today
  final todayTasks = tasks.where((t) {
    return isSameDay(t.createdAt) ||
        (t.dueDate != null && isSameDay(t.dueDate!)) ||
        (t.completedAt != null && isSameDay(t.completedAt!));
  }).toList();
  final todayTotal = todayTasks.length;
  final todayCompleted = todayTasks.where((t) => t.isCompleted).length;
  final todayRate = todayTotal == 0 ? 0.0 : (todayCompleted / todayTotal) * 100.0;

  int focusToday = 0;
  for (var s in sessions) {
    final sDate = DateTime(s.startTime.year, s.startTime.month, s.startTime.day);
    if (sDate == today) {
      focusToday += s.actualDuration;
    }
  }

  List<double> weekly = List.filled(7, 0.0);
  int focusWeek = 0;
  for (var s in sessions) {
    final sDate = DateTime(s.startTime.year, s.startTime.month, s.startTime.day);
    final daysAgo = today.difference(sDate).inDays;
    if (daysAgo >= 0 && daysAgo < 7) {
      weekly[6 - daysAgo] += s.actualDuration.toDouble();
      focusWeek += s.actualDuration;
    }
  }

  int streak = 0;
  DateTime checkDate = today;
  while (true) {
    bool hasFocus = sessions.any((s) {
      final sDate = DateTime(s.startTime.year, s.startTime.month, s.startTime.day);
      return sDate == checkDate;
    });
    if (hasFocus) {
      streak++;
      checkDate = checkDate.subtract(const Duration(days: 1));
    } else {
      if (checkDate == today) {
        checkDate = checkDate.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
  }

  // Productivity Score (0..100): 50 pts from Daily Focus Goal + 50 pts from Today's Task Completion
  final goalMins = settings.dailyFocusGoalMinutes.clamp(1, 1440);
  final focusRatio = (focusToday / goalMins).clamp(0.0, 1.0);
  final taskRatio = todayTotal == 0 ? 0.0 : (todayCompleted / todayTotal);
  final score = (focusRatio * 50.0) + (taskRatio * 50.0);

  return AnalyticsState(
    completedTasksTotal: completed,
    todayTasksTotal: todayTotal,
    todayTasksCompleted: todayCompleted,
    todayCompletionRate: todayRate,
    totalFocusMinutesToday: focusToday,
    totalFocusMinutesWeek: focusWeek,
    currentStreak: streak,
    weeklyFocusMinutes: weekly,
    productivityScore: score.clamp(0.0, 100.0),
  );
});

class AnalyticsState {
  final int totalFocusMinutesToday;
  final int totalFocusMinutesWeek;
  final int completedTasksTotal;
  final int todayTasksTotal;
  final int todayTasksCompleted;
  final double todayCompletionRate; // 0..100 based on today's tasks only
  final int currentStreak;
  final List<double> weeklyFocusMinutes; // last 7 days
  final double productivityScore;

  const AnalyticsState({
    this.totalFocusMinutesToday = 0,
    this.totalFocusMinutesWeek = 0,
    this.completedTasksTotal = 0,
    this.todayTasksTotal = 0,
    this.todayTasksCompleted = 0,
    this.todayCompletionRate = 0.0,
    this.currentStreak = 0,
    this.weeklyFocusMinutes = const [0, 0, 0, 0, 0, 0, 0],
    this.productivityScore = 0.0,
  });
}
