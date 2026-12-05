package com.danielape.wave.ui

import android.os.Build
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Replay
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.danielape.wave.WaveApp
import com.danielape.wave.clock
import kotlinx.coroutines.delay

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NowPlayingScreen() {
    val player = WaveApp.player
    val lib = WaveApp.library
    val prefs = WaveApp.prefs
    val e = player.current ?: return
    val context = LocalContext.current

    var scrub by remember { mutableFloatStateOf(-1f) }
    var showSpeed by remember { mutableStateOf(false) }
    var showSleep by remember { mutableStateOf(false) }
    var showQueue by remember { mutableStateOf(false) }

    // Uppdaterar nedräkningen för sovtimern
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(player.sleepEnd) {
        while (player.sleepEnd != null) {
            now = System.currentTimeMillis()
            delay(1000)
        }
    }

    val artScale by animateFloatAsState(if (player.isPlaying) 1f else 0.88f, label = "art")
    val dur = player.duration
    val shown = if (scrub >= 0) scrub.toDouble() else player.position

    Box(Modifier.fillMaxSize().background(W.bg).blockTouches()) {
        // Bakgrund: suddig omslagsbild
        if (e.artworkUrl != null) {
            AsyncImage(
                model = e.artworkUrl, contentDescription = null, contentScale = ContentScale.Crop,
                modifier = Modifier
                    .fillMaxSize()
                    .then(if (Build.VERSION.SDK_INT >= 31) Modifier.blur(60.dp) else Modifier)
                    .alpha(if (Build.VERSION.SDK_INT >= 31) 0.55f else 0.2f),
            )
        }
        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color(0x660B0B10), Color(0xEE0B0B10), W.bg))))

        Column(
            Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(horizontal = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(Modifier.fillMaxWidth().padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = { Nav.nowPlaying = false }) {
                    Icon(Icons.Rounded.KeyboardArrowDown, "Stäng", tint = Color.White, modifier = Modifier.size(32.dp))
                }
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("SPELAS FRÅN", fontSize = 10.sp, color = W.secondary, fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
                    Text(
                        e.podcastTitle, fontSize = 13.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.clickable {
                            val pod = lib.subscriptions.firstOrNull { it.feedUrl == e.podcastFeed }
                                ?: WaveApp.catalog.podcasts.firstOrNull { it.feedUrl == e.podcastFeed }
                            if (pod != null) { Nav.nowPlaying = false; Nav.push(Route.Pod(pod)) }
                        },
                    )
                }
                Spacer(Modifier.width(48.dp))
            }

            BoxWithConstraints(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                val side = minOf(maxWidth, maxHeight - 16.dp, 360.dp)
                Box(Modifier.graphicsLayer { scaleX = artScale; scaleY = artScale }) {
                    Artwork(e.artworkUrl, side, 22.dp)
                }
            }

            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(e.title, fontSize = 20.sp, fontWeight = FontWeight.Black, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    Text(e.podcastTitle, fontSize = 14.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                val saved = lib.isSaved(e)
                val heart by animateFloatAsState(if (saved) 1.15f else 1f, label = "heart")
                IconButton(onClick = { lib.toggleSaved(e) }) {
                    Icon(
                        if (saved) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                        if (saved) "Sparad" else "Spara",
                        tint = if (saved) W.accent else Color.White, modifier = Modifier.size(28.dp).scale(heart),
                    )
                }
            }

            Spacer(Modifier.height(10.dp))
            Slider(
                value = if (dur > 0) (shown / dur).toFloat().coerceIn(0f, 1f) else 0f,
                onValueChange = {
                    player.isScrubbing = true
                    scrub = (it * dur).toFloat()
                },
                onValueChangeFinished = {
                    if (scrub >= 0) player.seek(scrub.toDouble())
                    scrub = -1f
                    player.isScrubbing = false
                },
                enabled = dur > 0,
                colors = SliderDefaults.colors(
                    thumbColor = Color.White, activeTrackColor = W.accent, inactiveTrackColor = Color.White.copy(alpha = 0.18f),
                    disabledThumbColor = W.secondary, disabledInactiveTrackColor = Color.White.copy(alpha = 0.1f),
                ),
                modifier = Modifier.fillMaxWidth(),
            )
            Row(Modifier.fillMaxWidth()) {
                Text(clock(shown), fontSize = 12.sp, color = W.secondary, modifier = Modifier.weight(1f))
                Text(if (dur > 0) "-" + clock(maxOf(0.0, dur - shown)) else "--:--", fontSize = 12.sp, color = W.secondary)
            }

            Spacer(Modifier.height(12.dp))
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceEvenly,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                SkipButton(prefs.skipBack, back = true) { player.skip(-prefs.skipBack) }
                Box(
                    Modifier.size(82.dp).clip(CircleShape).background(Color.White).pressable(haptic = true) { player.toggle() },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        if (player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                        if (player.isPlaying) "Pausa" else "Spela",
                        tint = W.bg, modifier = Modifier.size(46.dp),
                    )
                    if (player.isBuffering) {
                        CircularProgressIndicator(Modifier.size(82.dp), color = W.accent, strokeWidth = 3.dp)
                    }
                }
                SkipButton(prefs.skipForward, back = false) { player.skip(prefs.skipForward) }
            }

            Spacer(Modifier.height(22.dp))
            Row(Modifier.fillMaxWidth().padding(bottom = 12.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                val rateLabel = (if (prefs.rate % 1f == 0f) prefs.rate.toInt().toString() else prefs.rate.toString()).replace('.', ',') + "×"
                BottomAction(label = "Hastighet", active = prefs.rate != 1f, onClick = { showSpeed = true }) {
                    if (prefs.rate != 1f) Text(rateLabel, fontWeight = FontWeight.Black, fontSize = 15.sp, color = W.accent)
                    else Icon(Icons.Rounded.Speed, null, tint = Color.White)
                }
                val sleepLabel = when {
                    player.sleepAtEpisodeEnd -> "Slut"
                    player.sleepEnd != null -> "${maxOf(1L, ((player.sleepEnd ?: 0L) - now + 59_999) / 60_000)} min"
                    else -> "Sovtimer"
                }
                BottomAction(label = sleepLabel, active = player.sleepEnd != null || player.sleepAtEpisodeEnd, onClick = { showSleep = true }) {
                    Icon(Icons.Rounded.Bedtime, null, tint = if (player.sleepEnd != null || player.sleepAtEpisodeEnd) W.accent else Color.White)
                }
                BottomAction(
                    label = if (lib.isDownloaded(e)) "Nedladdat" else "Ladda ner",
                    active = lib.isDownloaded(e),
                    onClick = { if (lib.isDownloaded(e)) lib.deleteDownload(e) else lib.download(e) },
                ) { DownloadIcon(e, Color.White) }
                BottomAction(label = "Dela", onClick = { share(context, e) }) {
                    Icon(Icons.Rounded.Share, null, tint = Color.White)
                }
                BottomAction(label = if (lib.queue.isEmpty()) "Kö" else "Kö ${lib.queue.size}", onClick = { showQueue = true }) {
                    Icon(Icons.Rounded.QueueMusic, null, tint = Color.White)
                }
            }
        }
    }

    if (showSpeed) {
        val rates = listOf(0.75f, 1f, 1.1f, 1.25f, 1.5f, 1.75f, 2f)
        OptionDialog(
            title = "Hastighet",
            options = rates.map { (if (it % 1f == 0f) it.toInt().toString() else it.toString()).replace('.', ',') + "×" },
            selected = rates.indexOf(prefs.rate),
            onPick = { player.setRate(rates[it]); showSpeed = false },
            onDismiss = { showSpeed = false },
        )
    }

    if (showSleep) {
        val mins = listOf(5, 10, 15, 30, 45, 60)
        val labels = listOf("Av") + mins.map { "$it minuter" } + "När avsnittet tar slut"
        val sel = when {
            player.sleepAtEpisodeEnd -> labels.size - 1
            player.sleepEnd == null -> 0
            else -> -1
        }
        OptionDialog(
            title = "Sovtimer",
            options = labels,
            selected = sel,
            onPick = { i ->
                when (i) {
                    0 -> player.setSleep(null)
                    labels.size - 1 -> player.setSleepAtEpisodeEnd()
                    else -> {
                        player.setSleep(mins[i - 1])
                        WaveApp.toast("Pausar om ${mins[i - 1]} minuter")
                    }
                }
                showSleep = false
            },
            onDismiss = { showSleep = false },
        )
    }

    if (showQueue) {
        ModalBottomSheet(onDismissRequest = { showQueue = false }, containerColor = W.card) {
            Text("Härnäst", fontWeight = FontWeight.Black, fontSize = 20.sp, modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp))
            val q = lib.queue.toList()
            if (q.isEmpty()) {
                Text(
                    "Kön är tom. Lägg till avsnitt via •••-menyn.", color = W.secondary,
                    modifier = Modifier.padding(20.dp).padding(bottom = 32.dp),
                )
            } else {
                LazyColumn(Modifier.fillMaxWidth().padding(bottom = 24.dp)) {
                    items(q, key = { it.id }) { qe ->
                        Row(
                            Modifier.fillMaxWidth().clickable { player.play(qe); showQueue = false }.padding(horizontal = 20.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Artwork(qe.artworkUrl, 46.dp)
                            Spacer(Modifier.width(12.dp))
                            Column(Modifier.weight(1f)) {
                                Text(qe.podcastTitle, fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(qe.title, fontWeight = FontWeight.Bold, fontSize = 14.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                            }
                            IconButton(onClick = { lib.dequeue(qe) }) { Icon(Icons.Rounded.Close, "Ta bort", tint = W.secondary) }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun SkipButton(seconds: Int, back: Boolean, onClick: () -> Unit) {
    Box(Modifier.size(64.dp).clip(CircleShape).pressable(haptic = true, onClick = onClick), contentAlignment = Alignment.Center) {
        Icon(
            Icons.Rounded.Replay, if (back) "Bakåt $seconds sekunder" else "Framåt $seconds sekunder",
            tint = Color.White,
            modifier = Modifier.size(46.dp).graphicsLayer { if (!back) scaleX = -1f },
        )
        Text("$seconds", fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.padding(top = 4.dp))
    }
}

@Composable
private fun BottomAction(label: String, active: Boolean = false, onClick: () -> Unit, icon: @Composable () -> Unit) {
    Column(
        Modifier.width(64.dp).clip(RoundedCornerShape(12.dp)).pressable(haptic = true, onClick = onClick).padding(vertical = 6.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.height(26.dp), contentAlignment = Alignment.Center) { icon() }
        Spacer(Modifier.height(4.dp))
        Text(label, fontSize = 11.sp, color = if (active) W.accent else W.secondary, maxLines = 1, textAlign = TextAlign.Center)
    }
}

@Composable
fun OptionDialog(title: String, options: List<String>, selected: Int, onPick: (Int) -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = W.card2,
        title = { Text(title) },
        text = {
            Column {
                options.forEachIndexed { i, label ->
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).clickable { onPick(i) }.padding(vertical = 12.dp, horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(label, modifier = Modifier.weight(1f), fontWeight = if (i == selected) FontWeight.Bold else FontWeight.Normal, color = if (i == selected) W.accent else Color.White)
                        if (i == selected) Box(Modifier.size(8.dp).clip(CircleShape).background(W.accent))
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Stäng", color = W.accent) } },
    )
}
