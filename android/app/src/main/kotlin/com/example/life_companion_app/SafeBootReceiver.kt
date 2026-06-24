package com.example.life_companion_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver

/**
 * 安全包装类，捕获 ScheduledNotificationBootReceiver 在反序列化旧版本通知数据
 * 时抛出的 "Missing type parameter" 异常，防止 App 冷启动闪退。
 *
 * 根本原因：flutter_local_notifications 存储在 SharedPreferences 中的定时通知 JSON
 * 在插件版本升级或渠道重建后格式不兼容，导致 BootReceiver 在开机或 App 更新时崩溃。
 * App 启动后 NotificationService.init() 会调用 cancelAll() 清理脏数据，
 * 之后此 Receiver 将不再崩溃。
 */
class SafeBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            ScheduledNotificationBootReceiver().onReceive(context, intent)
        } catch (_: Exception) {
            // 忽略旧格式数据引起的异常；App 启动时 cancelAll() 会清理脏数据
        }
    }
}
