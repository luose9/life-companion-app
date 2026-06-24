import 'package:flutter/material.dart';
import 'package:life_companion_app/models/focus_session.dart';
import 'package:life_companion_app/data/focus_session_dao.dart';
import 'package:life_companion_app/widgets/charts.dart';
import 'package:life_companion_app/pages/focus_records_page.dart';

const _kBlue = Color(0xFF2B6BE8);

class FocusStatsPage extends StatefulWidget {
  const FocusStatsPage({super.key});

  @override
  State<FocusStatsPage> createState() => _FocusStatsPageState();
}

class _FocusStatsPageState extends State<FocusStatsPage> {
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
    final days = DateTime.now()
            .difference(
                DateTime.fromMillisecondsSinceEpoch(first))
            .inDays +
        1;
    return _fmtSec(_totalSec ~/ days);
  }

  // ── 当日统计 ──
  List<FocusSession> get _dailySessions {
    final from = DateTime(_dailyDate.year, _dailyDate.month, _dailyDate.day)
        .millisecondsSinceEpoch;
    return _all
        .where((s) => s.startTime >= from && s.startTime < from + 86400000)
        .toList();
  }

  // ── 分布数据 ──
  List<FocusSession> get _distSessions {
    int from, to;
    if (_distTab == 0) {
      from = DateTime(_distDate.year, _distDate.month, _distDate.day)
          .millisecondsSinceEpoch;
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
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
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
        if (_distTab == 0) {
          _distDate = _distDate.subtract(const Duration(days: 1));
        } else if (_distTab == 1) {
          _distDate = _distDate.subtract(const Duration(days: 7));
        } else {
          _distDate = DateTime(_distDate.year, _distDate.month - 1);
        }
      });

  void _nextDist() => setState(() {
        if (_distTab == 0) {
          _distDate = _distDate.add(const Duration(days: 1));
        } else if (_distTab == 1) {
          _distDate = _distDate.add(const Duration(days: 7));
        } else {
          _distDate = DateTime(_distDate.year, _distDate.month + 1);
        }
      });

  String _fmtSec(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    if (h > 0 && m > 0) return '$h小时$m分钟';
    if (h > 0) return '$h小时';
    return '$m分钟';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dailySessions = _dailySessions;
    final dailySec = dailySessions.fold(0, (s, e) => s + e.durationSeconds);
    final dist = _distMap;
    final distTotalSec = dist.values.fold(0, (a, b) => a + b);
    final dailyLabel =
        '${_dailyDate.year}-${_dailyDate.month.toString().padLeft(2, '0')}-${_dailyDate.day.toString().padLeft(2, '0')}';

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('专注统计'),
        centerTitle: true,
        backgroundColor:
            isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F7FA),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.list_alt_outlined),
            tooltip: '专注记录',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const FocusRecordsPage())),
          ),
        ],
      ),
      body: RefreshIndicator(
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
                      const Icon(Icons.today_outlined,
                          size: 18, color: _kBlue),
                      const SizedBox(width: 6),
                      Text(
                        '当日专注  $dailyLabel',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      _navArrow(
                          Icons.chevron_left,
                          () => setState(() => _dailyDate =
                              _dailyDate.subtract(const Duration(days: 1)))),
                      _navArrow(
                          Icons.chevron_right,
                          () => setState(() => _dailyDate =
                              _dailyDate.add(const Duration(days: 1)))),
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
                    // 标题行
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
                        child: Text(
                          _distLabel(),
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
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
                                    color: sel
                                        ? Colors.white
                                        : Colors.grey.shade600,
                                    fontWeight: sel
                                        ? FontWeight.bold
                                        : FontWeight.normal),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    // 无数据
                    if (dist.isEmpty)
                      Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: const Text('暂无专注记录',
                            style: TextStyle(color: Colors.grey)),
                      )
                    else ...[
                      // 扇形图
                      Center(
                        child: DonutChart(
                          data: dist
                              .map((k, v) => MapEntry(k, v.toDouble())),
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
                          style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 查看记录按钮
                      Center(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const FocusRecordsPage())),
                          icon: const Icon(Icons.list_alt_outlined,
                              size: 16),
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
                          rows.add(Row(children: [
                            Expanded(
                                child: _legendItem(
                                    entries[i], i, distTotalSec)),
                            if (i + 1 < entries.length)
                              Expanded(
                                  child: _legendItem(entries[i + 1],
                                      i + 1, distTotalSec))
                            else
                              const Expanded(child: SizedBox()),
                          ]));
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
      ),
    );
  }

  // ─── 图例项 ───
  Widget _legendItem(MapEntry<String, int> e, int idx, int total) {
    final pct =
        total > 0 ? (e.value / total * 100).toStringAsFixed(1) : '0.0';
    final h = e.value ~/ 3600;
    final m = (e.value % 3600) ~/ 60;
    final timeStr = h > 0 ? '$h小时$m分钟' : '$m分钟';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Row(children: [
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
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey.shade600)),
            ],
          ),
        ),
        Text('$pct%',
            style:
                TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ]),
    );
  }

  // ─── 辅助组件 ───
  Widget _card({required bool isDark, required Widget child}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 2),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2E2E2E) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isDark
                  ? Colors.grey.shade800
                  : Colors.grey.shade200),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ],
        ),
        child: Padding(
            padding: const EdgeInsets.all(16), child: child),
      );

  Widget _navArrow(IconData icon, VoidCallback onTap) =>
      GestureDetector(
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
              style:
                  TextStyle(fontSize: 12, color: Colors.grey.shade600)),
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
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey)),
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
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade600)),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(label,
            style:
                TextStyle(fontSize: 12, color: Colors.grey.shade600)),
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
              style:
                  TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ],
      );
}
