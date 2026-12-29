package com.example.life_companion_app

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL_PRIVACY   = "life_companion/privacy"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── 屏幕安全标志 ──
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_PRIVACY)
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecureFlag") {
                    val secure = call.argument<Boolean>("secure") ?: false
                    if (secure) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
    }
}
