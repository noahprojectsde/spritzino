package de.noahprojects.spritzino.widget

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseLockedException
import java.util.Calendar
import java.util.Locale
import java.util.UUID

/**
 * Direkter Zugriff auf die Flutter-Datenbank (sqflite, Datei "spritzino.db"),
 * damit Widget und Schnelleinstellungs-Kachel ohne App-Start einen Spritz
 * eintragen können. Schema muss mit lib/data/database.dart übereinstimmen.
 * Hochgeladen wird der Eintrag beim nächsten Öffnen der App.
 */
object SpritzDb {
    private const val FILE = "spritzino.db"
    private const val RATE_COUNT = 2
    private const val RATE_WINDOW_MS = 5 * 60 * 1000L

    private val schema = listOf(
        """CREATE TABLE IF NOT EXISTS drinks (
             id TEXT PRIMARY KEY,
             drunk_at INTEGER NOT NULL,
             spritz_day TEXT NOT NULL,
             created_at INTEGER NOT NULL,
             backfilled INTEGER NOT NULL DEFAULT 0,
             lat REAL,
             lon REAL,
             place TEXT,
             sync_state INTEGER NOT NULL DEFAULT 0,
             deleted INTEGER NOT NULL DEFAULT 0
           )""",
        "CREATE INDEX IF NOT EXISTS idx_drinks_day ON drinks(spritz_day)",
        "CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT)",
    )

    data class Summary(val year: Int, val yearCount: Int, val todayCount: Int, val streak: Int)

    sealed class AddResult {
        data class Added(val summary: Summary) : AddResult()
        object RateLimited : AddResult()
    }

    private fun <T> withDb(ctx: Context, block: (SQLiteDatabase) -> T): T {
        val file = ctx.getDatabasePath(FILE)
        file.parentFile?.mkdirs()
        var attempt = 0
        while (true) {
            try {
                val db = SQLiteDatabase.openOrCreateDatabase(file, null)
                try {
                    if (db.version == 0) {
                        schema.forEach { db.execSQL(it) }
                        db.version = 1
                    }
                    return block(db)
                } finally {
                    db.close()
                }
            } catch (e: SQLiteDatabaseLockedException) {
                if (++attempt >= 5) throw e
                Thread.sleep(80L * attempt)
            }
        }
    }

    private fun boundaryHour(db: SQLiteDatabase): Int =
        db.rawQuery("SELECT value FROM meta WHERE key = 'boundary_hour'", null).use {
            if (it.moveToFirst()) it.getString(0)?.toIntOrNull() ?: 5 else 5
        }

    private fun spritzDay(millis: Long, boundary: Int): Calendar =
        Calendar.getInstance().apply {
            timeInMillis = millis
            add(Calendar.HOUR_OF_DAY, -boundary)
        }

    private fun key(c: Calendar): String = String.format(
        Locale.ROOT, "%04d-%02d-%02d",
        c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH)
    )

    fun summary(ctx: Context): Summary = withDb(ctx) { summary(it) }

    private fun summary(db: SQLiteDatabase): Summary {
        val today = spritzDay(System.currentTimeMillis(), boundaryHour(db))
        val year = today.get(Calendar.YEAR)
        val todayKey = key(today)
        val yearCount = db.rawQuery(
            "SELECT COUNT(*) FROM drinks WHERE deleted = 0 AND spritz_day LIKE ?",
            arrayOf("$year-%")
        ).use { if (it.moveToFirst()) it.getInt(0) else 0 }
        val todayCount = db.rawQuery(
            "SELECT COUNT(*) FROM drinks WHERE deleted = 0 AND spritz_day = ?",
            arrayOf(todayKey)
        ).use { if (it.moveToFirst()) it.getInt(0) else 0 }

        // Tages-Streak: aufeinanderfolgende Tage bis heute bzw. gestern
        val days = HashSet<String>()
        db.rawQuery(
            "SELECT DISTINCT spritz_day FROM drinks WHERE deleted = 0 ORDER BY spritz_day DESC LIMIT 400",
            null
        ).use { while (it.moveToNext()) days.add(it.getString(0)) }
        val cursor = today.clone() as Calendar
        if (!days.contains(key(cursor))) cursor.add(Calendar.DAY_OF_MONTH, -1)
        var streak = 0
        while (days.contains(key(cursor))) {
            streak++
            cursor.add(Calendar.DAY_OF_MONTH, -1)
        }
        return Summary(year, yearCount, todayCount, streak)
    }

    fun addDrink(ctx: Context): AddResult = withDb(ctx) { db ->
        val now = System.currentTimeMillis()
        val near = db.rawQuery(
            "SELECT COUNT(*) FROM drinks WHERE deleted = 0 AND drunk_at > ? AND drunk_at < ?",
            arrayOf((now - RATE_WINDOW_MS).toString(), (now + RATE_WINDOW_MS).toString())
        ).use { if (it.moveToFirst()) it.getInt(0) else 0 }
        if (near >= RATE_COUNT) return@withDb AddResult.RateLimited

        val values = ContentValues().apply {
            put("id", UUID.randomUUID().toString())
            put("drunk_at", now)
            put("spritz_day", key(spritzDay(now, boundaryHour(db))))
            put("created_at", now)
            put("backfilled", 0)
            put("sync_state", 0)
            put("deleted", 0)
        }
        db.insertOrThrow("drinks", null, values)
        AddResult.Added(summary(db))
    }
}
