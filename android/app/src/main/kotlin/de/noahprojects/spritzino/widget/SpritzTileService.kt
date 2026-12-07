package de.noahprojects.spritzino.widget

import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import kotlin.concurrent.thread

/** Schnelleinstellungs-Kachel "+1 Spritz" */
class SpritzTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        refresh()
    }

    override fun onClick() {
        super.onClick()
        val app = applicationContext
        thread {
            val r = try {
                SpritzDb.addDrink(app)
            } catch (_: Exception) {
                null
            }
            WidgetUpdater.updateAll(app)
            WidgetUpdater.toast(app, r)
            refresh()
        }
    }

    private fun refresh() {
        val app = applicationContext
        thread {
            val s = try {
                SpritzDb.summary(app)
            } catch (_: Exception) {
                null
            }
            val tile = qsTile ?: return@thread
            tile.state = Tile.STATE_INACTIVE
            tile.label = "+1 Spritz"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                tile.subtitle = if (s != null) "${s.yearCount} in ${s.year}" else "Spritzino"
            }
            tile.updateTile()
        }
    }
}
