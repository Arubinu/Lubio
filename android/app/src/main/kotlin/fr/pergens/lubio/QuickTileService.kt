// SPDX-License-Identifier: GPL-3.0-or-later
package fr.pergens.lubio

import android.content.ComponentName
import android.content.Context
import android.graphics.drawable.Icon
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * "Taken ✓" tile of the Quick Settings: confirms the next dose of today
 * without opening Lubio. Runs the Dart entry point `quickTileTapped`
 * (lib/main.dart) in a short-lived engine, which also shows a short
 * confirmation notification.
 *
 * The label (translated) and the icon (neutral when the app is disguised or
 * in discreet mode) are pushed by the app through [save].
 */
class QuickTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        val tile = qsTile ?: return
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        tile.label = prefs.getString(KEY_LABEL, null) ?: getString(R.string.quick_tile_label)
        val neutral = prefs.getBoolean(KEY_NEUTRAL, false)
        tile.icon = Icon.createWithResource(this, if (neutral) R.drawable.ic_stat_neutral else R.drawable.ic_stat_lubio)
        tile.state = Tile.STATE_INACTIVE
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        // The tile is reachable on the lock screen: ask to unlock first.
        if (isLocked) unlockAndRun { take(applicationContext) } else take(applicationContext)
    }

    companion object {
        private const val PREFS = "quick_tile"
        private const val KEY_LABEL = "label"
        private const val KEY_NEUTRAL = "neutral"

        /** Kept while the Dart code runs; one tap at a time. */
        private var engine: FlutterEngine? = null

        /** Label and icon chosen by the app, then a refresh of the tile. */
        fun save(context: Context, label: String, neutral: Boolean) {
            context.getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                .putString(KEY_LABEL, label)
                .putBoolean(KEY_NEUTRAL, neutral)
                .apply()
            try {
                requestListeningState(context, ComponentName(context, QuickTileService::class.java))
            } catch (e: Exception) {
                // Tile not added: nothing to refresh.
            }
        }

        /** Confirms the next dose of today (tile and home screen widget). */
        fun take(app: Context) {
            val main = Handler(Looper.getMainLooper())
            main.post {
                if (engine != null) return@post
                try {
                    val loader = FlutterInjector.instance().flutterLoader()
                    loader.startInitialization(app)
                    loader.ensureInitializationComplete(app, null)
                    val e = FlutterEngine(app)
                    engine = e
                    val release = Runnable {
                        if (engine === e) {
                            engine = null
                            e.destroy()
                        }
                    }
                    MethodChannel(e.dartExecutor.binaryMessenger, "fr.pergens.lubio/tile").setMethodCallHandler { call, result ->
                        result.success(null)
                        if (call.method == "done") main.post(release)
                    }
                    e.dartExecutor.executeDartEntrypoint(
                        DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "quickTileTapped"),
                    )
                    // Safety net if the Dart side never answers.
                    main.postDelayed(release, 15_000)
                } catch (e: Exception) {
                    engine?.destroy()
                    engine = null
                }
            }
        }
    }
}
