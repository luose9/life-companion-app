import 'package:flutter/material.dart';
import '../data/focus_session_dao.dart';
import '../models/focus_session.dart';

const _kBlue = Color(0xFF2B6BE8);

class FocusRecordsPage extends StatefulWidget {
  const FocusRecordsPage({super.key});

  @override
  State<FocusRecordsPage> createState() => _FocusRecordsPageState();
}

class _FocusRecordsPageState extends State<FocusRecordsPage> {
  List<FocusSession> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FocusSessionDao.getAll();
    if (mounted) setState(() { _sessions = list; _loading = false; });
  }

  String _fmtSec(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    if (h > 0) return '$h时$m分$s秒';
    if (m > 0) return '$m分$s秒';
    return '$s秒';
  }

  String _fmtSecShort(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    if (h > 0 && m > 0) return '$h小时$m分钟';
    if (h > 0) return '$h小时';
    return '$m分钟';
  }

  // 按日期分组
  Map<String, List<FocusSession>> _grouped() {
    final map = <String, List<FocusSession>>{};
    for (final s in _sessions) {
      final d = DateTime.fromMillisecondsSinceEpoch(s.startTime);
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      (map[key] ??= []).add(s);
    }
    return map;
  }

  Future<void> _deleteSession(FocusSession s) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('删除记录'),
        content: Text('确定删除「${s.label}」的专注记录吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(c, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirm == true && s.id != null) {
      await FocusSessionDao.delete(s.id!);
      await _load();
    }
  }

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
  ];

  Color _colorForLabel(String label) {
    final h = label.hashCode.abs() % _kColors.length;
    return _kColors[h];
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _grouped();
    final dates = grouped.keys.toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('专注记录'),
        centerTitle: true,
        actions: [
          if (_sessions.isNotEmpty)
            TextButton(
              onPressed: () {},
              child: Text(
                '共 ${_sessions.length} 次',
                style: const TextStyle(color: _kBlue),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _sessions.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.timer_outlined,
                          size: 60, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text('暂无专注记录',
                          style: TextStyle(color: Colors.grey.shade500)),
                      const SizedBox(height: 6),
                      Text('在计时器页面开始你的第一次专注',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade400)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    itemCount: dates.length,
                    itemBuilder: (_, i) {
                      final date = dates[i];
                      final items = grouped[date]!;
                      final totalSec =
                          items.fold(0, (s, e) => s + e.durationSeconds);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 日期头
                          Container(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _kBlue.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(date,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: _kBlue)),
                                ),
                                const Spacer(),
                                Text(
                                  '${items.length}次  ${_fmtSecShort(totalSec)}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),

                          // 当日记录列表
                          ...items.map((s) {
                            final start =
                                DateTime.fromMillisecondsSinceEpoch(s.startTime);
                            final end = s.endTime != null
                                ? DateTime.fromMillisecondsSinceEpoch(s.endTime!)
                                : null;
                            final timeRange = end != null
                                ? '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')} - ${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}'
                                : '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';

                            return Dismissible(
                              key: ValueKey(s.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                color: Colors.red.shade400,
                                child: const Icon(Icons.delete_outline,
                                    color: Colors.white),
                              ),
                              confirmDismiss: (_) async {
                                await _deleteSession(s);
                                return false; // 由 _deleteSession 控制刷新
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: Colors.grey.shade200, width: 0.8),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: _colorForLabel(s.label),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(s.label,
                                              style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600)),
                                          const SizedBox(height: 2),
                                          Text(timeRange,
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey.shade500)),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          _fmtSec(s.durationSeconds),
                                          style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: _kBlue),
                                        ),
                                        const SizedBox(height: 2),
                                        Text('向左滑动删除',
                                            style: TextStyle(
                                                fontSize: 10,
                                                color:
                                                    Colors.grey.shade400)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Divider(color: Colors.grey.shade200),
                          ),
                        ],
                      );
                    },
                  ),
                ),
    );
  }
}
