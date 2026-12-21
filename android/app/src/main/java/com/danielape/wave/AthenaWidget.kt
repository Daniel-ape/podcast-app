package com.danielape.wave

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.drawable.BitmapDrawable
import android.net.Uri
import android.widget.RemoteViews
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Hemskärmswidgeten: systemet ber om en uppdatering när den läggs till */
class AthenaWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        AthenaWidget.update(context)
    }

    /** Knapparna i widgeten: spela/pausa och hoppa 30 s, direkt utan att öppna appen */
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val player = runCatching { WaveApp.player }.getOrNull() ?: return
        when (intent.action) {
            AthenaWidget.ACTION_TOGGLE -> {
                if (player.current == null) WaveApp.library.history.firstOrNull()?.let { player.play(it) } else player.toggle()
            }
            AthenaWidget.ACTION_BACK -> player.skip(-30)
            AthenaWidget.ACTION_FWD -> player.skip(30)
            else -> return
        }
        AthenaWidget.update(context)
    }
}

/** Ritar widgeten "Fortsätt lyssna" från det som spelas just nu, eller det man lyssnade på senast */
object AthenaWidget {
    const val ACTION_TOGGLE = "com.danielape.wave.widget.TOGGLE"
    const val ACTION_BACK = "com.danielape.wave.widget.BACK"
    const val ACTION_FWD = "com.danielape.wave.widget.FWD"
    private var art: Bitmap? = null
    private var artUrl: String? = null

    fun update(context: Context) {
        val app = context.applicationContext
        val manager = AppWidgetManager.getInstance(app)
        val ids = manager.getAppWidgetIds(ComponentName(app, AthenaWidgetProvider::class.java))
        if (ids.isEmpty()) return
        val e = runCatching { WaveApp.player.current ?: WaveApp.library.history.firstOrNull() }.getOrNull()
        val url = e?.artworkUrl
        if (url != null && url != artUrl) {
            // Omslaget hämtas i bakgrunden, sedan ritas widgeten om
            artUrl = url
            MainScope().launch {
                art = withContext(Dispatchers.IO) {
                    runCatching {
                        val req = coil.request.ImageRequest.Builder(app).data(url).size(300).allowHardware(false).build()
                        ((coil.Coil.imageLoader(app).execute(req) as? coil.request.SuccessResult)?.drawable as? BitmapDrawable)?.bitmap
                    }.getOrNull()
                }
                draw(app, manager, ids)
            }
        }
        draw(app, manager, ids)
    }

    private fun draw(app: Context, manager: AppWidgetManager, ids: IntArray) {
        val v = RemoteViews(app.packageName, R.layout.widget_continue)
        val e = runCatching { WaveApp.player.current ?: WaveApp.library.history.firstOrNull() }.getOrNull()
        if (e != null) {
            val playing = runCatching { WaveApp.player.isPlaying && WaveApp.player.current?.id == e.id }.getOrDefault(false)
            val pos = runCatching { if (WaveApp.player.current?.id == e.id) WaveApp.player.position else WaveApp.library.position(e) }.getOrDefault(0.0)
            val dur = runCatching { WaveApp.player.duration.takeIf { it > 0 && WaveApp.player.current?.id == e.id } }.getOrNull() ?: e.duration ?: 0.0
            v.setTextViewText(R.id.widget_title, e.title)
            v.setTextViewText(R.id.widget_podcast, e.podcastTitle)
            v.setProgressBar(R.id.widget_progress, 1000, if (dur > 0) (pos / dur * 1000).toInt().coerceIn(0, 1000) else 0, false)
            v.setImageViewResource(R.id.widget_play, if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play)
            art?.let { v.setImageViewBitmap(R.id.widget_art, it) }
            v.setTextViewText(R.id.widget_time, if (dur > 0) com.danielape.wave.ui.tr("${maxOf(1, ((dur - pos) / 60).toInt())} min kvar") else "")
        }
        // Tryck var som helst: öppna appen och fortsätt spela där man var
        val open = Intent(Intent.ACTION_VIEW, Uri.parse("athena://resume")).setPackage(app.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val pi = PendingIntent.getActivity(app, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        v.setOnClickPendingIntent(R.id.widget_root, pi)
        fun action(a: String, code: Int) = PendingIntent.getBroadcast(app, code,
            Intent(app, AthenaWidgetProvider::class.java).setAction(a), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        v.setOnClickPendingIntent(R.id.widget_play, action(ACTION_TOGGLE, 1))
        v.setOnClickPendingIntent(R.id.widget_back, action(ACTION_BACK, 2))
        v.setOnClickPendingIntent(R.id.widget_fwd, action(ACTION_FWD, 3))
        manager.updateAppWidget(ids, v)
    }
}
