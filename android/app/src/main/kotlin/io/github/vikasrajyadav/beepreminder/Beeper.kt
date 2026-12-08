package io.github.vikasrajyadav.beepreminder

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import org.json.JSONObject
import java.util.Calendar

/**
 * Plays beeps without notifications: one exact alarm at a time, which plays
 * the sound and then sets the next alarm. Nothing runs between beeps.
 * The schedule follows the same rules as lib/beep_plan.dart.
 */
object Beeper {
    private const val PREFS = "beep"
    private const val KEY = "settings"
    private const val ACTION_BEEP = "io.github.vikasrajyadav.beepreminder.BEEP"

    private val sounds = mapOf(
        "beep" to R.raw.beep_single,
        "doubleBeep" to R.raw.beep_double,
        "chime" to R.raw.chime,
    )

    /** Saves the settings from the app and schedules the next beep. */
    fun apply(context: Context, settings: Map<*, *>) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY, JSONObject(settings).toString()).apply()
        removeOldNotificationChannels(context)
        scheduleNext(context)
    }

    private fun load(context: Context): JSONObject? {
        val json = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            // Saved by 1.0.2 and older, before this class existed.
            ?: context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString("flutter.beepSettings", null)
        return json?.let { runCatching { JSONObject(it) }.getOrNull() }
    }

    fun isBatteryExempt(context: Context): Boolean =
        context.getSystemService(PowerManager::class.java)
            .isIgnoringBatteryOptimizations(context.packageName)

    fun canScheduleExact(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

    fun scheduleNext(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val intent = PendingIntent.getBroadcast(
            context, 0,
            Intent(context, BeepReceiver::class.java).setAction(ACTION_BEEP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarms.cancel(intent)
        val settings = load(context) ?: return
        if (!settings.optBoolean("enabled")) return
        val at = nextBeep(settings, System.currentTimeMillis()) ?: return

        if (canScheduleExact(context)) {
            // An alarm clock alarm: the highest priority Android has. It fires on
            // time even in deep sleep and is exempt from battery limits.
            val open = PendingIntent.getActivity(
                context, 0, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE,
            )
            alarms.setAlarmClock(AlarmManager.AlarmClockInfo(at, open), intent)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        }
    }

    /** The first beep after [now], in milliseconds, or null if there is none. */
    private fun nextBeep(s: JSONObject, now: Long): Long? {
        val interval = s.optInt("intervalMinutes", 15).coerceAtLeast(1)
        val active = s.optBoolean("activeHoursEnabled")
        val start = if (active) s.optInt("startMinute") else 0
        val length = if (active) Math.floorMod(s.optInt("endMinute") - start, 1440) else 0
        // The end time is included. Equal start and end means all 24 hours.
        val last = if (length == 0) 1439 else length
        val days = s.optJSONArray("days")?.let { a -> (0 until a.length()).map { a.getInt(it) } }
            ?.toSet() ?: emptySet()
        if (active && days.isEmpty()) return null

        // Start at yesterday, to catch a window that runs past midnight.
        for (add in -1..8) {
            val day = Calendar.getInstance().apply {
                timeInMillis = now
                set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
                add(Calendar.DAY_OF_MONTH, add)
            }
            // Calendar counts 1 = Sunday; the settings use 1 = Monday.
            val weekday = (day.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
            if (active && weekday !in days) continue
            var offset = 0
            while (offset <= last) {
                val at = (day.clone() as Calendar).apply { add(Calendar.MINUTE, start + offset) }
                // A second's margin so the beep that is firing is not chosen again.
                if (at.timeInMillis > now + 1000) return at.timeInMillis
                offset += interval
            }
        }
        return null
    }

    /** Plays a beep, following the phone's ringer mode, then calls [done]. */
    fun play(context: Context, sound: String?, silentBeep: Boolean, done: () -> Unit = {}) {
        val audio = context.getSystemService(AudioManager::class.java)
        val ringer = audio.ringerMode
        val resource = sounds[sound] // null means vibrate only
        // Alarm audio is the only kind a silent phone still plays.
        val alarm = silentBeep && resource != null

        var finished = false
        val handler = Handler(Looper.getMainLooper())
        fun finish() {
            if (finished) return
            finished = true
            done()
        }

        if (resource != null && (alarm || ringer == AudioManager.RINGER_MODE_NORMAL)) {
            val attributes = AudioAttributes.Builder()
                .setUsage(if (alarm) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val player = MediaPlayer.create(context, resource, attributes, audio.generateAudioSessionId())
            if (player != null) {
                player.setOnCompletionListener { it.release(); finish() }
                player.start()
            }
        }
        val buzz = resource == null || (!alarm && ringer == AudioManager.RINGER_MODE_VIBRATE)
        if (buzz && ringer != AudioManager.RINGER_MODE_SILENT) vibrate(context)
        // In case the sound never completes; the sounds are under 2 s.
        handler.postDelayed(::finish, 4000)
    }

    @Suppress("DEPRECATION")
    private fun vibrate(context: Context) {
        val vibrator = context.getSystemService(Vibrator::class.java)
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION).build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(300, VibrationEffect.DEFAULT_AMPLITUDE), attributes)
        } else {
            vibrator.vibrate(300, attributes)
        }
    }

    /** Version 1.0.2 and older used notification channels; remove them. */
    fun removeOldNotificationChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.cancelAll()
        manager.notificationChannels.forEach { manager.deleteNotificationChannel(it.id) }
    }

    fun onAlarm(context: Context, receiver: BroadcastReceiver) {
        val settings = load(context) ?: return
        if (!settings.optBoolean("enabled")) return
        // Set the next alarm first, so the chain continues even if playing fails.
        scheduleNext(context)
        val pending = receiver.goAsync()
        play(context, settings.optString("sound"), settings.optBoolean("beepWhenSilent", true)) {
            pending.finish()
        }
    }
}

/** Receives each beep alarm, and restarts the schedule after reboots and updates. */
class BeepReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == "io.github.vikasrajyadav.beepreminder.BEEP") {
            Beeper.onAlarm(context, this)
        } else {
            if (intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
                Beeper.removeOldNotificationChannels(context)
            }
            Beeper.scheduleNext(context)
        }
    }
}
