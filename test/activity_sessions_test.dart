import 'package:flutter_test/flutter_test.dart';
import 'package:life_companion_app/services/activity_sessions.dart';

void main() {
  test('专注暂停后保留目标，重复开始不会覆盖正在进行的目标', () {
    final session = FocusSessionManager();
    addTearDown(session.stopSession);
    session.startSession(gId: 7, title: '阅读');
    expect(session.isActive, isTrue);
    session.pauseSession();
    final paused = session.elapsed;
    session.startSession(gId: 8, title: '写作');
    expect(session.goalId, 7);
    expect(session.isPaused, isTrue);
    expect(session.elapsed, paused);
    session.resumeSession();
    expect(session.isPaused, isFalse);
    session.stopSession();
    expect(session.isActive, isFalse);
    expect(session.elapsed, Duration.zero);
  });
}
