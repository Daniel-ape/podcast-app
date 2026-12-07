package com.danielape.wave

import android.app.Application
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.ForwardingPlayer
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.MediaController
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import androidx.media3.session.SessionToken
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import org.json.JSONObject

/** Appens globala delar. */
class WaveApp : Application(), coil.ImageLoaderFactory {
    override fun onCreate() {
        super.onCreate()
        prefs = Prefs(this)
        library = Library(this, prefs)
        catalog = Catalog(this, prefs, library)
        player = PlayerController(this, prefs, library)
        library.onDownloadError = { toast(it) }
    }

    /** Bildladdare för omslagen: stor diskcache, mjuk övertoning, sparar även om servern säger "cacha inte" */
    override fun newImageLoader(): coil.ImageLoader =
        coil.ImageLoader.Builder(this)
            .memoryCache { coil.memory.MemoryCache.Builder(this).maxSizePercent(0.25).build() }
            .diskCache { coil.disk.DiskCache.Builder().directory(cacheDir.resolve("artwork")).maxSizeBytes(250L * 1024 * 1024).build() }
            .respectCacheHeaders(false)
            .crossfade(180)
            .build()

    companion object {
        lateinit var prefs: Prefs
        lateinit var library: Library
        lateinit var catalog: Catalog
        lateinit var player: PlayerController

        var message by mutableStateOf<String?>(null)
        fun toast(text: String) { message = text }
    }
}

/** Bakgrundstjänsten som spelar ljudet och visar kontroller på låsskärmen. */
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null

    override fun onCreate() {
        super.onCreate()
        val exo = ExoPlayer.Builder(this)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_SPEECH)
                    .build(),
                true,
            )
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .build()

        // Knapparna "föregående/nästa" på låsskärmen hoppar bakåt/framåt i avsnittet
        val player = object : ForwardingPlayer(exo) {
            private val extra = Player.Commands.Builder()
                .add(Player.COMMAND_SEEK_TO_NEXT).add(Player.COMMAND_SEEK_TO_PREVIOUS)
                .add(Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM).add(Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM)
                .build()

            override fun getAvailableCommands(): Player.Commands =
                super.getAvailableCommands().buildUpon().addAll(extra).build()

            override fun isCommandAvailable(command: Int): Boolean =
                extra.contains(command) || super.isCommandAvailable(command)

            private fun jump(seconds: Int) {
                val target = (currentPosition + seconds * 1000L).coerceAtLeast(0L)
                val d = duration
                seekTo(if (d != C.TIME_UNSET && d > 0) target.coerceAtMost(d) else target)
            }

            override fun seekToNext() = jump(WaveApp.prefs.skipForward)
            override fun seekToPrevious() = jump(-WaveApp.prefs.skipBack)
            override fun seekToNextMediaItem() = jump(WaveApp.prefs.skipForward)
            override fun seekToPreviousMediaItem() = jump(-WaveApp.prefs.skipBack)
            override fun seekForward() = jump(WaveApp.prefs.skipForward)
            override fun seekBack() = jump(-WaveApp.prefs.skipBack)
        }

        val launch = packageManager.getLaunchIntentForPackage(packageName) ?: Intent()
        val pi = PendingIntent.getActivity(
            this, 0, launch, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        session = MediaSession.Builder(this, player).setSessionActivity(pi).build()
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = session

    override fun onTaskRemoved(rootIntent: Intent?) {
        val p = session?.player
        if (p == null || !p.playWhenReady || p.mediaItemCount == 0) stopSelf()
    }

    override fun onDestroy() {
        session?.run {
            player.release()
            release()
        }
        session = null
        super.onDestroy()
    }
}

/** Det appen pratar med för att spela. Håller koll på läget så UI:t kan visa det. */
class PlayerController(private val context: Context, private val prefs: Prefs, private val library: Library) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var controller: MediaController? = null
    private val pending = mutableListOf<(MediaController) -> Unit>()
    private var connecting = false

    var current by mutableStateOf<Episode?>(null)
        private set
    var isPlaying by mutableStateOf(false)
        private set
    var isBuffering by mutableStateOf(false)
        private set
    var position by mutableDoubleStateOf(0.0)
        private set
    var duration by mutableDoubleStateOf(0.0)
        private set
    var sleepEnd by mutableStateOf<Long?>(null)
        private set
    var sleepAtEpisodeEnd by mutableStateOf(false)
        private set
    var isScrubbing = false

    private var lastSaved = 0L
    private var lastTick = 0L

    init {
        prefs.getString("current")?.let { raw ->
            runCatching { Episode.fromJson(JSONObject(raw)) }.getOrNull()?.let {
                current = it
                position = if (library.isPlayed(it)) 0.0 else library.position(it)
                duration = it.duration ?: 0.0
            }
        }
        connect()
        scope.launch {
            while (isActive) {
                tick()
                delay(500)
            }
        }
    }

    private fun connect() {
        if (controller != null || connecting) return
        connecting = true
        val token = SessionToken(context, ComponentName(context, PlaybackService::class.java))
        val future = MediaController.Builder(context, token).buildAsync()
        future.addListener({
            connecting = false
            val c = runCatching { future.get() }.getOrNull() ?: return@addListener
            controller = c
            c.addListener(listener)
            c.setPlaybackSpeed(prefs.rate)
            isPlaying = c.isPlaying
            pending.toList().forEach { it(c) }
            pending.clear()
        }, ContextCompat.getMainExecutor(context))
    }

    private fun withController(block: (MediaController) -> Unit) {
        val c = controller
        if (c != null && c.isConnected) {
            block(c)
        } else {
            controller = null
            pending += block
            connect()
        }
    }

    private val listener = object : Player.Listener {
        override fun onIsPlayingChanged(playing: Boolean) {
            isPlaying = playing
            if (!playing) saveProgress()
        }

        override fun onPlaybackStateChanged(state: Int) {
            isBuffering = state == Player.STATE_BUFFERING
            if (state == Player.STATE_ENDED) finished()
            if (state == Player.STATE_READY) {
                val d = controller?.duration ?: C.TIME_UNSET
                if (d != C.TIME_UNSET && d > 0) duration = d / 1000.0
            }
        }

        override fun onPlayerError(error: PlaybackException) {
            isPlaying = false
            isBuffering = false
            WaveApp.toast("Avsnittet kunde inte spelas. Kontrollera anslutningen.")
        }
    }

    // MARK: Styrning

    fun play(e: Episode) {
        if (current?.id == e.id && (controller?.mediaItemCount ?: 0) > 0) {
            play()
            return
        }
        load(e, autoplay = true)
    }

    fun play() {
        val e = current ?: return
        withController { c ->
            if (c.mediaItemCount == 0 || c.currentMediaItem?.mediaId != e.id) {
                load(e, autoplay = true)
            } else {
                if (c.playbackState == Player.STATE_ENDED) c.seekTo(0)
                c.play()
            }
        }
    }

    fun pause() {
        withController { it.pause() }
        saveProgress()
    }

    fun toggle() = if (isPlaying) pause() else play()

    fun togglePlay(e: Episode) {
        if (current?.id == e.id && isPlaying) pause() else play(e)
    }

    fun skip(seconds: Int) {
        val target = (position + seconds).coerceIn(0.0, if (duration > 0) duration else Double.MAX_VALUE)
        seek(target)
    }

    fun seek(seconds: Double) {
        position = seconds
        current?.let { library.setProgress(seconds, it) }
        withController { c ->
            if (c.mediaItemCount == 0) {
                current?.let { load(it, autoplay = false, startAt = seconds) }
            } else {
                c.seekTo((seconds * 1000).toLong())
            }
        }
    }

    fun setRate(r: Float) {
        prefs.updateRate(r)
        withController { it.setPlaybackSpeed(r) }
    }

    fun setSleep(minutes: Int?) {
        sleepAtEpisodeEnd = false
        sleepEnd = minutes?.let { System.currentTimeMillis() + it * 60_000L }
    }

    fun setSleepAtEpisodeEnd() {
        sleepEnd = null
        sleepAtEpisodeEnd = true
    }

    fun stopAndClear() {
        saveProgress()
        withController { it.stop(); it.clearMediaItems() }
        current = null
        isPlaying = false
        position = 0.0
        duration = 0.0
        prefs.putString("current", null)
    }

    // MARK: Internt

    private fun load(e: Episode, autoplay: Boolean, startAt: Double? = null) {
        saveProgress()
        current = e
        library.dequeue(e)
        var start = startAt ?: if (library.isPlayed(e)) 0.0 else library.position(e)
        if (start < 1) {
            val intro = library.introSkip[e.podcastFeed] ?: 0
            if (intro > 0) start = intro.toDouble()
        }
        position = start
        duration = e.duration ?: 0.0
        library.addToHistory(e)
        prefs.putString("current", e.toJson().toString())

        val uri = library.localUri(e) ?: e.audioUrl
        val meta = MediaMetadata.Builder()
            .setTitle(e.title)
            .setArtist(e.podcastTitle)
            .setAlbumTitle(e.podcastTitle)
            .setArtworkUri(e.artworkUrl?.let { Uri.parse(it) })
            .build()
        val item = MediaItem.Builder().setMediaId(e.id).setUri(uri).setMediaMetadata(meta).build()

        withController { c ->
            c.setMediaItem(item, (start * 1000).toLong())
            c.setPlaybackSpeed(prefs.rate)
            c.prepare()
            if (autoplay) c.play()
        }
    }

    private fun tick() {
        val c = controller ?: return
        val e = current ?: return
        if (!c.isConnected || c.currentMediaItem?.mediaId != e.id) return
        val now = System.currentTimeMillis()
        if (c.isPlaying) {
            if (lastTick > 0) {
                val dt = (now - lastTick) / 1000.0
                if (dt in 0.0..3.0) library.addListened(dt)
            }
            lastTick = now
        } else {
            lastTick = 0
        }
        if (!isScrubbing) position = c.currentPosition / 1000.0
        val d = c.duration
        if (d != C.TIME_UNSET && d > 0) duration = d / 1000.0
        if (c.isPlaying && now - lastSaved > 5000) {
            lastSaved = now
            library.setProgress(position, e, persist = true)
        }
        val end = sleepEnd
        if (end != null && now >= end) {
            sleepEnd = null
            pause()
        }
    }

    private fun saveProgress() {
        val e = current ?: return
        if (position > 0) library.setProgress(position, e, persist = true)
    }

    private fun finished() {
        val e = current ?: return
        library.markFinished(e)
        if (prefs.deleteAfterPlay && library.isDownloaded(e)) library.deleteDownload(e)
        if (sleepAtEpisodeEnd) {
            sleepAtEpisodeEnd = false
            isPlaying = false
            return
        }
        val next = if (prefs.autoNext) library.popNext() else null
        if (next != null) {
            load(next, autoplay = true)
        } else {
            isPlaying = false
            position = 0.0
        }
    }
}
