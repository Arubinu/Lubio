// SPDX-License-Identifier: GPL-3.0-or-later
package fr.pergens.lubio.widget;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProviderInfo;
import android.content.Context;
import android.content.Intent;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Stores the data of the home screen widget and asks the app's widget
 * provider to redraw. Being a plugin, it is available in every Flutter
 * engine of the app, background ones included.
 */
public final class LubioWidgetPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    /** Read by the widget provider of the app. */
    public static final String PREFS = "home_widget";
    public static final String KEY = "snapshot";
    public static final String ACTION_REFRESH = "fr.pergens.lubio.widget.REFRESH";

    private MethodChannel channel;
    private Context context;

    @Override
    public void onAttachedToEngine(FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "fr.pergens.lubio/widget");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        channel = null;
    }

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        if (!"update".equals(call.method)) {
            result.notImplemented();
            return;
        }
        final String json = (String) call.arguments;
        final android.content.SharedPreferences prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!hasWidget()) {
            // Names of treatments are only kept outside the encrypted
            // storage while the user shows them on the home screen.
            prefs.edit().remove(KEY).apply();
            result.success(false);
            return;
        }
        if (!json.equals(prefs.getString(KEY, null))) {
            prefs.edit().putString(KEY, json).apply();
            context.sendBroadcast(new Intent(ACTION_REFRESH).setPackage(context.getPackageName()));
        }
        result.success(true);
    }

    private boolean hasWidget() {
        final AppWidgetManager manager = AppWidgetManager.getInstance(context);
        if (manager == null) return false;
        for (AppWidgetProviderInfo info : manager.getInstalledProviders()) {
            if (context.getPackageName().equals(info.provider.getPackageName())
                    && manager.getAppWidgetIds(info.provider).length > 0) {
                return true;
            }
        }
        return false;
    }
}
