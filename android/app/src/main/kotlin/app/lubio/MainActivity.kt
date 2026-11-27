// SPDX-License-Identifier: GPL-3.0-or-later
package app.lubio

import android.annotation.SuppressLint
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Small platform channel for what the plugins do not cover:
 * the system accent colour (Material You, Android 12+), battery
 * optimisation status, and shortcuts to the system settings screens.
 */
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.lubio/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "accentColors" -> result.success(accentColors())
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        result.success(requestIgnoreBatteryOptimizations())
                    }
                    "openNotificationSettings" -> {
                        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        result.success(start(intent))
                    }
                    // Open a file saved by the user (PDF summary) in another app.
                    "openDocument" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        val intent = Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, call.argument<String>("mime"))
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                        result.success(start(intent))
                    }
                    // App lock on: hide the content in the recent apps
                    // screen (and block screenshots).
                    "setSecure" -> {
                        val on = call.arguments as? Boolean ?: false
                        runOnUiThread {
                            if (on) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** [fill, darker variant for text on light backgrounds], or null before Android 12. */
    private fun accentColors(): List<Long>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        val fill = getColor(android.R.color.system_accent1_200)
        val text = getColor(android.R.color.system_accent1_600)
        return listOf(fill.toLong() and 0xFFFFFFFFL, text.toLong() and 0xFFFFFFFFL)
    }

    @SuppressLint("BatteryLife")
    private fun requestIgnoreBatteryOptimizations(): Boolean {
        val direct = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            .setData(Uri.parse("package:$packageName"))
        return start(direct) || start(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
    }

    private fun start(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (e: Exception) {
        false
    }
}
