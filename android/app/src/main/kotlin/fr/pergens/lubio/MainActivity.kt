// SPDX-License-Identifier: GPL-3.0-or-later
package fr.pergens.lubio

import android.annotation.SuppressLint
import android.app.StatusBarManager
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.PersistableBundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Small platform channel for what the plugins do not cover:
 * the system accent colour (Material You, Android 12+), battery
 * optimisation status, and shortcuts to the system settings screens.
 */
class MainActivity : FlutterFragmentActivity() {
    // File being saved through the system "create document" dialog.
    private var pendingSave: Pair<ByteArray, MethodChannel.Result>? = null

    private val createDocument =
        registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { res ->
            val (bytes, result) = pendingSave ?: return@registerForActivityResult
            pendingSave = null
            val uri = res.data?.data
            if (res.resultCode != RESULT_OK || uri == null) {
                result.success(null)
                return@registerForActivityResult
            }
            Thread {
                val written = try {
                    contentResolver.openOutputStream(uri, "w")?.use { it.write(bytes) } != null
                } catch (e: Exception) {
                    false
                }
                runOnUiThread {
                    // The whole content:// URI, so that another app can open it.
                    if (written) result.success(uri.toString()) else result.error("write", null, null)
                }
            }.start()
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.pergens.lubio/system")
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
                    "setQuickTile" -> {
                        QuickTileService.save(
                            this,
                            call.argument<String>("label") ?: getString(R.string.quick_tile_label),
                            call.argument<Boolean>("neutral") ?: false,
                        )
                        result.success(true)
                    }
                    // Android 13+: the system offers to add the tile.
                    "addQuickTile" -> result.success(addQuickTile(call.argument<String>("label")))
                    // Android 8+: the launcher offers to place the widget.
                    "addHomeWidget" -> result.success(HomeWidgetProvider.requestPin(this))
                    "copySecret" -> {
                        val clip = ClipData.newPlainText("Lubio", call.arguments as String)
                        clip.description.extras = PersistableBundle().apply {
                            putBoolean("android.content.extra.IS_SENSITIVE", true)
                        }
                        (getSystemService(CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(clip)
                        result.success(true)
                    }
                    "launcherIcon" -> result.success(currentLauncherIcon())
                    "setLauncherIcon" -> result.success(setLauncherIcon(call.arguments as String))
                    "saveDocument" -> saveDocument(
                        call.argument<String>("name")!!,
                        call.argument<String>("mime")!!,
                        call.argument<ByteArray>("bytes")!!,
                        result,
                    )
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

    private val launcherIcons = listOf("lubio", "agenda", "notes", "weather", "calc")

    /** Activity-alias of a launcher icon (see AndroidManifest.xml). */
    private fun alias(name: String) = ComponentName(
        packageName,
        "${MainActivity::class.java.`package`!!.name}.Launcher${name.replaceFirstChar { it.uppercase() }}",
    )

    private fun currentLauncherIcon(): String {
        for (name in launcherIcons) {
            val state = packageManager.getComponentEnabledSetting(alias(name))
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) return name
        }
        return "lubio"
    }

    /** Enables the chosen launcher entry first, then disables the others. */
    private fun setLauncherIcon(name: String): Boolean {
        if (name !in launcherIcons) return false
        val pm = packageManager
        val flags = PackageManager.DONT_KILL_APP
        pm.setComponentEnabledSetting(alias(name), PackageManager.COMPONENT_ENABLED_STATE_ENABLED, flags)
        for (other in launcherIcons) {
            if (other != name) {
                pm.setComponentEnabledSetting(alias(other), PackageManager.COMPONENT_ENABLED_STATE_DISABLED, flags)
            }
        }
        return true
    }

    private fun addQuickTile(label: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        val manager = getSystemService(StatusBarManager::class.java) ?: return false
        manager.requestAddTileService(
            ComponentName(this, QuickTileService::class.java),
            label ?: getString(R.string.quick_tile_label),
            Icon.createWithResource(this, R.drawable.ic_stat_lubio),
            mainExecutor,
        ) { }
        return true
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

    private fun saveDocument(name: String, mime: String, bytes: ByteArray, result: MethodChannel.Result) {
        if (pendingSave != null) {
            result.error("busy", null, null)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(mime)
            .putExtra(Intent.EXTRA_TITLE, name)
        pendingSave = bytes to result
        try {
            createDocument.launch(intent)
        } catch (e: Exception) {
            pendingSave = null
            result.error("unavailable", e.message, null)
        }
    }

    private fun start(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (e: Exception) {
        false
    }
}
