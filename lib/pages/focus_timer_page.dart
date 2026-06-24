import 'package:flutter/material.dart';
import 'package:life_companion_app/models/goal.dart';
import 'package:life_companion_app/models/focus_session.dart';
import 'package:life_companion_app/data/focus_session_dao.dart';
import 'package:life_companion_app/services/session_manager.dart';

const _kBlue = Color(0xFF2B6BE8);

class FocusTimerPage extends StatefulWidget {
  final Goal goal;
  const FocusTimerPage({super.key, required this.goal});

  @override
  State<FocusTimerPage> createState() => _FocusTimerPageState();
}

class _FocusTimerPageState extends State<FocusTimerPage> {
  final _mgr = FocusSessionManager.instance;
  List<FocusSession> _goalSessions = [];
  String? _customLabel; // 用户自定义的 session 标签，覆盖 goal.title

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  /// 弹出对话框让用户编辑本次专注的保存标签
  Future<void> _renameLabel() async {
    final current = _customLabel ?? _mgr.goalTitle;
    final ctrl = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('编辑专注标签'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(
            hintText: '输入本次专注的标签',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      setState(() => _customLabel = result);
      _mgr.renameSession(result); // 同步更新通知栏
    }
  }

  Future<void> _loadSessions() async {
    if (widget.goal.id == null) return;
    final list = await FocusSessionDao.getByGoalId(widget.goal.id!);
    if (mounted) setState(() => _goalSessions = list);
  }

  String _fmtTimer(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _fmtSec(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    if (h > 0 && m > 0) return '$h小时$m分钟';
    if (h > 0) return '$h小时';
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

  void _start() {
    if (widget.goal.id == null) return;
    _mgr.startSession(gId: widget.goal.id!, title: widget.goal.title);
  }

  void _pause() => _mgr.pauseSession();
  void _resume() => _mgr.resumeSession();

  Future<void> _stop() async {
    final elapsed = _mgr.elapsed;
    final startTime = _mgr.startTime;
    final goalId = _mgr.goalId;
    final goalTitle = _mgr.goalTitle;

    if (elapsed.inSeconds < 10) {
      _mgr.stopSession();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('专注时间太短，未保存')));
      }
      return;
    }

    final session = FocusSession(
      goalId: goalId!,
      label: _customLabel ?? goalTitle, // 优先使用用户自定义标签
      startTime: startTime!.millisecondsSinceEpoch,
      endTime: DateTime.now().millisecondsSinceEpoch,
      durationSeconds: elapsed.inSeconds,
    );
    await FocusSessionDao.insert(session);
    _mgr.stopSession();
    await _loadSessions();

    if (mounted) {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (c) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                      color: Colors.green.shade50, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded,
                      color: Colors.green, size: 40),
                ),
                const SizedBox(height: 16),
                const Text('专注完成！',
                    style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(goalTitle,
                    style: TextStyle(
                        fontSize: 14, color: Colors.grey.shade600)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: _kBlue.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined,
                          color: _kBlue, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        _fmtSec(elapsed.inSeconds),
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: _kBlue),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(c);
                      Navigator.pop(context, true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('完成',
                        style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  Future<void> _stopOtherAndSwitch() async {
    final elapsed = _mgr.elapsed;
    final startTime = _mgr.startTime;
    final goalId = _mgr.goalId;
    final goalTitle = _mgr.goalTitle;

    if (elapsed.inSeconds >= 10 && goalId != null && startTime != null) {
      await FocusSessionDao.insert(FocusSession(
        goalId: goalId,
        label: goalTitle,
        startTime: startTime.millisecondsSinceEpoch,
        endTime: DateTime.now().millisecondsSinceEpoch,
        durationSeconds: elapsed.inSeconds,
      ));
    }
    _mgr.stopSession();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _mgr,
      builder: (ctx, _) {
        final isMySession =
            _mgr.isActive && _mgr.goalId == widget.goal.id;
        final isOtherSession =
            _mgr.isActive && _mgr.goalId != widget.goal.id;
        final isPaused = isMySession && _mgr.isPaused;
        final elapsed = isMySession ? _mgr.elapsed : Duration.zero;

        final Color ringColor = isPaused
            ? Colors.orange
            : (isMySession ? _kBlue : Colors.grey.shade300);
        final Color timerTextColor = isPaused
            ? Colors.orange
            : (isMySession ? _kBlue : Colors.grey.shade400);

        final totalGoalSec =
            _goalSessions.fold(0, (s, e) => s + e.durationSeconds);

        return Scaffold(
          backgroundColor: isDark
              ? const Color(0xFF1A1A1A)
              : const Color(0xFFF5F7FA),
          appBar: AppBar(
            title: const Text('专注计时'),
            centerTitle: true,
            backgroundColor: isDark
                ? const Color(0xFF1A1A1A)
                : const Color(0xFFF5F7FA),
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: isMySession ? '返回（专注后台继续）' : '返回',
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              if (isMySession)
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: '编辑标签',
                  onPressed: _renameLabel,
                ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (isOtherSession)
                    _OtherBanner(
                      title: _mgr.goalTitle,
                      elapsed: _fmtTimer(_mgr.elapsed),
                      onSwitch: _stopOtherAndSwitch,
                    ),

                  const SizedBox(height: 16),

                  // ── 目标信息卡 ──
                  _GoalCard(
                    title: _customLabel ?? widget.goal.title,
                    description: widget.goal.description,
                    totalSec: totalGoalSec,
                    count: _goalSessions.length,
                    isDark: isDark,
                  ),

                  const SizedBox(height: 40),

                  // ── 大圆形计时器 ──
                  Center(
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: ringColor, width: 6),
                        boxShadow: isMySession && !isPaused
                            ? [
                                BoxShadow(
                                    color: _kBlue.withOpacity(0.18),
                                    blurRadius: 40,
                                    spreadRadius: 8)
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
                                color: timerTextColor,
                                fontFamily: 'monospace',
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isPaused
                                  ? '已暂停'
                                  : (isMySession ? '专注中...' : '点击开始'),
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 36),

                  // ── 按钮 ──
                  if (!isOtherSession)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: _buildBtns(isMySession, isPaused),
                    ),

                  const SizedBox(height: 40),

                  // ── 此目标历史 ──
                  if (_goalSessions.isNotEmpty)
                    _HistoryCard(
                        sessions: _goalSessions,
                        isDark: isDark,
                        fmtSec: _fmtSecShort),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildBtns(bool isMySession, bool isPaused) {
    if (!isMySession) {
      return [
        _CBtn(icon: Icons.play_arrow_rounded, label: '开始专注',
            color: _kBlue, size: 80, onTap: _start)
      ];
    }
    if (isPaused) {
      return [
        _CBtn(icon: Icons.play_arrow_rounded, label: '继续',
            color: _kBlue, size: 64, onTap: _resume),
        const SizedBox(width: 40),
        _CBtn(icon: Icons.stop_rounded, label: '结束',
            color: Colors.red.shade400, size: 64, onTap: _stop),
      ];
    }
    return [
      _CBtn(icon: Icons.pause_rounded, label: '暂停',
          color: Colors.orange, size: 64, onTap: _pause),
      const SizedBox(width: 40),
      _CBtn(icon: Icons.stop_rounded, label: '结束',
          color: Colors.red.shade400, size: 64, onTap: _stop),
    ];
  }
}

// ─────────────────────────────────────────────────────────
class _OtherBanner extends StatelessWidget {
  final String title, elapsed;
  final VoidCallback onSwitch;
  const _OtherBanner(
      {required this.title,
      required this.elapsed,
      required this.onSwitch});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.timer_outlined,
              color: Colors.orange, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '「$title」专注中 · $elapsed',
              style: TextStyle(
                  fontSize: 13, color: Colors.orange.shade800),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onSwitch,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            child: const Text('保存并切换到此目标',
                style: TextStyle(fontSize: 13)),
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────
class _GoalCard extends StatelessWidget {
  final String title;
  final String? description;
  final int totalSec, count;
  final bool isDark;
  const _GoalCard(
      {required this.title,
      required this.description,
      required this.totalSec,
      required this.count,
      required this.isDark});

  String _fmt(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    if (h > 0 && m > 0) return '$h小时$m分钟';
    if (h > 0) return '$h小时';
    return '$m分钟';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10)
              ],
      ),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: _kBlue.withOpacity(0.12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(Icons.flag_rounded, color: _kBlue, size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              if (description != null && description!.isNotEmpty)
                Text(description!,
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(
            count > 0 ? _fmt(totalSec) : '--',
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: _kBlue),
          ),
          Text('共${count}次',
              style:
                  TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        ]),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────
class _CBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final double size;
  final VoidCallback onTap;
  const _CBtn(
      {required this.icon,
      required this.label,
      required this.color,
      required this.size,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [
              BoxShadow(
                  color: color.withOpacity(0.38),
                  blurRadius: 16,
                  spreadRadius: 2)
            ],
          ),
          child: Icon(icon, color: Colors.white, size: size * 0.48),
        ),
        const SizedBox(height: 8),
        Text(label,
            style:
                TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────
class _HistoryCard extends StatelessWidget {
  final List<FocusSession> sessions;
  final bool isDark;
  final String Function(int) fmtSec;
  const _HistoryCard(
      {required this.sessions,
      required this.isDark,
      required this.fmtSec});

  static const _colors = [
    Color(0xFF4E79A7), Color(0xFFF28E2B), Color(0xFFE15759),
    Color(0xFF76B7B2), Color(0xFF59A14F), Color(0xFFEDC948),
    Color(0xFFB07AA1), Color(0xFFFF9DA7),
  ];

  @override
  Widget build(BuildContext context) {
    final totalSec = sessions.fold(0, (s, e) => s + e.durationSeconds);
    final show = sessions.take(5).toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8)
              ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.history_rounded, size: 18, color: _kBlue),
          const SizedBox(width: 6),
          const Text('专注历史',
              style:
                  TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          const Spacer(),
          Text(
            '${sessions.length}次 · ${fmtSec(totalSec)}',
            style:
                TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ]),
        const SizedBox(height: 12),
        ...show.asMap().entries.map((e) {
          final s = e.value;
          final dt = DateTime.fromMillisecondsSinceEpoch(s.startTime);
          final dateStr =
              '${dt.month}/${dt.day}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Container(
                width: 3,
                height: 28,
                decoration: BoxDecoration(
                  color: _colors[e.key % _colors.length],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(dateStr,
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade600)),
              ),
              Text(fmtSec(s.durationSeconds),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: _colors[e.key % _colors.length])),
            ]),
          );
        }),
        if (sessions.length > 5)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('还有 ${sessions.length - 5} 条...',
                style: TextStyle(
                    fontSize: 11, color: Colors.grey.shade500)),
          ),
      ]),
    );
  }
}
