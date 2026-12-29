import 'package:flutter/material.dart';
import '../data/db_provider.dart';
import '../data/inspiration_dao.dart';
import '../models/inspiration.dart';

/// Calendar days use local midnight boundaries, even across daylight saving.
class DayReview {
  final DateTime date;
  final List<MapEntry<int, String>> events;
  final List<String> finished;
  final Inspiration? reflection;

  DayReview(this.date, this.events, this.finished, this.reflection);

  static Future<DayReview> read(DateTime date) async {
    final db = await DBProvider.db.database;
    final bounds = [
      DateUtils.dateOnly(date).millisecondsSinceEpoch,
      DateTime(date.year, date.month, date.day + 1).millisecondsSinceEpoch,
    ];
    final rows = await db.rawQuery('''
      SELECT timestamp AS moment, COALESCE(emoji, '') || '  ' ||
        COALESCE(mood_tag, '记录了心情') AS label FROM moods
        WHERE timestamp >= ? AND timestamp < ?
      UNION ALL
      SELECT start_time, '运动 · ' || type FROM workouts
        WHERE start_time >= ? AND start_time < ?
      UNION ALL
      SELECT timestamp, '随想 · ' || content FROM inspirations
        WHERE timestamp >= ? AND timestamp < ? AND record_type = 'thought'
          AND COALESCE(source, '') != '每日回顾' AND content IS NOT NULL
      ORDER BY moment
    ''', [...bounds, ...bounds, ...bounds]);
    final tasks = await db.query('schedules', columns: ['title'],
        where: "start_time >= ? AND start_time < ? AND status = 'done'",
        whereArgs: bounds, orderBy: 'start_time');
    final notes = await db.query('inspirations',
        where: "timestamp >= ? AND timestamp < ? AND source = '每日回顾' AND record_type = 'thought'",
        whereArgs: bounds, orderBy: 'timestamp DESC', limit: 1);
    return DayReview(date, [
      for (final row in rows) MapEntry(row['moment'] as int, row['label'] as String),
    ], [for (final row in tasks) row['title'] as String],
        notes.isEmpty ? null : Inspiration.fromMap(notes.first));
  }
}

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  final _today = DateUtils.dateOnly(DateTime.now());
  late DateTime _date = _today;
  late Future<DayReview> _review = DayReview.read(_date);

  void _select(DateTime day) {
    setState(() {
      _date = day;
      _review = DayReview.read(day);
    });
  }

  Future<void> _edit(DayReview day) async {
    var draft = day.reflection?.content ?? '';
    final text = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('${day.date.month} 月 ${day.date.day} 日 · 回顾'),
        scrollable: true,
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('什么让你轻松了一点？有什么让你觉得累？下次想怎么照顾自己？'),
          const SizedBox(height: 14),
          TextFormField(
            initialValue: draft,
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            onChanged: (value) => draft = value,
            decoration: const InputDecoration(
              hintText: '挑一个想说的就好',
              helperText: '保存在本机的「灵感 · 思考」中',
              border: OutlineInputBorder(),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () {
            if (draft.trim().isNotEmpty) Navigator.pop(ctx, draft.trim());
          }, child: const Text('保存')),
        ],
      ),
    );
    if (text == null || !mounted) return;
    final existing = day.reflection;
    final now = DateTime.now();
    final stamp = DateUtils.isSameDay(day.date, now)
        ? now : DateTime(day.date.year, day.date.month, day.date.day, 23, 59);
    final note = Inspiration(
      id: existing?.id, recordType: 'thought', source: '每日回顾',
      tags: existing?.tags, content: text,
      timestamp: existing?.timestamp ?? stamp.millisecondsSinceEpoch,
    );
    try {
      if (existing?.id == null) {
        await InspirationDao.insert(note);
      } else {
        await InspirationDao.update(note);
      }
      if (mounted) _select(_date);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('回顾未保存'),
          action: SnackBarAction(label: '重新编辑', onPressed: () =>
              _edit(DayReview(day.date, day.events, day.finished, note))),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('回看这七天')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              for (var i = 6; i >= 0; i--)
                _dayButton(DateTime(_today.year, _today.month, _today.day - i)),
            ]),
          ),
          Expanded(child: FutureBuilder<DayReview>(
            future: _review,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: TextButton(onPressed: () => _select(_date),
                    child: const Text('读取失败，重新加载')));
              }
              final day = snapshot.requireData;
              return ListView(padding: const EdgeInsets.all(18), children: [
                Text('${_date.month} 月 ${_date.day} 日',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 14),
                Material(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(day.reflection?.content ?? '这一天，有什么想记住的？'),
                    subtitle: Text(day.reflection == null ? '写一句回顾' : '编辑回顾'),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _edit(day),
                  ),
                ),
                const SizedBox(height: 18),
                if (day.events.isEmpty && day.finished.isEmpty)
                  const Text('这天没有留下记录。可以直接翻到另一天。'),
                for (final event in day.events)
                  ListTile(
                    leading: Text(TimeOfDay.fromDateTime(
                        DateTime.fromMillisecondsSinceEpoch(event.key)).format(context)),
                    title: Text(event.value),
                  ),
                if (day.finished.isNotEmpty) ...[
                  const Divider(),
                  const Text('这一天的日程 · 已完成'),
                  for (final task in day.finished)
                    ListTile(leading: const Icon(Icons.check_circle_outline), title: Text(task)),
                ],
              ]);
            },
          )),
        ]),
      ))),
    );
  }

  Widget _dayButton(DateTime day) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: ChoiceChip(
      showCheckmark: false,
      label: Text(day == _today ? '今天' : '${day.day} 日'),
      selected: day == _date,
      onSelected: (_) => _select(day),
    ),
  );
}
