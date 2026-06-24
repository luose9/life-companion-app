import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:life_companion_app/services/session_manager.dart';
import 'package:life_companion_app/data/workout_dao.dart';
import 'package:life_companion_app/models/workout.dart';
import 'package:life_companion_app/pages/workout_result_page.dart';

class LiveTrackingPage extends StatefulWidget {
  final String workoutType;
  const LiveTrackingPage({super.key, required this.workoutType});

  @override
  State<LiveTrackingPage> createState() => _LiveTrackingPageState();
}

class _LiveTrackingPageState extends State<LiveTrackingPage> {
  final _mgr = WorkoutSessionManager.instance;
  final _mapCtrl = MapController();

  @override
  void initState() {
    super.initState();
    _mgr.addListener(_onMgrUpdate);
  }

  @override
  void dispose() {
    _mgr.removeListener(_onMgrUpdate);
    _mapCtrl.dispose();
    super.dispose();
  }

  void _onMgrUpdate() {
    final pts = _mgr.routePoints;
    if (pts.isNotEmpty && mounted) {
      final last = pts.last;
      final lat = (last['lat'] as num).toDouble();
      final lng = (last['lng'] as num).toDouble();
      try { _mapCtrl.move(LatLng(lat, lng), _mapCtrl.camera.zoom); } catch (_) {}
    }
  }

  String _fmtDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    if (h > 0) return '${h.toString().padLeft(2,'0')}:${m.toString().padLeft(2,'0')}:${s.toString().padLeft(2,'0')}';
    return '${m.toString().padLeft(2,'0')}:${s.toString().padLeft(2,'0')}';
  }

  String _fmtPace(double distKm, Duration elapsed) {
    if (distKm <= 0 || elapsed.inSeconds <= 0) return "--'--\"";
    final paceMin = elapsed.inSeconds / 60.0 / distKm;
    final min = paceMin.floor();
    final sec = ((paceMin - min) * 60).round();
    return "${min.toString().padLeft(2,'0')}'${sec.toString().padLeft(2,'0')}\"";
  }

  Future<bool> _checkPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请开启位置服务')));
      return false;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('需要位置权限')));
        return false;
      }
    }
    if (perm == LocationPermission.deniedForever) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('位置权限被永久拒绝，请在设置中开启')));
      return false;
    }
    return true;
  }

  Future<void> _start() async {
    if (!await _checkPermission()) return;
    await _mgr.startSession(widget.workoutType);
  }

  void _pause() => _mgr.pauseSession();
  void _resume() => _mgr.resumeSession();

  Future<void> _finish() async {
    final startTime   = _mgr.startTime;
    final distanceKm  = _mgr.distanceKm;
    final calories    = _mgr.caloriesBurned;
    final routePoints = List<Map<String, dynamic>>.from(_mgr.routePoints);
    final type        = _mgr.workoutType;
    _mgr.stopSession();
    final w = Workout(
      type: type,
      startTime: startTime?.millisecondsSinceEpoch,
      endTime: DateTime.now().millisecondsSinceEpoch,
      distanceKm: distanceKm > 0 ? distanceKm : null,
      calories: calories > 0 ? calories : null,
      routeJson: routePoints.isNotEmpty ? jsonEncode(routePoints) : null,
    );
    w.id = await WorkoutDao.insert(w);
    if (mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => WorkoutResultPage(workout: w)));
    }
  }

  List<LatLng> _routeLatLng() => _mgr.routePoints.map((p) =>
      LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble())).toList();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _mgr,
      builder: (context, _) {
        final isMySession    = _mgr.isActive && _mgr.workoutType == widget.workoutType;
        final isOtherSession = _mgr.isActive && _mgr.workoutType != widget.workoutType;
        final elapsed        = isMySession ? _mgr.elapsed : Duration.zero;
        final distKm         = isMySession ? _mgr.distanceKm : 0.0;
        final calories       = isMySession ? _mgr.caloriesBurned : 0;
        final route          = isMySession ? _routeLatLng() : <LatLng>[];
        final hasRoute       = route.length >= 2;
        final currentPos     = route.isNotEmpty ? route.last : null;

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(
                child: FlutterMap(
                  mapController: _mapCtrl,
                  options: MapOptions(
                    initialCenter: currentPos ?? const LatLng(39.9, 116.4),
                    initialZoom: 17,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.life_companion_app',
                    ),
                    if (hasRoute)
                      PolylineLayer(polylines: [
                        Polyline(points: route, strokeWidth: 5, color: Colors.blue.shade600),
                      ]),
                    MarkerLayer(markers: [
                      if (route.isNotEmpty)
                        Marker(
                          point: route.first,
                          width: 16, height: 16,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle, color: Colors.green,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      if (currentPos != null)
                        Marker(
                          point: currentPos,
                          width: 22, height: 22,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.blue.shade600,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [BoxShadow(color: Colors.blue.withOpacity(0.5), blurRadius: 8, spreadRadius: 2)],
                            ),
                          ),
                        ),
                    ]),
                  ],
                ),
              ),
              Positioned(
                top: 0, left: 0, right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Row(children: [
                      _CircleBtn(
                        icon: Icons.keyboard_arrow_down,
                        onTap: () => Navigator.pop(context),
                        tooltip: isMySession ? '返回（运动继续）' : '返回',
                      ),
                      const Spacer(),
                      if (isMySession)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: _mgr.isPaused ? Colors.orange.shade700 : Colors.blue.shade700,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _mgr.isPaused ? '已暂停' : '进行中',
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
              if (isOtherSession)
                Positioned(
                  top: 80, left: 16, right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: Colors.amber.shade800, borderRadius: BorderRadius.circular(12)),
                    child: Text('当前有《${_mgr.workoutType}》正在进行，请先结束',
                        style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                  ),
                ),
              Positioned(
                bottom: 0, left: 0, right: 0,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 36, height: 4,
                              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
                          const SizedBox(height: 14),
                          Row(children: [
                            _StatCol(label: '时间', value: _fmtDuration(elapsed), big: true),
                            Container(width: 1, height: 40, color: Colors.grey.shade200),
                            _StatCol(label: '平均配速 (/km)', value: _fmtPace(distKm, elapsed)),
                            Container(width: 1, height: 40, color: Colors.grey.shade200),
                            _StatCol(label: '距离 (km)', value: distKm.toStringAsFixed(2)),
                          ]),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _MiniStat(icon: Icons.speed, label: '当前速度',
                                  value: '${(isMySession ? _mgr.currentSpeedKmh : 0.0).toStringAsFixed(1)} km/h'),
                              _MiniStat(icon: Icons.local_fire_department, label: '消耗',
                                  value: '$calories 千卡'),
                              _MiniStat(icon: Icons.flash_on, label: '最大速度',
                                  value: '${(isMySession ? _mgr.maxSpeedKmh : 0.0).toStringAsFixed(1)} km/h'),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _buildControls(isMySession, isOtherSession),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControls(bool isMySession, bool isOtherSession) {
    if (isOtherSession) {
      return _BigBtn(label: '返回', color: Colors.amber.shade700, onTap: () => Navigator.pop(context));
    }
    if (!isMySession) {
      return _BigBtn(label: '开始运动', color: Colors.green.shade600, icon: Icons.play_arrow, onTap: _start);
    }
    if (_mgr.isPaused) {
      return Row(children: [
        Expanded(child: _BigBtn(label: '恢复', color: Colors.orange.shade600, icon: Icons.play_arrow, onTap: _resume)),
        const SizedBox(width: 12),
        Expanded(child: _BigBtn(label: '完成', color: Colors.black87, icon: Icons.stop, onTap: _finish)),
      ]);
    }
    return Row(children: [
      Expanded(child: _BigBtn(label: '暂停', color: Colors.orange.shade600, icon: Icons.pause, onTap: _pause)),
      const SizedBox(width: 12),
      Expanded(child: _BigBtn(label: '完成', color: Colors.black87, icon: Icons.stop, onTap: _finish)),
    ]);
  }
}

class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  const _CircleBtn({required this.icon, required this.onTap, this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black54),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final String label;
  final String value;
  final bool big;
  const _StatCol({required this.label, required this.value, this.big = false});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: big ? 28 : 22, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
      ]),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _MiniStat({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Icon(icon, size: 15, color: Colors.grey.shade500),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
    ]);
  }
}

class _BigBtn extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final VoidCallback onTap;
  const _BigBtn({required this.label, required this.color, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(30)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 6)],
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}