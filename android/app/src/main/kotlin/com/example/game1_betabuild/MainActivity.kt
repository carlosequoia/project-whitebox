package com.example.game1_betabuild

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private var learning: MethodChannel? = null
    private var audio: ExplorerSound? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Flutter's default click would duplicate the app cue and bypass mute.
        window.decorView.isSoundEffectsEnabled = false
        val context = applicationContext
        audio = ExplorerSound(context, flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // Serialize reads and writes off the UI thread. A failed disk commit
        // must reach Flutter so the learner can retry saving.
        learning = MethodChannel(
            messenger,
            "cpu_explorer/learning",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        )
        learning?.setMethodCallHandler { call, result ->
            val prefs = context.getSharedPreferences("cpu_explorer", MODE_PRIVATE)
            when (call.method) {
                "read" -> result.success(prefs.getString("progress", null))
                "write" -> {
                    val progress = call.arguments as? String
                    if (progress == null) {
                        result.error("invalid_progress", "Expected saved progress text.", null)
                    } else if (prefs.edit().putString("progress", progress).commit()) {
                        result.success(null)
                    } else {
                        result.error("write_failed", "Could not save progress.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        learning?.setMethodCallHandler(null)
        learning = null
        audio?.detach()
        audio = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
