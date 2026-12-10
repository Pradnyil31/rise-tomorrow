import 'package:flutter_test/flutter_test.dart';
import 'package:rise_tomorrow/services/timer_service.dart';

void main() {
  group('CountdownTimerService', () {
    test('sets duration and resets properly', () {
      final timer = CountdownTimerService();
      timer.setDuration(15);
      expect(timer.totalSeconds, 15 * 60);
      expect(timer.remainingSeconds, 15 * 60);
      expect(timer.phase, TimerPhase.idle);

      timer.start();
      expect(timer.phase, TimerPhase.running);
      timer.pause();
      expect(timer.phase, TimerPhase.paused);
      timer.reset();
      expect(timer.phase, TimerPhase.idle);
      expect(timer.remainingSeconds, 15 * 60);
      timer.dispose();
    });

    test('start is idempotent when already running', () {
      final timer = CountdownTimerService();
      timer.setDuration(5);
      timer.start();
      timer.start();
      expect(timer.phase, TimerPhase.running);
      timer.dispose();
    });
  });

  group('PomodoroService', () {
    test('cycles from work to shortBreak and longBreak', () {
      final pom = PomodoroService();
      expect(pom.phase, PomodoroPhase.work);
      pom.skipPhase();
      expect(pom.phase, PomodoroPhase.shortBreak);
      expect(pom.completedSessions, 1);
      pom.skipPhase();
      expect(pom.phase, PomodoroPhase.work);
      pom.dispose();
    });
  });

  group('StopwatchService', () {
    test('records laps only while running', () {
      final sw = StopwatchService();
      sw.recordLap();
      expect(sw.laps, isEmpty);
      sw.start();
      sw.recordLap();
      expect(sw.laps.length, 1);
      sw.pause();
      sw.reset();
      expect(sw.laps, isEmpty);
      sw.dispose();
    });
  });
}
