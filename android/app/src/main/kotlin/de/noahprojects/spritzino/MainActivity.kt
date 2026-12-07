package de.noahprojects.spritzino

import android.app.StatusBarManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.graphics.drawable.Icon
import android.os.Build
import de.noahprojects.spritzino.widget.SpritzTileService
import de.noahprojects.spritzino.widget.SpritzWidgetMedium
import de.noahprojects.spritzino.widget.SpritzWidgetSmall
import de.noahprojects.spritzino.widget.WidgetUpdater
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spritzino/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "refreshWidgets" -> {
                        val app = applicationContext
                        thread { WidgetUpdater.updateAll(app) }
                        result.success(true)
                    }
                    "pinWidget" -> {
                        val mgr = AppWidgetManager.getInstance(this)
                        val cls = if (call.argument<String>("kind") == "small")
                            SpritzWidgetSmall::class.java else SpritzWidgetMedium::class.java
                        if (mgr.isRequestPinAppWidgetSupported) {
                            result.success(mgr.requestPinAppWidget(ComponentName(this, cls), null, null))
                        } else {
                            result.success(false)
                        }
                    }
                    "appVersion" -> {
                        result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                    }
                    "addTile" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            val sbm = getSystemService(StatusBarManager::class.java)
                            sbm.requestAddTileService(
                                ComponentName(this, SpritzTileService::class.java),
                                "+1 Spritz",
                                Icon.createWithResource(this, R.drawable.ic_tile),
                                mainExecutor
                            ) { }
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
