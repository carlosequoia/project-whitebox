package com.example.game1_betabuild

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** One shared, bounded pool of decoded one-shots. No Android audio focus takeover. */
class ExplorerSound(private val context: Context, engine: FlutterEngine) {
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "cpu_explorer/sound")
    private val prefs = context.getSharedPreferences("cpu_explorer", Context.MODE_PRIVATE)
    private val storage = Executors.newSingleThreadExecutor()
    private var pool: SoundPool? = null
    private val ids = mutableMapOf<String, Int>()
    private val streams = IntArray(4)
    private var cursor = 0
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "read", "save" -> storage.execute {
                    try {
                        if (call.method == "read") {
                            result.success(prefs.getString("sound.v1", null))
                        } else if (prefs.edit().putString("sound.v1", call.arguments as String).commit()) {
                            result.success(null)
                        } else {
                            result.error("write_failed", "Could not save sound settings.", null)
                        }
                    } catch (_: Exception) {
                        result.error("storage_failed", "Could not access sound settings.", null)
                    }
                }
                "load" -> load(call.arguments as List<*>, result)
                "play" -> {
                    val args = call.arguments as List<*>
                    val id = ids[args[0] as String]
                    val volume = (args[1] as Number).toFloat().coerceIn(0f, 1f)
                    if (id != null && volume > 0) {
                        streams[cursor] = pool?.play(id, volume, volume, 1, 0, 1f) ?: 0
                        cursor = (cursor + 1) % streams.size
                    }
                    result.success(null)
                }
                "stop" -> {
                    for (stream in streams) if (stream != 0) pool?.stop(stream)
                    streams.fill(0)
                    result.success(null)
                }
                "dispose" -> { release(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    private fun load(names: List<*>, result: MethodChannel.Result) {
        release()
        if (names.isEmpty()) {
            result.success(emptyList<String>())
            return
        }
        pending = result
        try {
            val audio = SoundPool.Builder().setMaxStreams(streams.size)
                .setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                .build()
            pool = audio
            var left = names.size
            val loading = mutableMapOf<Int, String>()
            val failed = mutableListOf<String>()
            fun complete() {
                if (--left == 0) {
                    pending?.success(failed)
                    pending = null
                }
            }
            audio.setOnLoadCompleteListener { current, sample, status ->
                if (current !== pool) return@setOnLoadCompleteListener
                val name = loading.remove(sample) ?: return@setOnLoadCompleteListener
                if (status == 0) ids[name] = sample else failed.add(name)
                complete()
            }
            val loader = FlutterInjector.instance().flutterLoader()
            val validName = Regex("[a-z0-9]+")
            for (name in names) {
                require(name is String && name.matches(validName))
                val sample = try {
                    val path = loader.getLookupKeyForAsset("assets/sounds/$name.wav")
                    context.assets.openFd(path).use { audio.load(it, 1) }
                } catch (_: Exception) {
                    0
                }
                if (sample == 0) {
                    failed.add(name)
                    complete()
                } else {
                    loading[sample] = name
                }
            }
        } catch (_: Exception) {
            release()
        }
    }

    private fun release() {
        pending?.error("sound_unavailable", "Sound bank could not be loaded.", null)
        pending = null
        pool?.release()
        pool = null
        streams.fill(0)
        ids.clear()
    }

    fun detach() {
        channel.setMethodCallHandler(null)
        storage.shutdown()
        release()
    }
}
