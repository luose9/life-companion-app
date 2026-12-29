import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

abstract class _Session extends ChangeNotifier {
  final _clock = Stopwatch();
  Timer? _timer;
  DateTime? startTime;
  bool get isActive => startTime != null;
  bool get isPaused => isActive && !_clock.isRunning;
  Duration get elapsed => _clock.elapsed;

  void _begin() {
    startTime = DateTime.now();
    _clock.reset();
    resumeSession();
  }

  void resumeSession() {
    if (!isPaused) return;
    _clock.start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
    notifyListeners();
  }

  void pauseSession() {
    _timer?.cancel();
    _clock.stop();
    notifyListeners();
  }

  void stopSession() {
    startTime = null;
    _clock.stop();
    _clock.reset();
    pauseSession();
  }
}

class FocusSessionManager extends _Session {
  static final instance = FocusSessionManager();
  int? goalId;
  String goalTitle = '';

  void startSession({required int gId, required String title}) {
    if (isActive) return;
    goalId = gId;
    goalTitle = title;
    _begin();
  }
}

class WorkoutSessionManager extends _Session {
  static final instance = WorkoutSessionManager();
  StreamSubscription<Position>? _locations;
  Position? _last;
  String workoutType = '';
  double distanceKm = 0, currentSpeedKmh = 0, maxSpeedKmh = 0;
  final routePoints = <Map<String, dynamic>>[];
  double get avgSpeedKmh =>
      elapsed.inSeconds == 0 ? 0 : distanceKm * 3600 / elapsed.inSeconds;
  String get pace {
    if (distanceKm < .05 || elapsed.inSeconds == 0) return '--:--';
    final seconds = (elapsed.inSeconds / distanceKm).round();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  // 粗略估算，按 60 kg 参考体重计算。
  int get caloriesBurned => (distanceKm * (workoutType == '跑步' ? 60 : 36)).round();

  Future<void> startSession(String type) async {
    if (isActive) return;
    workoutType = type;
    distanceKm = currentSpeedKmh = maxSpeedKmh = 0;
    routePoints.clear();
    _begin();
  }

  void _listen() {
    _locations = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best, distanceFilter: 5,
      ),
    ).listen(_record, onError: (Object _) => pauseSession());
  }

  void _record(Position point) {
    if (!isActive || isPaused || point.accuracy > 35) return;
    final last = _last;
    if (last != null) {
      final meters = Geolocator.distanceBetween(
        last.latitude, last.longitude, point.latitude, point.longitude,
      );
      final ms = point.timestamp.difference(last.timestamp).inMilliseconds;
      if (ms <= 0 || meters * 1000 / ms > 12) return;
      distanceKm += meters / 1000;
      currentSpeedKmh = meters * 3600 / ms;
      if (currentSpeedKmh > maxSpeedKmh) maxSpeedKmh = currentSpeedKmh;
    }
    _last = point;
    routePoints.add({'lat': point.latitude, 'lng': point.longitude});
  }

  @override
  void pauseSession() {
    _last = null;
    currentSpeedKmh = 0;
    _locations?.cancel();
    _locations = null;
    super.pauseSession();
  }

  @override
  void resumeSession() {
    if (!isPaused) return;
    _listen();
    super.resumeSession();
  }


}
