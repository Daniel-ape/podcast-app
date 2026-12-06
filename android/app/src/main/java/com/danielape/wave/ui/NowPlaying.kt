package com.danielape.wave.ui

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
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
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Forward30
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Replay
import androidx.compose.material.icons.rounded.IosShare
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.WaveApp
import com.danielape.wave.clock
import kotlinx.coroutines.delay
import kotlin.math.roundToInt

private fun rateText(r: Float) = (if (r % 1f == 0f) r.toInt().toString() else r.toString()).replace('.', ',') + "×"

/** Spelaren i helskärm, likadan som på iPhone. Dra nedåt för att stänga. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NowPlayingScreen() {
    val player = WaveApp.player
    val lib = WaveApp.library
    val prefs = WaveApp.prefs
    val e = player.current ?: return
    val context = LocalContext.current
    val density = LocalDensity.current

    var scrub by remember { mutableFloatStateOf(-1f) }
    var showSpeed by remember { mutableStateOf(false) }
    var showSleep by remember { mutableStateOf(false) }
    var showQueue by remember { mutableStateOf(false) }
    var dragY by remember { mutableFloatStateOf(0f) }

    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(player.sleepEnd) {
        while (player.sleepEnd != null) { now = System.currentTimeMillis(); delay(1000) }
    }

    val artScale by animateFloatAsState(if (player.isPlaying) 1f else 0.88f, spring(dampingRatio = 0.72f, stiffness = 300f), label = "art")
    val dur = player.duration
    val shown = if (scrub >= 0) scrub.toDouble() else player.position
    val total = maxOf(dur, shown, 1.0)

    Box(
        Modifier.fillMaxSize()
            .offset { IntOffset(0, dragY.roundToInt()) }
            .background(Color(0xFF14121C))
            .blockTouches()
            .pointerInput(Unit) {
                detectDragGestures(
                    onDragEnd = {
                        if (dragY > with(density) { 140.dp.toPx() }) { Nav.nowPlaying = false }
                        dragY = 0f
                    },
                    onDragCancel = { dragY = 0f },
                ) { change, amount ->
                    if (amount.y > 0 || dragY > 0) { dragY = (dragY + amount.y).coerceAtLeast(0f); change.consume() }
                }
            },
    ) {
        BlurredArtwork(e.artworkUrl, Modifier.fillMaxSize(), dim = 0.55f)

        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding(), horizontalAlignment = Alignment.CenterHorizontally) {
            // Översta raden
            Row(Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                SmallCircleIcon(Icons.Rounded.KeyboardArrowDown, "Stäng spelaren", size = 44, background = Color.White.copy(alpha = 0.12f)) { Nav.nowPlaying = false }
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("SPELAS FRÅN", fontSize = 11.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, color = Color.White.copy(alpha = 0.7f))
                    Text(e.podcastTitle, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.clickable {
                            val pod = lib.subscriptions.firstOrNull { it.feedUrl == e.podcastFeed }
                                ?: WaveApp.catalog.podcasts.firstOrNull { it.feedUrl == e.podcastFeed }
                            if (pod != null) { Nav.nowPlaying = false; Nav.push(Route.Pod(pod)) }
                        })
                }
                Box(Modifier.size(44.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.12f)), contentAlignment = Alignment.Center) {
                    EpisodeMenu(e, color = Color.White)
                }
            }

            // Omslaget fyller ytan ovanför kontrollerna
            BoxWithConstraints(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                val side = minOf(maxWidth - 52.dp, maxHeight - 20.dp, 360.dp)
                Box(Modifier.graphicsLayer { scaleX = artScale; scaleY = artScale }) { Artwork(e.artworkUrl, side, 14.dp) }
            }

            Column(Modifier.padding(horizontal = 26.dp).padding(bottom = 14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    val saved = lib.isSaved(e)
                    val heart by animateFloatAsState(if (saved) 1.15f else 1f, label = "heart")
                    IconButton(onClick = { lib.toggleSaved(e) }) {
                        Icon(if (saved) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder, if (saved) "Sparad" else "Spara",
                            tint = if (saved) W.accent else Color.White, modifier = Modifier.scale(heart))
                    }
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(e.title, fontSize = 20.sp, fontWeight = FontWeight.ExtraBold, maxLines = 2, overflow = TextOverflow.Ellipsis,
                            textAlign = TextAlign.Center, lineHeight = 24.sp)
                        Text(e.podcastTitle, fontSize = 15.sp, color = Color.White.copy(alpha = 0.7f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    Spacer(Modifier.width(48.dp))
                }
                Spacer(Modifier.height(14.dp))
                Scrubber(
                    value = minOf(shown, total), total = total,
                    onChanged = { v -> player.isScrubbing = true; scrub = v.toFloat() },
                    onEnded = { v -> scrub = -1f; player.seek(v); player.isScrubbing = false },
                )
                Row(Modifier.fillMaxWidth()) {
                    Text(clock(shown), fontSize = 12.sp, color = Color.White.copy(alpha = 0.7f), modifier = Modifier.weight(1f))
                    Text("-" + clock(maxOf(0.0, dur - shown)), fontSize = 12.sp, color = Color.White.copy(alpha = 0.7f))
                }
                Row(Modifier.fillMaxWidth().padding(top = 16.dp), horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
                    SkipButton(prefs.skipBack, back = true) { player.skip(-prefs.skipBack) }
                    Box(
                        Modifier.size(76.dp).clip(CircleShape).background(Color.White).pressable(haptic = true) { player.toggle() },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(if (player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, if (player.isPlaying) "Pausa" else "Spela",
                            tint = W.bg, modifier = Modifier.size(40.dp))
                    }
                    SkipButton(prefs.skipForward, back = false) { player.skip(prefs.skipForward) }
                }
            }

            // Nedersta raden
            Row(Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 8.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                BottomItem("Hastighet", onClick = { showSpeed = true }) {
                    Text(rateText(prefs.rate), fontWeight = FontWeight.ExtraBold, fontSize = 15.sp)
                }
                val sleepActive = player.sleepEnd != null || player.sleepAtEpisodeEnd
                BottomItem("Sovtimer", active = sleepActive, onClick = { showSleep = true }) {
                    val end = player.sleepEnd
                    when {
                        player.sleepAtEpisodeEnd -> Text("Slut", fontWeight = FontWeight.ExtraBold, fontSize = 14.sp, color = W.accent)
                        end != null -> Text("${maxOf(1L, (end - now + 59_999) / 60_000)}m", fontWeight = FontWeight.ExtraBold, fontSize = 14.sp, color = W.accent)
                        else -> Icon(Icons.Rounded.Bedtime, null, tint = Color.White, modifier = Modifier.size(22.dp))
                    }
                }
                BottomItem(if (lib.isDownloaded(e)) "Nedladdad" else "Ladda ner", active = lib.isDownloaded(e),
                    onClick = { if (lib.isDownloaded(e)) lib.deleteDownload(e) else lib.download(e) }) {
                    DownloadIcon(e, Color.White)
                }
                BottomItem("Dela", onClick = { share(context, e) }) {
                    Icon(Icons.Rounded.IosShare, null, tint = Color.White, modifier = Modifier.size(22.dp))
                }
                BottomItem("Kö", onClick = { showQueue = true }) {
                    if (lib.queue.isEmpty()) Icon(Icons.AutoMirrored.Rounded.FormatListBulleted, null, tint = Color.White, modifier = Modifier.size(22.dp))
                    else Text("${lib.queue.size}", fontWeight = FontWeight.ExtraBold, fontSize = 15.sp)
                }
            }
        }
    }

    if (showSpeed) {
        val rates = listOf(1f, 1.2f, 1.5f, 1.75f, 2f, 0.8f)
        OptionDialog("Hastighet", rates.map(::rateText), rates.indexOf(prefs.rate),
            onPick = { player.setRate(rates[it]); showSpeed = false }, onDismiss = { showSpeed = false })
    }
    if (showSleep) {
        val mins = listOf(15, 30, 60)
        val labels = listOf("Av") + mins.map { "$it min" } + "När avsnittet tar slut"
        val sel = when { player.sleepAtEpisodeEnd -> labels.size - 1; player.sleepEnd == null -> 0; else -> -1 }
        OptionDialog("Sovtimer", labels, sel, onPick = { i ->
            when (i) {
                0 -> player.setSleep(null)
                labels.size - 1 -> player.setSleepAtEpisodeEnd()
                else -> player.setSleep(mins[i - 1])
            }
            showSleep = false
        }, onDismiss = { showSleep = false })
    }
    if (showQueue) {
        ModalBottomSheet(onDismissRequest = { showQueue = false }, containerColor = W.card) {
            Text("Härnäst", fontWeight = FontWeight.Bold, fontSize = 20.sp, modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp))
            val q = lib.queue.toList()
            if (q.isEmpty()) {
                Text("Kön är tom. Lägg till avsnitt via •••-menyn.", color = W.secondary, modifier = Modifier.padding(20.dp).padding(bottom = 32.dp))
            } else {
                LazyColumn(Modifier.fillMaxWidth().padding(bottom = 24.dp)) {
                    items(q, key = { it.id }) { qe ->
                        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                            CompactEpisodeRow(qe, Modifier.weight(1f).clickable { player.play(qe); showQueue = false })
                            IconButton(onClick = { lib.dequeue(qe) }) { Icon(Icons.Rounded.Close, "Ta bort", tint = W.secondary) }
                        }
                    }
                }
            }
        }
    }
}

/** Tidslinje: dra eller tryck för att hoppa */
@Composable
private fun Scrubber(value: Double, total: Double, onChanged: (Double) -> Unit, onEnded: (Double) -> Unit) {
    var dragging by remember { mutableStateOf(false) }
    var last by remember { mutableFloatStateOf(0f) }
    val h by animateDpAsState(if (dragging) 10.dp else 6.dp, label = "bar")
    BoxWithConstraints(
        Modifier.fillMaxWidth().height(30.dp)
            .pointerInput(total) {
                detectTapGestures { o -> onEnded((o.x / size.width).coerceIn(0f, 1f) * total) }
            }
            .pointerInput(total) {
                detectDragGestures(
                    onDragStart = { o -> dragging = true; last = (o.x / size.width).coerceIn(0f, 1f); onChanged(last * total) },
                    onDragEnd = { dragging = false; onEnded(last * total) },
                    onDragCancel = { dragging = false; onEnded(last * total) },
                ) { change, _ ->
                    change.consume()
                    last = (change.position.x / size.width).coerceIn(0f, 1f)
                    onChanged(last * total)
                }
            },
        contentAlignment = Alignment.CenterStart,
    ) {
        val f = if (total > 0) (value / total).toFloat().coerceIn(0f, 1f) else 0f
        Box(Modifier.fillMaxWidth().height(h).clip(CircleShape).background(Color.White.copy(alpha = 0.22f)))
        Box(Modifier.width(maxOf(h, maxWidth * f)).height(h).clip(CircleShape).background(Color.White))
    }
}

@Composable
private fun SkipButton(seconds: Int, back: Boolean, onClick: () -> Unit) {
    Box(Modifier.size(56.dp).clip(CircleShape).pressable(haptic = true, onClick = onClick), contentAlignment = Alignment.Center) {
        Icon(Icons.Rounded.Replay, if (back) "Bakåt $seconds sekunder" else "Framåt $seconds sekunder", tint = Color.White,
            modifier = Modifier.size(40.dp).graphicsLayer { if (!back) scaleX = -1f })
        Text("$seconds", fontSize = 10.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.padding(top = 3.dp))
    }
}

@Composable
private fun BottomItem(title: String, active: Boolean = false, onClick: () -> Unit, value: @Composable () -> Unit) {
    Column(Modifier.width(60.dp).pressable(haptic = true, onClick = onClick), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            Modifier.size(46.dp).clip(CircleShape).background(if (active) W.accent.copy(alpha = 0.25f) else Color.White.copy(alpha = 0.1f)),
            contentAlignment = Alignment.Center,
        ) { value() }
        Spacer(Modifier.height(5.dp))
        Text(title, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = if (active) W.accent else Color.White.copy(alpha = 0.75f), maxLines = 1)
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
                        Text(label, modifier = Modifier.weight(1f), fontWeight = if (i == selected) FontWeight.Bold else FontWeight.Normal,
                            color = if (i == selected) W.accent else Color.White)
                        if (i == selected) Box(Modifier.size(8.dp).clip(CircleShape).background(W.accent))
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Stäng", color = W.accent) } },
    )
}
