package com.example.game1_betabuild

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("cpu_explorer", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cpu_explorer/learning")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> result.success(prefs.getString("progress", null))
                    "write" -> {
                        prefs.edit().putString("progress", call.arguments as String).apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
