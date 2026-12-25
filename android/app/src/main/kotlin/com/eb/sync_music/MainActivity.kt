package com.eb.sync_music

import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.util.Rational
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Two things Flutter can't do by itself: the floating window, and writing the recap video. */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var floats = false
    private val videos = VideoWriter()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "syncmusic/native").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "float" -> {
                        floats = call.arguments == true
                        allowFloating()
                        result.success(null)
                    }
                    "videoStart" -> videos.start(call.argument("path")!!, call.argument("width")!!, call.argument("height")!!,
                        call.argument("fps")!!, call.argument("sound")!!, call.argument("rate")!!, result)
                    "videoFrame" -> videos.frame(call.arguments as ByteArray, result)
                    "videoFinish" -> videos.finish(result)
                    "videoCancel" -> videos.cancel(result)
                    else -> result.notImplemented()
                }
            }
        }
    }

    private val canFloat
        get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    private fun params(): PictureInPictureParams? {
        if (!canFloat) return null
        val b = PictureInPictureParams.Builder().setAspectRatio(Rational(16, 9))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) b.setAutoEnterEnabled(floats).setSeamlessResizeEnabled(false)
        return b.build()
    }

    private fun allowFloating() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) params()?.let { runCatching { setPictureInPictureParams(it) } }
    }

    /** From Android 12 the system does this itself. */
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (floats && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) params()?.let { runCatching { enterPictureInPictureMode(it) } }
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        channel?.invokeMethod("floating", isInPictureInPictureMode)
    }

    override fun onDestroy() {
        videos.cancel(null)
        super.onDestroy()
    }
}
