package com.asc.gift_flow

import android.content.Intent
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.content.FileProvider
import java.io.File
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin

class MainActivity : FlutterActivity() {
    companion object {
        const val FSN_NATIVE_AD_FACTORY_ID = "fsn_native_ad"
        const val LANG_NATIVE_AD_FACTORY_ID = "lang_native_ad"
    }

    private var player: MediaPlayer? = null

    // Thanh điều hướng (3 nút) sau khi người dùng vuốt gọi ra: tự ẩn lại sau ~3 giây như hành vi
    // "tạm thời" của Android. Chế độ Flutter `manual` chỉ ẩn một lần, nên thanh hiện mãi nếu không xử lý.
    private val navHandler = Handler(Looper.getMainLooper())
    private var navVisibleTicks = 0
    private val navWatcher = object : Runnable {
        override fun run() {
            val root = ViewCompat.getRootWindowInsets(window.decorView)
            val visible = root?.isVisible(WindowInsetsCompat.Type.navigationBars()) == true
            if (visible) {
                navVisibleTicks++
                if (navVisibleTicks >= 3) { // ~3 giây liên tục
                    navVisibleTicks = 0
                    WindowCompat.getInsetsController(window, window.decorView)
                        .hide(WindowInsetsCompat.Type.navigationBars())
                }
            } else {
                navVisibleTicks = 0
            }
            navHandler.postDelayed(this, 1000)
        }
    }

    override fun onResume() {
        super.onResume()
        navVisibleTicks = 0
        navHandler.removeCallbacks(navWatcher)
        navHandler.postDelayed(navWatcher, 1000)
    }

    override fun onPause() {
        navHandler.removeCallbacks(navWatcher)
        super.onPause()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Android 11+: cửa sổ KHÔNG tự thu nhỏ khi mở bàn phím; Flutter vẫn nhận đủ viewInsets của
        // bàn phím. Với adjustResize (khai báo trong manifest), một số máy vừa thu nhỏ cửa sổ vừa
        // báo viewInsets -> bottom sheet cộng đôi khoảng đệm bàn phím (khoảng trắng giữa nội dung
        // và bàn phím). Android 10 trở xuống giữ adjustResize vì không báo inset bàn phím ổn định.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Phải khớp AdsConfig.fsnNativeAdFactoryId phía Dart.
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            FSN_NATIVE_AD_FACTORY_ID,
            FsnNativeAdFactory(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            LANG_NATIVE_AD_FACTORY_ID,
            LangNativeAdFactory(this)
        )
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "giftflow/mail")
            .setMethodCallHandler { call, result ->
                if (call.method == "send") {
                    result.success(
                        sendMail(
                            call.argument<String>("to") ?: "",
                            call.argument<String>("subject") ?: "",
                            call.argument<String>("body") ?: "",
                            call.argument<List<String>>("paths") ?: emptyList()
                        )
                    )
                } else {
                    result.notImplemented()
                }
            }
    }

    /** Mở app email với người nhận/tiêu đề/nội dung và ảnh đính kèm. Trả về false nếu không có app email. */
    private fun sendMail(to: String, subject: String, body: String, paths: List<String>): Boolean {
        return try {
            val dir = File(cacheDir, "feedback").apply { mkdirs() }
            val uris = ArrayList<android.net.Uri>()
            paths.forEachIndexed { i, path ->
                val src = File(path)
                if (!src.exists()) return@forEachIndexed
                val dst = File(dir, "photo_${System.currentTimeMillis()}_$i.jpg")
                src.copyTo(dst, overwrite = true)
                uris.add(FileProvider.getUriForFile(this, "$packageName.feedback_provider", dst))
            }
            val intent = Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                type = "message/rfc822"
                putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
                putExtra(Intent.EXTRA_SUBJECT, subject)
                putExtra(Intent.EXTRA_TEXT, body)
                putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, null))
            true
        } catch (_: Exception) {
            false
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
