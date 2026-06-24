import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/focus_session_dao.dart';
import '../models/focus_session.dart';
import '../services/session_manager.dart';
import '../widgets/charts.dart';
import 'focus_records_page.dart';

// 番茄tudo 蓝色主色
const _kBlue = Color(0xFF2B6BE8);

// ── 全局格式化辅助 ───────────────────────────────────────
String _fmtSec(int sec) {
  final h = sec ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  if (h > 0 && m > 0) return '$h小时$m分钟';
  if (h > 0) return '$h小时';
  return '$m分钟';
}

String _fmtTimer(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

// ─────────────────────────────────────────────────────────
class FocusPage extends StatefulWidget {
  const FocusPage({super.key});

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('专注'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.list_alt_outlined),
            tooltip: '专注记录',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const FocusRecordsPage())),
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          labelColor: _kBlue,
          indicatorColor: _kBlue,
          indicatorWeight: 3,
          unselectedLabelColor: Colors.grey,
          tabs: const [Tab(text: '计时器'), Tab(text: '统计数据')],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [_TimerTab(), _StatsTab()],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  计时器 Tab
// ═══════════════════════════════════════════════════════════
class _TimerTab extends StatefulWidget {
  const _TimerTab();

  @override
  State<_TimerTab> createState() => _TimerTabState();
}

class _TimerTabState extends State<_TimerTab> {
  final _mgr = FocusSessionManager.instance;
  static const _prefsKey = 'focus_labels_v2';
  List<String> _labels = [];
  String _selectedLabel = '';
  List<FocusSession> _todaySessions = [];

  @override
  void initState() {
    super.initState();
    _loadLabels();
    _loadTodaySessions();
  }

  Future<void> _loadLabels() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_prefsKey) ??
        ['学习', '工作', '阅读', '写作', '复习', '练习'];
    if (mounted) {
      setState(() {
        _labels = list;
        if (_selectedLabel.isEmpty && list.isNotEmpty) {
          _selectedLabel = list.first;
        }
      });
    }
  }

  Future<void> _saveLabels() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, _labels);
  }

  Future<void> _loadTodaySessions() async {
    final now = DateTime.now();
    final from =
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final sessions =
        await FocusSessionDao.getByDateRange(from, from + 86400000);
    if (mounted) setState(() => _todaySessions = sessions);
  }

  void _showAddLabelDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('新建专注标签'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration:
              const InputDecoration(hintText: '如：高等数学、英语单词、读书'),
          maxLength: 20,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('取消')),
          ElevatedButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isNotEmpty && !_labels.contains(name)) {
                setState(() {
                  _labels.insert(0, name);
                  _selectedLabel = name;
                  if (_labels.length > 30) _labels = _labels.sublist(0, 30);
                });
                _saveLabels();
              }
              Navigator.pop(c);
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }

  void _showRenameLabelDialog(BuildContext context) {
    final ctrl = TextEditingController(text: _mgr.goalTitle);
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('编辑专注标签'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(
            hintText: '输入新的标签名',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('取消')),
          ElevatedButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) {
                _mgr.renameSession(name);
                setState(() => _selectedLabel = name);
              }
              Navigator.pop(c);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _showManageLabels() {
    showModalBottomSheet(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('管理标签',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            Flexible(
              child: ReorderableListView(
                shrinkWrap: true,
                children: _labels.asMap().entries.map((e) {
                  return ListTile(
                    key: ValueKey(e.value),
                    title: Text(e.value),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.drag_handle, color: Colors.grey),
                        IconButton(
                          icon: const Icon(Icons.close,
                              size: 18, color: Colors.red),
                          onPressed: () {
                            setS(() => _labels.removeAt(e.key));
                            setState(() {
                              if (_selectedLabel == e.value &&
                                  _labels.isNotEmpty) {
                                _selectedLabel = _labels.first;
                              }
                            });
                            _saveLabels();
                          },
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onReorder: (old, nw) {
                  setS(() {
                    if (nw > old) nw--;
                    final item = _labels.removeAt(old);
                    _labels.insert(nw, item);
                  });
                  setState(() {});
                  _saveLabels();
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        );
      }),
    );
  }

  void _start() {
    if (_selectedLabel.isEmpty) return;
    _mgr.startSession(gId: 0, title: _selectedLabel);
  }

  void _pause() => _mgr.pauseSession();
  void _resume() => _mgr.resumeSession();

  Future<void> _stop() async {
    final elapsed = _mgr.elapsed;
    final startTime = _mgr.startTime;
    final label = _mgr.goalTitle;

    if (elapsed.inSeconds < 10) {
      _mgr.stopSession();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('专注时间太短，未保存')));
      }
      return;
    }

    final session = FocusSession(
      goalId: _mgr.goalId ?? 0,
      label: label,
      startTime: startTime!.millisecondsSinceEpoch,
      endTime: DateTime.now().millisecondsSinceEpoch,
      durationSeconds: elapsed.inSeconds,
    );
    await FocusSessionDao.insert(session);
    _mgr.stopSession();
    await _loadTodaySessions();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('专注完成！用时 ${_fmtSec(elapsed.inSeconds)}'),
        backgroundColor: Colors.green.shade600,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: _mgr,
      builder: (ctx, _) {
        final isActive = _mgr.isActive && _mgr.goalId == 0;
        final isOtherGoal = _mgr.isActive && _mgr.goalId != 0;
        final isPaused = isActive && _mgr.isPaused;
        final elapsed = isActive ? _mgr.elapsed : Duration.zero;
        final activeLabel = isActive ? _mgr.goalTitle : _selectedLabel;

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── 其他目标专注中提示 ──
              if (isOtherGoal)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.orange.shade300),
                  ),
                  child: Row(children: [
                    const Icon(Icons.info_outline,
                        color: Colors.orange, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '「${_mgr.goalTitle}」目标专注进行中',
                        style:
                            TextStyle(fontSize: 13, color: Colors.orange.shade800),
                      ),
                    ),
                  ]),
                ),

              // ── 标签区 ──
              Row(
                children: [
                  const Text('专注标签',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  const Spacer(),
                  if (!isActive) ...[
                    TextButton.icon(
                      onPressed: _showAddLabelDialog,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('新建'),
                      style:
                          TextButton.styleFrom(foregroundColor: _kBlue),
                    ),
                    TextButton.icon(
                      onPressed: _showManageLabels,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('管理'),
                      style: TextButton.styleFrom(
                          foregroundColor: Colors.grey.shade600),
                    ),
                  ] else
                    TextButton.icon(
                      onPressed: () => _showRenameLabelDialog(context),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('改名'),
                      style: TextButton.styleFrom(foregroundColor: _kBlue),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _labels.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final lb = _labels[i];
                    final selected = lb == _selectedLabel;
                    return ChoiceChip(
                      label: Text(lb),
                      selected: selected,
                      onSelected:
                          isActive ? null : (_) => setState(() => _selectedLabel = lb),
                      selectedColor: _kBlue,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : null,
                        fontWeight: selected ? FontWeight.bold : null,
                        fontSize: 13,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),

              // ── 大圆形计时器 ──
              Center(
                child: _TimerRing(
                  elapsed: elapsed,
                  isActive: isActive,
                  isPaused: isPaused,
                  label: activeLabel,
                ),
              ),
              const SizedBox(height: 28),

              // ── 控制按钮 ──
              Center(
                child: isOtherGoal
                    ? Text(
                        '请先在目标页结束当前专注',
                        style: TextStyle(color: Colors.grey.shade500),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: _buildControls(isActive, isPaused),
                      ),
              ),
              const SizedBox(height: 36),

              // ── 今日专注 ──
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: isDark
                          ? Colors.grey.shade800
                          : Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.today_outlined,
                            size: 16, color: _kBlue),
                        const SizedBox(width: 6),
                        const Text('今日专注',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14)),
                        const Spacer(),
                        Text(
                          '${_todaySessions.length}次 · ${_fmtSec(_todaySessions.fold(0, (s, e) => s + e.durationSeconds))}',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_todaySessions.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text('今天还没有专注记录，开始你的第一次专注吧！',
                              style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 13)),
                        ),
                      )
                    else
                      ..._todaySessions.take(5).map((s) {
                        final start =
                            DateTime.fromMillisecondsSinceEpoch(s.startTime);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 3,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: _kBlue,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: Text(s.label,
                                      style: const TextStyle(fontSize: 13))),
                              Text(
                                '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade500),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _fmtSec(s.durationSeconds),
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: _kBlue,
                                    fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        );
                      }),
                    if (_todaySessions.length > 5)
                      TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const FocusRecordsPage())),
                        child: Text(
                            '查看全部 ${_todaySessions.length} 条记录'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildControls(bool isActive, bool isPaused) {
    if (!isActive) {
      return [
        _CircleBtn(
          icon: Icons.play_arrow_rounded,
          label: '开始专注',
          color: _kBlue,
          size: 80,
          onTap: _start,
        ),
      ];
    }
    if (isPaused) {
      return [
        _CircleBtn(
            icon: Icons.play_arrow_rounded,
            label: '继续',
            color: _kBlue,
            size: 64,
            onTap: _resume),
        const SizedBox(width: 36),
        _CircleBtn(
            icon: Icons.stop_rounded,
            label: '结束',
            color: Colors.red.shade400,
            size: 64,
            onTap: _stop),
      ];
    }
    return [
      _CircleBtn(
          icon: Icons.pause_rounded,
          label: '暂停',
          color: Colors.orange,
          size: 64,
          onTap: _pause),
      const SizedBox(width: 36),
      _CircleBtn(
          icon: Icons.stop_rounded,
          label: '结束',
          color: Colors.red.shade400,
          size: 64,
          onTap: _stop),
    ];
  }
}

// ── 圆形计时器 Widget ──────────────────────────────────────
class _TimerRing extends StatelessWidget {
  final Duration elapsed;
  final bool isActive;
  final bool isPaused;
  final String label;

  const _TimerRing({
    required this.elapsed,
    required this.isActive,
    required this.isPaused,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final Color ringColor =
        isPaused ? Colors.orange : (isActive ? _kBlue : Colors.grey.shade300);
    final Color textColor =
        isPaused ? Colors.orange : (isActive ? _kBlue : Colors.grey.shade400);

    return Container(
      width: 230,
      height: 230,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.transparent,
        border: Border.all(color: ringColor, width: 6),
        boxShadow: isActive && !isPaused
            ? [
                BoxShadow(
                    color: _kBlue.withOpacity(0.15),
                    blurRadius: 30,
                    spreadRadius: 6)
              ]
            : null,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _fmtTimer(elapsed),
              style: TextStyle(
                fontSize: 46,
                fontWeight: FontWeight.bold,
                color: textColor,
                fontFamily: 'monospace',
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isActive ? label : (label.isEmpty ? '选择标签开始专注' : label),
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ── 圆形按钮 ─────────────────────────────────────────────
class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final double size;
  final VoidCallback onTap;

  const _CircleBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                    color: color.withOpacity(0.35),
                    blurRadius: 14,
                    spreadRadius: 2)
              ],
            ),
            child: Icon(icon, color: Colors.white, size: size * 0.48),
          ),
          const SizedBox(height: 8),
          Text(label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  统计数据 Tab（对标番茄tudo）
// ═══════════════════════════════════════════════════════════
class _StatsTab extends StatefulWidget {
  const _StatsTab();

  @override
  State<_StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<_StatsTab> {
  List<FocusSession> _all = [];
  DateTime _dailyDate = DateTime.now();
  DateTime _distDate = DateTime.now();
  int _distTab = 0; // 0=日, 1=周, 2=月

  static const _kColors = [
    Color(0xFF4E79A7),
    Color(0xFFF28E2B),
    Color(0xFFE15759),
    Color(0xFF76B7B2),
    Color(0xFF59A14F),
    Color(0xFFEDC948),
    Color(0xFFB07AA1),
    Color(0xFFFF9DA7),
    Color(0xFF9C755F),
    Color(0xFFFF6B6B),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FocusSessionDao.getAll();
    if (mounted) setState(() => _all = list);
  }

  // ── 累计统计 ──
  int get _totalCount => _all.length;
  int get _totalSec => _all.fold(0, (s, e) => s + e.durationSeconds);

  String get _dailyAvgStr {
    if (_all.isEmpty) return '0分钟';
    final first = _all.last.startTime;
    final days =
        DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(first)).inDays + 1;
    return _fmtSec(_totalSec ~/ days);
  }

  // ── 当日统计 ──
  List<FocusSession> get _dailySessions {
    final from =
        DateTime(_dailyDate.year, _dailyDate.month, _dailyDate.day).millisecondsSinceEpoch;
    return _all
        .where((s) => s.startTime >= from && s.startTime < from + 86400000)
        .toList();
  }

  // ── 分布数据 ──
  List<FocusSession> get _distSessions {
    int from, to;
    if (_distTab == 0) {
      from = DateTime(_distDate.year, _distDate.month, _distDate.day).millisecondsSinceEpoch;
      to = from + 86400000;
    } else if (_distTab == 1) {
      final wd = _distDate.weekday;
      final ws = _distDate.subtract(Duration(days: wd - 1));
      from = DateTime(ws.year, ws.month, ws.day).millisecondsSinceEpoch;
      to = from + 7 * 86400000;
    } else {
      from = DateTime(_distDate.year, _distDate.month, 1).millisecondsSinceEpoch;
      to = DateTime(_distDate.year, _distDate.month + 1, 1).millisecondsSinceEpoch;
    }
    return _all.where((s) => s.startTime >= from && s.startTime < to).toList();
  }

  Map<String, int> get _distMap {
    final map = <String, int>{};
    for (final s in _distSessions) {
      map[s.label] = (map[s.label] ?? 0) + s.durationSeconds;
    }
    final sorted = map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }

  String _distLabel() {
    final d = _distDate;
    if (_distTab == 0) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    } else if (_distTab == 1) {
      final ws = d.subtract(Duration(days: d.weekday - 1));
      final we = ws.add(const Duration(days: 6));
      return '${ws.month}/${ws.day}~${we.month}/${we.day}';
    } else {
      return '${d.year}年${d.month}月';
    }
  }

  void _prevDist() => setState(() {
        if (_distTab == 0) _distDate = _distDate.subtract(const Duration(days: 1));
        else if (_distTab == 1) _distDate = _distDate.subtract(const Duration(days: 7));
        else _distDate = DateTime(_distDate.year, _distDate.month - 1);
      });

  void _nextDist() => setState(() {
        if (_distTab == 0) _distDate = _distDate.add(const Duration(days: 1));
        else if (_distTab == 1) _distDate = _distDate.add(const Duration(days: 7));
        else _distDate = DateTime(_distDate.year, _distDate.month + 1);
      });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dailySessions = _dailySessions;
    final dailySec = dailySessions.fold(0, (s, e) => s + e.durationSeconds);
    final dist = _distMap;
    final distTotalSec = dist.values.fold(0, (a, b) => a + b);
    final dailyLabel =
        '${_dailyDate.year}-${_dailyDate.month.toString().padLeft(2, '0')}-${_dailyDate.day.toString().padLeft(2, '0')}';

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            // ── Card 1: 累计专注 ──
            _card(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.assessment_outlined,
                        size: 18, color: _kBlue),
                    const SizedBox(width: 6),
                    const Text('累计专注',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statColNum('$_totalCount', '次数'),
                      _vDivider(),
                      _statColTime(_totalSec, '时长'),
                      _vDivider(),
                      _statColStr(_dailyAvgStr, '日均时长'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── Card 2: 当日专注 ──
            _card(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.today_outlined, size: 18, color: _kBlue),
                    const SizedBox(width: 6),
                    Text('当日专注  $dailyLabel',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    _navArrow(Icons.chevron_left,
                        () => setState(() => _dailyDate = _dailyDate.subtract(const Duration(days: 1)))),
                    _navArrow(Icons.chevron_right,
                        () => setState(() => _dailyDate = _dailyDate.add(const Duration(days: 1)))),
                  ]),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statColNum('${dailySessions.length}', '次数'),
                      _vDivider(),
                      _statColTime(dailySec, '时长'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── Card 3: 专注时长分布 ──
            _card(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.pie_chart_outline,
                        size: 18, color: _kBlue),
                    const SizedBox(width: 6),
                    const Text('专注时长分布',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    _navArrow(Icons.chevron_left, _prevDist),
                    Flexible(
                      child: Text(_distLabel(),
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis),
                    ),
                    _navArrow(Icons.chevron_right, _nextDist),
                  ]),
                  const SizedBox(height: 12),

                  // 日/周/月 tabs
                  Row(
                    children: ['日', '周', '月'].asMap().entries.map((e) {
                      final sel = e.key == _distTab;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _distTab = e.key),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 6),
                            decoration: BoxDecoration(
                              color: sel
                                  ? _kBlue
                                  : (isDark
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade100),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              e.value,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: sel ? Colors.white : Colors.grey.shade600,
                                  fontWeight: sel ? FontWeight.bold : FontWeight.normal),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  if (dist.isEmpty)
                    Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: const Text('暂无专注记录',
                          style: TextStyle(color: Colors.grey)),
                    )
                  else ...[
                    Center(
                      child: DonutChart(
                        data: dist.map((k, v) => MapEntry(k, v.toDouble())),
                        size: 210,
                        colors: _kColors,
                        centerValue: _fmtSec(distTotalSec),
                        centerLabel: '总计',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(
                        '总计 ${_fmtSec(distTotalSec)}',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // "查看专注记录" button
                    Center(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const FocusRecordsPage())),
                        icon: const Icon(Icons.list_alt_outlined, size: 16),
                        label: const Text('查看专注记录'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _kBlue,
                          side: const BorderSide(color: _kBlue),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 图例 2列
                    ...() {
                      final entries = dist.entries.toList();
                      final rows = <Widget>[];
                      for (int i = 0; i < entries.length; i += 2) {
                        rows.add(Row(
                          children: [
                            Expanded(
                                child: _legendItem(
                                    entries[i], i, distTotalSec)),
                            if (i + 1 < entries.length)
                              Expanded(
                                  child: _legendItem(
                                      entries[i + 1], i + 1, distTotalSec))
                            else
                              const Expanded(child: SizedBox()),
                          ],
                        ));
                        rows.add(const SizedBox(height: 4));
                      }
                      return rows;
                    }(),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _legendItem(MapEntry<String, int> e, int idx, int total) {
    final pct = total > 0 ? (e.value / total * 100).toStringAsFixed(1) : '0.0';
    final h = e.value ~/ 3600;
    final m = (e.value % 3600) ~/ 60;
    final timeStr = h > 0 ? '$h小时$m分钟' : '$m分钟';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: _kColors[idx % _kColors.length],
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.key,
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(timeStr,
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ],
            ),
          ),
          Text('$pct%',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ],
      ),
    );
  }

  Widget _card({required bool isDark, required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 2),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2E2E2E) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ],
        ),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );

  Widget _navArrow(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Icon(icon, size: 24, color: Colors.grey.shade500),
        ),
      );

  Widget _vDivider() =>
      Container(width: 1, height: 42, color: Colors.grey.shade200);

  Widget _statColNum(String value, String label) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: _kBlue)),
          const SizedBox(height: 3),
          Text(label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ],
      );

  Widget _statColTime(int seconds, String label) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (h > 0) ...[
              Text('$h',
                  style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: _kBlue)),
              const Padding(
                padding: EdgeInsets.only(bottom: 3),
                child: Text('小时',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
              ),
            ],
            Text('$m',
                style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: _kBlue)),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('分钟',
                  style:
                      TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(label,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _statColStr(String value, String label) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _kBlue)),
          const SizedBox(height: 3),
          Text(label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ],
      );
}
