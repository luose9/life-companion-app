import 'package:flutter/foundation.dart';
import '../models/schedule.dart';
import 'app_settings_service.dart';
import 'notification_service.dart';

class ScheduleAlerts {
  static const offset = 10000;

  static bool recurring(Schedule task) =>
      task.repeatRule != null && task.repeatRule != 'none';

  // ── 调度通知 ──
  static Future<void> schedule(Schedule s) async {
    if (s.id == null || s.startTime == null) return;
    try {
      final nId = offset + s.id!;
      final nIdEarly = offset + 50000 + s.id!;
      await NotificationService.instance.cancel(nId);
      await NotificationService.instance.cancel(nIdEarly);
      if (await AppSettingsService.isNoReminderMode() ||
          !await AppSettingsService.isModuleNotifyEnabled('schedules') ||
          await AppSettingsService.isVacationMode()) return;
      final startAt = DateTime.fromMillisecondsSinceEpoch(s.startTime!);
      final vibOn = s.vibrate != 2;
      final rule = s.repeatRule;
      if (!recurring(s) && (s.status == 'done' || !startAt.isAfter(DateTime.now()))) return;
      if (rule == null || rule == 'none') {
        await NotificationService.instance.scheduleNotification(nId, '📋 ${s.title}', '这个任务该开始了，慢慢来 ☀️', startAt, soundPath: s.soundPath, enableVibration: vibOn);
      } else {
        await NotificationService.instance.scheduleRecurring(nId, '📋 ${s.title}', '这个任务该开始了，慢慢来 ☀️', startAt, rule, soundPath: s.soundPath, enableVibration: vibOn);
      }
      // 提前提醒
      final remind = s.remindMinutes ?? 0;
      if (remind > 0) {
        final earlyAt = startAt.subtract(Duration(minutes: remind));
        if (!recurring(s) && !earlyAt.isAfter(DateTime.now())) return;
        if (rule == null || rule == 'none') {
          await NotificationService.instance.scheduleNotification(nIdEarly, '⏰ 还有${remind}分钟', s.title, earlyAt, soundPath: s.soundPath, enableVibration: vibOn);
        } else {
          await NotificationService.instance.scheduleRecurring(nIdEarly, '⏰ 还有${remind}分钟', s.title, earlyAt, rule, soundPath: s.soundPath, enableVibration: vibOn);
        }
      }
    } catch (e) {
      debugPrint('_scheduleNotify error: $e');
    }
  }

  static Future<void> cancel(Schedule s) async {
    if (s.id == null) return;
    await NotificationService.instance.cancel(offset + s.id!);
    await NotificationService.instance.cancel(offset + 50000 + s.id!);
  }

}
