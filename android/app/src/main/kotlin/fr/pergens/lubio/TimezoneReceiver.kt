// SPDX-License-Identifier: GPL-3.0-or-later
package fr.pergens.lubio

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * The time zone or the clock changed (travel, manual change): reminders are
 * absolute instants, so they are rebuilt right away, even if Lubio is not
 * opened. Runs the Dart entry point `timezoneChanged` (lib/main.dart) in a
 * short-lived engine.
 */
class TimezoneReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        val app = context.applicationContext
        val main = Handler(Looper.getMainLooper())
        main.post {
            var engine: FlutterEngine? = null
            try {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(app)
                loader.ensureInitializationComplete(app, null)
                engine = FlutterEngine(app)
                engine.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "timezoneChanged"),
                )
            } catch (e: Exception) {
                engine?.destroy()
                pending.finish()
                return@post
            }
            // Rescheduling takes a few seconds; the broadcast must end well
            // before the system limit.
            main.postDelayed({
                engine?.destroy()
                pending.finish()
            }, 8_000)
        }
    }
}
