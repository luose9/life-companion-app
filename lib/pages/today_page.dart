import 'dart:async';
import 'package:flutter/material.dart';
import '../data/inspiration_dao.dart';
import '../data/mood_dao.dart';
import '../data/schedule_dao.dart';
import '../models/inspiration.dart';
import '../models/mood.dart';
import '../models/schedule.dart';
import '../services/activity_sessions.dart';
import 'live_tracking_page.dart';
import 'review_page.dart';
import '../services/schedule_alerts.dart';
import '../services/app_settings_service.dart';
import '../services/daily_plan.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({super.key, this.onOpen, this.settingsRevision = 0});
  final int settingsRevision;
  final ValueChanged<int>? onOpen;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with WidgetsBindingObserver {
  static const moods = [
    ('😊', '开心'), ('😌', '平静'), ('😴', '疲惫'),
    ('😤', '烦躁'), ('😢', '难过'), ('🤷', '说不清'),
  ];
  final _input = TextEditingController();
  final _session = WorkoutSessionManager.instance;
  DateTime _now = DateTime.now();
  List<Schedule> _tasks = [];
  Mood? _latest;
  String? _thought;
  bool _writing = false, _failed = false, _loaded = false, _note = false;
  Timer? _refresh;
  bool _expanded = false;
  bool _minimal = false, _hideNumbers = false, _lighter = false;

  @override
  void didUpdateWidget(TodayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settingsRevision != oldWidget.settingsRevision) _load();
  }

  Future<void> _review() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewPage()));
    if (mounted) await _load();
  }

  Future<void> _step(Schedule task) async {
    String cue = '', action = '';
    final description = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: Text(task.title),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('选一个熟悉的时刻，接上一件很容易开始的小事。'),
          TextField(
            autofocus: true,
            decoration: const InputDecoration(labelText: '当……', hintText: '比如，吃完晚饭'),
            onChanged: (text) => update(() => cue = text),
          ),
          TextField(
            decoration: const InputDecoration(labelText: '我先……', hintText: '比如，穿上跑鞋走到楼下'),
            onChanged: (text) => update(() => action = text),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: cue.trim().isEmpty || action.trim().isEmpty ? null :
                () => Navigator.pop(ctx, stepDescription(task.description, cue, action)),
            child: const Text('添加到日程备注'),
          ),
        ],
      )),
    );
    if (description == null || !mounted) return;
    await _save(() async {
      final copy = Schedule.fromMap(task.toMap())..description = description;
      await ScheduleDao.updateSchedule(copy);
    });
  }

  int _request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = DateTime.now();
      if (now.hour != _now.hour || !DateUtils.isSameDay(now, _now)) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    final now = DateTime.now();
    final start = DateUtils.dateOnly(now).millisecondsSinceEpoch;
    final end = DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch;
    try {
      final minimal = await AppSettingsService.isMinimalMode();
      final hidden = await AppSettingsService.isHideNumbers();
      final tasks = await ScheduleDao.getByDate(now);
      final records = await MoodDao.getByDateRange(start, end);
      final idea = await InspirationDao.latestBetween(start, end);
      if (!mounted || request != _request) return;
      setState(() {
        if (!DateUtils.isSameDay(now, _now) || _minimal != minimal) {
          _expanded = false;
          _lighter = false;
        }
        _minimal = minimal;
        _hideNumbers = hidden;
        _now = now;
        _tasks = tasks;
        _latest = records.isEmpty ? null : records.first;
        _thought = idea?.content;
        _failed = false;
        _loaded = true;
      });
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  Future<void> _save(Future<void> Function() action) async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      await action();
      if (mounted) await _load();
    } catch (_) {
      _message('没有保存成功，请再试一次');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  void _capture() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final note = _note;
    _save(() async {
      if (note) {
        await InspirationDao.insert(Inspiration(
          recordType: 'thought', content: text,
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ));
      } else {
        if (await ScheduleDao.countTodayByPriority('normal') >= 5) {
          _message('今天已有 5 件普通待办，可以先存为随想');
          return;
        }
        await ScheduleDao.insertSchedule(Schedule(
          title: text, startTime: DateTime.now().millisecondsSinceEpoch,
        ));
      }
      if (!mounted) return;
      _input.clear();
      FocusScope.of(context).unfocus();
      _message(note ? '已存入灵感' : '已加入今日日程，不设提醒');
    });
  }

  Future<void> _run() async {
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => LiveTrackingPage(
        workoutType: _session.isActive ? _session.workoutType : '跑步',
      ),
    ));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = Theme.of(context).textTheme.titleMedium;
    final hour = _now.hour;
    final greeting = hour < 5 ? '夜深了' : hour < 12 ? '早上好'
        : hour < 18 ? '下午好' : '晚上好';
    final night = hour >= 18 || hour < 5;
    final done = _tasks.where((t) => t.status == 'done');
    final ordered = dailyPlan(_tasks, lighter: _lighter);
    final limit = _minimal || _lighter ? 1 : 3;
    final latest = _latest;
    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!_minimal) ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: CustomPaint(
                painter: _Hills(night),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 23, 18, 42),
                  child: DefaultTextStyle(
                    style: const TextStyle(color: Colors.white, height: 1.5),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_now.month} 月 ${_now.day} 日    星期${"一二三四五六日"[_now.weekday - 1]}'),
                      Text(greeting, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
                      Text(night ? '今天有什么想留住的瞬间？' : '今天，想把时间留给什么？'),
                    ]),
                  ),
                ),
              ),
            ),
            Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
              FilterChip(
                label: const Text('想轻松一点'),
                selected: _lighter,
                onSelected: (value) => setState(() {
                  _lighter = value;
                  _expanded = false;
                }),
              ),
              TextButton.icon(onPressed: _review, icon: const Icon(Icons.history),
                  label: const Text('七天回顾')),
            ]),
            if (_lighter)
              const Text('优先显示一件省力的事。时间和提醒保持不变，也可以先休息。'),
            Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('此刻的心情', style: title),
              TextButton(
                onPressed: () => widget.onOpen?.call(2),
                child: Text(latest == null ? '心情记录 ›' : '上次 · ${latest.moodTag ?? latest.emoji ?? "已记录"} ›'),
              ),
            ]),
            Wrap(alignment: WrapAlignment.spaceEvenly, runSpacing: 6, children: [
              for (final mood in moods)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 68),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    foregroundColor: colors.onSurface,
                    backgroundColor: latest?.moodTag == mood.$2
                        ? colors.secondaryContainer : null,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _writing ? null : () => _save(() async {
                    await MoodDao.insertMood(Mood(emoji: mood.$1, moodTag: mood.$2,
                        timestamp: DateTime.now().millisecondsSinceEpoch));
                    _message('已记下此刻的${mood.$2}');
                  }),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(mood.$1, style: const TextStyle(fontSize: 25)),
                    Text(mood.$2, style: const TextStyle(fontSize: 12)),
                  ]),
                ),
            ]),
            const SizedBox(height: 16),
            Material(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(spacing: 8, children: [
                    for (final note in [false, true])
                      ChoiceChip(
                        label: Text(note ? '随想' : '待办'),
                        selected: _note == note,
                        onSelected: _writing ? null : (_) => setState(() => _note = note),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _input,
                    readOnly: _writing,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _capture(),
                    decoration: InputDecoration(
                      hintText: _note ? '写下刚刚想到的事' : '比如，晚饭后散步十分钟',
                      filled: true, fillColor: colors.surface,
                      border: OutlineInputBorder(borderSide: BorderSide.none,
                          borderRadius: BorderRadius.circular(16)),
                      suffixIcon: IconButton.filled(
                        tooltip: _note ? '保存随想' : '加入今天',
                        onPressed: _writing ? null : _capture,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ),
                  ),
                  if (_failed)
                    TextButton(onPressed: _load, child: const Text('读取失败，点此重试'))
                  else if (!_loaded)
                    const LinearProgressIndicator()
                  else if (_note)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_thought ?? '回看灵感', maxLines: 3, overflow: TextOverflow.ellipsis),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => widget.onOpen?.call(9),
                    )
                  else ...[
                    Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(ordered.isEmpty ? '今天还有留白' : _hideNumbers ? '今天的安排' : '今天已完成 ${done.length} 件', style: title),
                      TextButton(onPressed: () => widget.onOpen?.call(3), child: const Text('全部日程 ›')),
                    ]),
                    for (final task in ordered.take(_expanded ? ordered.length : limit))
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: task.status == 'done',
                        title: Text(task.title, style: TextStyle(
                          decoration: task.status == 'done' ? TextDecoration.lineThrough : null,
                        )),
                        secondary: task.status == 'done' ? null : PopupMenuButton<String>(
                          tooltip: '调整计划',
                          enabled: !_writing,
                          onSelected: (choice) {
                            if (choice == 'step') {
                              _step(task);
                            } else {
                              _save(() async {
                                final copy = Schedule.fromMap(task.toMap());
                                await ScheduleDao.postponeToTomorrow(copy);
                                await ScheduleAlerts.cancel(task);
                                _message('已移到明天，不设提醒');
                              });
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'step', child: Text('拆成容易开始的一步')),
                            if (!ScheduleAlerts.recurring(task))
                              const PopupMenuItem(value: 'later', child: Text('移到明天 · 不提醒')),
                          ],
                        ),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(task.startTime!)).format(context)}${task.priority == "important" ? " · 重要" : ""}'),
                          if (task.description?.isNotEmpty == true) Text(task.description!),
                        ]),
                        onChanged: _writing ? null : (checked) => _save(() async {
                          final copy = Schedule.fromMap(task.toMap())
                            ..status = checked == true ? 'done' : 'pending';
                          await ScheduleDao.updateSchedule(copy);
                          if (checked == true && mounted) {
                            _message('已完成，可取消勾选');
                          }
                          if (!ScheduleAlerts.recurring(task)) {
                            if (checked == true) {
                              await ScheduleAlerts.cancel(task);
                            } else if (task.startTime! > DateTime.now().millisecondsSinceEpoch) {
                              if (task.status != 'postponed') await ScheduleAlerts.schedule(copy);
                            }
                          }
                        }),
                      ),
                    if (ordered.length > limit)
                      TextButton(
                        onPressed: () => setState(() => _expanded = !_expanded),
                        child: Text(_expanded ? '收起' : _hideNumbers ? '展开全部' : '查看其余 ${ordered.length - limit} 件'),
                      ),
                  ],
                ]),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(alignment: WrapAlignment.spaceEvenly, children: [
              FilledButton.icon(onPressed: _run, icon: const Icon(Icons.directions_run),
                  label: Text(_session.isActive ? '返回${_session.workoutType}' : '去跑步')),
              TextButton.icon(onPressed: () => widget.onOpen?.call(4),
                  icon: const Icon(Icons.wallet_outlined), label: const Text('记账')),
              TextButton.icon(onPressed: () => widget.onOpen?.call(0),
                  icon: const Icon(Icons.flag_outlined), label: const Text('目标')),
            ]),
          ]),
        )),
      ),
    );
  }
}

class _Hills extends CustomPainter {
  const _Hills(this.night);
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint();
    canvas.drawRect(Offset.zero & size, paint..shader = LinearGradient(
      colors: night
          ? const [Color(0xff24294f), Color(0xff746592)]
          : const [Color(0xff124b48), Color(0xff398375)],
    ).createShader(Offset.zero & size));
    paint.shader = null;
    final sun = Offset(w * .82, h * .32);
    canvas.drawCircle(sun, 37, paint..color = Colors.white12);
    canvas.drawCircle(sun, 25, paint..color = night ? Colors.white : const Color(0xffffda94));
    for (var i = 0; i < 3; i++) {
      final y = h - 36 + i * 14;
      final path = Path()
        ..moveTo(0, y)
        ..cubicTo(w * .4, y + 36, w * .64, y - 52, w, y - 28 + i * 12)
        ..lineTo(w, h)..lineTo(0, h)..close();
      canvas.drawPath(path, paint..color = [Colors.white12, Colors.black12, Colors.black26][i]);
    }
  }

  @override
  bool shouldRepaint(_Hills oldDelegate) => oldDelegate.night != night;
}
