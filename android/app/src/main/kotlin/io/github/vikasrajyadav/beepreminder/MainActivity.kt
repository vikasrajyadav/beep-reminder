package io.github.vikasrajyadav.beepreminder

import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Plays sound previews itself: Android silences notifications that follow each
 * other within seconds, so a notification can't be used to compare sounds.
 */
class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "beep/android")
            .setMethodCallHandler { call, result ->
                if (call.method == "preview") {
                    preview(call.argument<String>("sound"), call.argument<Boolean>("alarm") == true)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /** Behaves like a scheduled beep would with the current ringer mode. */
    private fun preview(sound: String?, alarm: Boolean) {
        val audio = getSystemService(AudioManager::class.java)
        val ringer = audio.ringerMode
        val resource = when (sound) {
            "beep_single" -> R.raw.beep_single
            "beep_double" -> R.raw.beep_double
            "chime" -> R.raw.chime
            else -> null // vibrate only
        }

        player?.release()
        player = null
        if (resource != null && (alarm || ringer == AudioManager.RINGER_MODE_NORMAL)) {
            val attributes = AudioAttributes.Builder()
                .setUsage(
                    if (alarm) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION
                )
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            player = MediaPlayer.create(this, resource, attributes, audio.generateAudioSessionId())
                ?.apply { start() }
        }

        val buzz = resource == null || (!alarm && ringer == AudioManager.RINGER_MODE_VIBRATE)
        if (buzz && ringer != AudioManager.RINGER_MODE_SILENT) vibrate()
    }

    @Suppress("DEPRECATION")
    private fun vibrate() {
        val vibrator = getSystemService(Vibrator::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(300, VibrationEffect.DEFAULT_AMPLITUDE))
        } else {
            vibrator.vibrate(300)
        }
    }

    override fun onDestroy() {
        player?.release()
        player = null
        super.onDestroy()
    }
}
