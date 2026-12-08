package io.github.vikasrajyadav.beepreminder

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Connects the Flutter screen to [Beeper]. */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "beep/android")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "apply" -> {
                        Beeper.apply(this, call.arguments as Map<*, *>)
                        result.success(null)
                    }
                    "preview" -> {
                        Beeper.play(
                            this,
                            call.argument<String>("sound"),
                            call.argument<Boolean>("silentBeep") == true,
                        )
                        result.success(null)
                    }
                    "requestExactAlarms" -> {
                        // Only Android 12 asks the user; newer versions grant it.
                        if (!Beeper.canScheduleExact(this) &&
                            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
                        ) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                    Uri.parse("package:$packageName"),
                                ),
                            )
                        }
                        result.success(Beeper.canScheduleExact(this))
                    }
                    "batteryExempt" -> result.success(Beeper.isBatteryExempt(this))
                    "requestBatteryExemption" -> {
                        // Shows Android's own Allow / Deny dialog.
                        if (!Beeper.isBatteryExempt(this)) {
                            @Suppress("BatteryLife")
                            startActivity(
                                Intent(
                                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName"),
                                ),
                            )
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
