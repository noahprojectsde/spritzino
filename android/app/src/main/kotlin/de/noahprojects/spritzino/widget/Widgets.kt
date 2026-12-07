package de.noahprojects.spritzino.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.TileService
import android.widget.RemoteViews
import android.widget.Toast
import de.noahprojects.spritzino.MainActivity
import de.noahprojects.spritzino.R
import kotlin.concurrent.thread

/** Kleines 1×1-Widget: Glas + Zähler, Tippen = +1 */
class SpritzWidgetSmall : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) =
        WidgetUpdater.updateAll(ctx)
}

/** Mittleres 2×2-Widget: Jahreszahl, Streak, +1-Knopf */
class SpritzWidgetMedium : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) =
        WidgetUpdater.updateAll(ctx)
}

/** Empfängt Klicks auf "+1" aus Widgets */
class AddDrinkReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        if (intent.action != ACTION_ADD) return
        val pending = goAsync()
        val app = ctx.applicationContext
        thread {
            try {
                val result = SpritzDb.addDrink(app)
                WidgetUpdater.updateAll(app)
                WidgetUpdater.toast(app, result)
            } catch (_: Exception) {
                WidgetUpdater.toast(app, null)
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        const val ACTION_ADD = "de.noahprojects.spritzino.ADD_DRINK"
    }
}

object WidgetUpdater {
    fun updateAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        val summary = try {
            SpritzDb.summary(ctx)
        } catch (_: Exception) {
            null
        }
        val smallIds = mgr.getAppWidgetIds(ComponentName(ctx, SpritzWidgetSmall::class.java))
        val mediumIds = mgr.getAppWidgetIds(ComponentName(ctx, SpritzWidgetMedium::class.java))

        for (id in smallIds) {
            val v = RemoteViews(ctx.packageName, R.layout.widget_small)
            v.setTextViewText(R.id.count, summary?.yearCount?.toString() ?: "–")
            v.setOnClickPendingIntent(R.id.root, addIntent(ctx))
            mgr.updateAppWidget(id, v)
        }
        for (id in mediumIds) {
            val v = RemoteViews(ctx.packageName, R.layout.widget_medium)
            v.setTextViewText(R.id.count, summary?.yearCount?.toString() ?: "–")
            v.setTextViewText(R.id.year, "Spritz in ${summary?.year ?: ""}")
            val streak = summary?.streak ?: 0
            v.setTextViewText(
                R.id.streak,
                when {
                    streak == 0 -> "Heute: ${summary?.todayCount ?: 0}"
                    streak == 1 -> "🔥 1 Tag · heute ${summary?.todayCount ?: 0}"
                    else -> "🔥 $streak Tage · heute ${summary?.todayCount ?: 0}"
                }
            )
            v.setOnClickPendingIntent(R.id.plus, addIntent(ctx))
            v.setOnClickPendingIntent(R.id.root, openAppIntent(ctx))
            mgr.updateAppWidget(id, v)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            TileService.requestListeningState(ctx, ComponentName(ctx, SpritzTileService::class.java))
        }
    }

    fun toast(ctx: Context, r: SpritzDb.AddResult?) {
        val text = when (r) {
            is SpritzDb.AddResult.Added -> "+1 Spritz! Salute 🥂 (${r.summary.yearCount} in ${r.summary.year})"
            SpritzDb.AddResult.RateLimited -> "Langsam! Maximal 2 Spritz in 5 Minuten 😉"
            null -> "Konnte nicht speichern – öffne die App"
        }
        android.os.Handler(ctx.mainLooper).post {
            Toast.makeText(ctx, text, Toast.LENGTH_SHORT).show()
        }
    }

    private fun addIntent(ctx: Context): PendingIntent {
        val i = Intent(ctx, AddDrinkReceiver::class.java).setAction(AddDrinkReceiver.ACTION_ADD)
        return PendingIntent.getBroadcast(
            ctx, 1, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun openAppIntent(ctx: Context): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            ctx, 2, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
