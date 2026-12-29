import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:life_companion_app/services/activity_sessions.dart';
import 'package:life_companion_app/data/workout_dao.dart';
import 'package:life_companion_app/models/workout.dart';
import 'package:life_companion_app/pages/workout_result_page.dart';

class LiveTrackingPage extends StatefulWidget {
  final String workoutType;
  const LiveTrackingPage({super.key, required this.workoutType});

  @override
  State<LiveTrackingPage> createState() => _LiveTrackingPageState();
}

// 会话状态由 WorkoutSessionManager 单例管理，返回上级页面后会话继续运行
class _LiveTrackingPageState extends State<LiveTrackingPage> {
  final _mgr = WorkoutSessionManager.instance;

  // 所有状态均由 WorkoutSessionManager 单例管理

  String _fmtDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    if (h > 0) return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  // ── 权限检查 ──
  Future<bool> _checkPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('请开启位置服务')));
      }
      return false;
    }
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('需要位置权限以记录运动')));
        }
        return false;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('位置权限被永久拒绝，请在设置中开启')));
      }
      return false;
    }
    return true;
  }

  // ── 开始：委托给单例管理器 ──
  Future<void> _start() async {
    final ok = await _checkPermission();
    if (!ok || !mounted) return;
    await _mgr.startSession(widget.workoutType);
  }

  void _pause() => _mgr.pauseSession();
  void _resume() {
    if (!_saving) _mgr.resumeSession();
  }

  bool _saving = false;

  // ── 结束并保存 ──
  Future<void> _finish() async {
    if (_saving || !_mgr.isActive) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('结束并保存这次运动？'),
        content: Text('${_mgr.distanceKm.toStringAsFixed(2)} 公里 · ${_fmtDuration(_mgr.elapsed)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('返回')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('结束并保存')),
        ],
      ),
    );
    if (!mounted || confirmed != true || _saving || !_mgr.isActive) return;
    _saving = true;
    if (!_mgr.isPaused) _mgr.pauseSession();
    final startTime = _mgr.startTime;
    final distanceKm = _mgr.distanceKm;
    final calories = _mgr.caloriesBurned;
    final routePoints = List<Map<String, dynamic>>.from(_mgr.routePoints);
    final type = _mgr.workoutType;

    final w = Workout(
      type: type,
      activeMs: _mgr.elapsed.inMilliseconds,
      startTime: startTime?.millisecondsSinceEpoch,
      endTime: DateTime.now().millisecondsSinceEpoch,
      distanceKm: distanceKm > 0 ? distanceKm : null,
      calories: calories > 0 ? calories : null,
      routeJson: routePoints.isNotEmpty ? jsonEncode(routePoints) : null,
    );
    try {
      w.id = await WorkoutDao.insert(w);
      _mgr.stopSession();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('运动记录未保存，已暂停。请再次点击结束重试。')),
        );
      }
      return;
    } finally {
      _saving = false;
    }

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => WorkoutResultPage(workout: w)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _mgr,
      builder: (context, _) {
        final isMySession =
            _mgr.isActive && _mgr.workoutType == widget.workoutType;
        final isOtherSession =
            _mgr.isActive && _mgr.workoutType != widget.workoutType;
        final elapsed = isMySession ? _mgr.elapsed : Duration.zero;

        return Scaffold(
          appBar: AppBar(
            title: Text('${widget.workoutType} 实时追踪'),
            backgroundColor: const Color(0xff102523),
            foregroundColor: Colors.white,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: isMySession ? '返回（保留本次运动）' : '返回',
              onPressed: () => Navigator.pop(context),
            ),
          ),
          backgroundColor: const Color(0xff102523),
          body: SafeArea(
            child: Column(
              children: [
                // ── 暂停提示条 ──
                if (isMySession && _mgr.isPaused)
                  Container(
                    color: Colors.orange.shade700,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.pause, color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Text('已暂停',
                            style: TextStyle(color: Colors.white, fontSize: 13)),
                      ],
                    ),
                  ),

                // ── 其他运动进行中 ──
                if (isOtherSession)
                  Container(
                    color: Colors.amber.shade800,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    child: Text(
                      '当前有「${_mgr.workoutType}」正在进行，请先结束',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ),

                const SizedBox(height: 20),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                    child: Column(children: [
                      const Text('运动时间', style: TextStyle(color: Colors.white70)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_fmtDuration(elapsed), style: const TextStyle(
                          fontSize: 64, fontWeight: FontWeight.bold,
                          color: Colors.white, fontFamily: 'monospace',
                        )),
                      ),
                      const SizedBox(height: 20),
                      LayoutBuilder(builder: (context, box) {
                        final narrow = box.maxWidth < 280 ||
                            MediaQuery.textScalerOf(context).scale(14) > 20;
                        final columns = narrow ? 1 : box.maxWidth >= 650 ? 4 : 2;
                        final width = (box.maxWidth - 12 * (columns - 1)) / columns;
                        final cards = [
                          _DataCard(label: '距离', unit: '公里', icon: Icons.route_outlined,
                              color: const Color(0xff96e6c1),
                              value: (isMySession ? _mgr.distanceKm : 0.0).toStringAsFixed(2)),
                          _DataCard(label: '平均配速', unit: '分钟 / 公里', icon: Icons.timer_outlined,
                              color: const Color(0xffffd794),
                              value: isMySession ? _mgr.pace : '--:--'),
                          _DataCard(label: '当前速度', unit: 'km/h', icon: Icons.speed,
                              color: const Color(0xffb1d8ff),
                              value: (isMySession ? _mgr.currentSpeedKmh : 0.0).toStringAsFixed(1)),
                          _DataCard(label: '估算热量', unit: '千卡', icon: Icons.local_fire_department,
                              color: const Color(0xffffbeaa),
                              value: isMySession ? '${_mgr.caloriesBurned}' : '0'),
                        ];
                        return Wrap(spacing: 12, runSpacing: 12, children: [
                          for (final card in cards) SizedBox(width: width, child: card),
                        ]);
                      }),
                      const SizedBox(height: 16),
                      Text(isMySession && _mgr.routePoints.isEmpty
                          ? '等待 GPS 定位'
                          : '最高速度  ${isMySession ? _mgr.maxSpeedKmh.toStringAsFixed(1) : '0.0'} km/h',
                          style: const TextStyle(color: Colors.white70)),
                    ]),
                  ),
                ),
                // ── 控制按钮 ──
                Padding(
                  padding: const EdgeInsets.only(bottom: 30),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: _buildControls(isMySession, isOtherSession),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildControls(bool isMySession, bool isOtherSession) {
    if (isOtherSession) {
      return [
        _ControlBtn(
          icon: Icons.arrow_back,
          label: '返回结束',
          color: Colors.amber,
          onTap: () => Navigator.pop(context),
          size: 70,
        ),
      ];
    }
    if (!isMySession) {
      return [
        _ControlBtn(
          icon: Icons.play_arrow,
          label: '开始',
          color: Colors.green,
          onTap: _start,
          size: 80,
        ),
      ];
    }
    if (_mgr.isPaused) {
      return [
        _ControlBtn(
            icon: Icons.play_arrow,
            label: '继续',
            color: Colors.green,
            onTap: _resume,
            size: 60),
        const SizedBox(width: 30),
        _ControlBtn(
            icon: Icons.stop,
            label: '结束',
            color: Colors.red,
            onTap: _finish,
            size: 60),
      ];
    }
    return [
      _ControlBtn(
          icon: Icons.pause,
          label: '暂停',
          color: Colors.orange,
          onTap: _pause,
          size: 60),
      const SizedBox(width: 30),
      _ControlBtn(
          icon: Icons.stop,
          label: '结束',
          color: Colors.red,
          onTap: _finish,
          size: 60),
    ];
  }
}

class _DataCard extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;
  final IconData icon;
  const _DataCard({required this.label, required this.value, required this.unit, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(color: color.withOpacity(0.8), fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold))),
          Text(unit, style: TextStyle(color: Colors.white60, fontSize: 12)),
        ],
      ),
    );
  }
}

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final double size;
  const _ControlBtn({required this.icon, required this.label, required this.color, required this.onTap, required this.size});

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
              boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 12, spreadRadius: 2)],
            ),
            child: Icon(icon, color: Colors.white, size: size * 0.45),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }
}
