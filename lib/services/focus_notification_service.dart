import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:life_companion_app/services/notification_service.dart';
import 'package:life_companion_app/services/session_manager.dart';

/// 专注会话后台通知服务
/// 复用 NotificationService 的同一 plugin 实例，避免双重初始化冲突
class FocusNotificationService {
  FocusNotificationService._();

  static const _channelId = 'focus_session_v1';
  static const _notifId = 9901;

  // 使用 NotificationService 的共享 plugin，不再自行初始化
  static FlutterLocalNotificationsPlugin get _plugin =>
      NotificationService.instance.plugin;

  static Timer? _updateTimer;

  // ── 开始推送（并启动每 30 秒更新）──
  static Future<void> start(String goalTitle) async {
    _updateTimer?.cancel();
    await _show(goalTitle, '00:00', false);
    _updateTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final mgr = FocusSessionManager.instance;
      if (!mgr.isActive) {
        _updateTimer?.cancel();
        cancel();
        return;
      }
      _show(mgr.goalTitle, _fmtElapsed(mgr.elapsed), mgr.isPaused);
    });
  }

  // ── 暂停时更新通知 ──
  static Future<void> notifyPaused(String goalTitle, Duration elapsed) async {
    await _show(goalTitle, _fmtElapsed(elapsed), true);
  }

  // ── 恢复时更新通知 ──
  static Future<void> notifyResumed(String goalTitle) async {
    await _show(
        goalTitle, _fmtElapsed(FocusSessionManager.instance.elapsed), false);
  }

  // ── 结束时取消通知 ──
  static Future<void> cancel() async {
    _updateTimer?.cancel();
    _updateTimer = null;
    await _plugin.cancel(_notifId);
  }

  static Future<void> _show(
      String title, String elapsed, bool isPaused) async {
    final notifTitle = isPaused ? '「$title」暂停中' : '「$title」专注中 ⏱';
    final notifBody = isPaused
        ? '已专注 $elapsed · 点击返回继续'
        : '已专注 $elapsed · 保持专注！';

    await _plugin.show(
      _notifId,
      notifTitle,
      notifBody,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          '专注计时',
          channelDescription: '专注会话进行中',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          showWhen: false,
          icon: '@mipmap/ic_launcher',
        ),
      ),
    );
  }

  static String _fmtElapsed(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    if (h > 0) {
      return '${h}小时${m.toString().padLeft(2, '0')}分钟';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
