package com.asc.gift_flow

import android.media.MediaPlayer
import android.media.RingtoneManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "giftflow/sound")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        play(call.argument<String>("id") ?: "default")
                        result.success(null)
                    }
                    "stop" -> {
                        stop()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun stop() {
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        player?.release()
        player = null
    }

    /** Phát thử âm thông báo: "default" = âm hệ thống, "none" = im lặng, còn lại là res/raw/snd_<id>. */
    private fun play(id: String) {
        stop()
        try {
            if (id == "none") return
            val p = if (id == "default") {
                MediaPlayer.create(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            } else {
                val res = resources.getIdentifier("snd_$id", "raw", packageName)
                if (res == 0) return
                MediaPlayer.create(this, res)
            }
            p?.setOnCompletionListener {
                it.release()
                if (player === it) player = null
            }
            player = p
            p?.start()
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        stop()
        super.onDestroy()
    }
}
