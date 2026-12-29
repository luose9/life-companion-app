import '../models/schedule.dart';

/// A preference for lighter tasks changes order only, never deadlines.
List<Schedule> dailyPlan(List<Schedule> tasks, {required bool lighter}) {
  int rank(Schedule task) {
    if (task.status == 'done') return 10;
    final effort = const {'low': 0, 'medium': 1, 'high': 2}[task.energy] ?? 3;
    return (lighter ? effort * 2 : 0) + (task.priority == 'important' ? 0 : 1);
  }

  // Preserve the database's chronological order within each group.
  final items = tasks.asMap().entries.toList();
  items.sort((a, b) {
    final order = rank(a.value).compareTo(rank(b.value));
    return order == 0 ? a.key.compareTo(b.key) : order;
  });
  return items.map((entry) => entry.value).toList();
}

String stepDescription(String? original, String cue, String action) {
  final prefix = original?.trimRight() ?? '';
  final line = '当${cue.trim()}，我先${action.trim()}。';
  return prefix.isEmpty ? line : '$prefix\n$line';
}
