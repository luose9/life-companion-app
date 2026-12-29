import 'package:flutter_test/flutter_test.dart';
import 'package:life_companion_app/models/schedule.dart';
import 'package:life_companion_app/models/workout.dart';
import 'package:life_companion_app/services/daily_plan.dart';

void main() {
  test('轻松模式改变排序，保留原始时间、优先级和已完成事项', () {
    final hard = Schedule(title: '写方案', priority: 'important', energy: 'high');
    final easy = Schedule(title: '浇花', energy: 'low', startTime: 10);
    final later = Schedule(title: '读一页', energy: 'low', startTime: 20);
    final done = Schedule(title: '吃早餐', status: 'done', energy: 'low');
    final tasks = [done, hard, easy, later];
    expect(dailyPlan(tasks, lighter: true), [easy, later, hard, done]);
    expect(dailyPlan(tasks, lighter: false), [hard, easy, later, done]);
    expect(tasks.first, done);
    expect(easy.startTime, 10);
    expect(hard.priority, 'important');
  });

  test('小步骤追加到原备注', () {
    expect(stepDescription('带钥匙', ' 晚饭后 ', ' 换鞋 '), '带钥匙\n当晚饭后，我先换鞋。');
  });

  test('旧运动记录使用起止时间，新记录排除暂停时间', () {
    final old = Workout.fromMap({'type': '跑步', 'start_time': 0, 'end_time': 600000});
    expect(old.durationMinutes, 10);
    old.activeMs = 360000;
    old.routeJson = '[]';
    final saved = Workout.fromMap(old.toMap());
    expect(saved.durationMinutes, 6);
    expect(saved.routeJson, '[]');
    expect(saved.endTime, 600000);
  });
}
