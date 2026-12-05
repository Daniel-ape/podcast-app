package com.danielape.wave.ui

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PlaylistAdd
import androidx.compose.material.icons.rounded.PlaylistAddCheck
import androidx.compose.material.icons.rounded.Share
import androidx.compose.ui.draw.clip
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Categories
import com.danielape.wave.Podcast
import com.danielape.wave.WaveApp
import kotlinx.coroutines.launch

@Composable
fun PodcastScreen(initial: Podcast) {
    val lib = WaveApp.library
    val catalog = WaveApp.catalog
    val scope = rememberCoroutineScope()
    val p = lib.subscriptions.firstOrNull { it.feedUrl == initial.feedUrl }
        ?: catalog.podcasts.firstOrNull { it.feedUrl == initial.feedUrl } ?: initial
    var loading by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    var filter by rememberSaveable { mutableStateOf(0) }
    var query by rememberSaveable { mutableStateOf("") }
    var expanded by remember { mutableStateOf(false) }
    var menu by remember { mutableStateOf(false) }
    var confirmRemove by remember { mutableStateOf(false) }
    var introDialog by remember { mutableStateOf(false) }

    val episodes = lib.episodesByFeed[p.feedUrl] ?: emptyList()

    LaunchedEffect(p.feedUrl) {
        loading = episodes.isEmpty()
        failed = false
        val r = lib.refresh(p)
        loading = false
        failed = r == null && (lib.episodesByFeed[p.feedUrl]?.isEmpty() ?: true)
    }

    val shown = episodes.filter { e ->
        when (filter) {
            1 -> !lib.isPlayed(e)
            2 -> lib.isDownloaded(e)
            else -> true
        } && (query.isBlank() || e.title.contains(query.trim(), true))
    }

    Box(Modifier.fillMaxSize()) {
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 32.dp)) {
            item {
                Column(
                    Modifier
                        .fillMaxWidth()
                        .background(Brush.verticalGradient(listOf(W.accent.copy(alpha = 0.22f), W.bg))),
                ) {
                    BackBar {
                        Box {
                            SmallCircleIcon(Icons.Rounded.MoreVert, "Mer") { menu = true }
                            DropdownMenu(expanded = menu, onDismissRequest = { menu = false }, containerColor = W.card2) {
                                DropdownMenuItem(text = { Text("Markera alla som spelade") }, onClick = { menu = false; lib.markAll(p.feedUrl, true) })
                                DropdownMenuItem(text = { Text("Markera alla som ospelade") }, onClick = { menu = false; lib.markAll(p.feedUrl, false) })
                                DropdownMenuItem(text = { Text("Hoppa över intro…") }, onClick = { menu = false; introDialog = true })
                                if (catalog.isAdmin && catalog.contains(p.feedUrl)) {
                                    DropdownMenuItem(
                                        text = { Text("Ta bort från Audiva", color = W.accent) },
                                        onClick = { menu = false; confirmRemove = true },
                                    )
                                }
                            }
                        }
                    }
                    Column(
                        Modifier.fillMaxWidth().padding(horizontal = 24.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Artwork(p.artworkUrl, 200.dp, 20.dp)
                        Spacer(Modifier.height(16.dp))
                        Text(p.title, fontSize = 24.sp, fontWeight = FontWeight.Black, textAlign = TextAlign.Center)
                        val sub = listOfNotNull(p.author.takeIf { it.isNotBlank() }, Categories.name(p.category)).joinToString(" · ")
                        if (sub.isNotEmpty()) {
                            Spacer(Modifier.height(4.dp))
                            Text(sub, color = W.secondary, fontSize = 14.sp, textAlign = TextAlign.Center)
                        }
                        Spacer(Modifier.height(16.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                            FollowButton(p)
                            val newest = episodes.firstOrNull { !lib.isPlayed(it) } ?: episodes.firstOrNull()
                            if (newest != null) {
                                GhostButton("Spela senaste") { WaveApp.player.play(newest) }
                            }
                        }
                        val intro = lib.introSkip[p.feedUrl] ?: 0
                        if (intro > 0) {
                            Spacer(Modifier.height(8.dp))
                            Text("Hoppar över de första $intro sekunderna", color = W.secondary, fontSize = 12.sp)
                        }
                        p.summary?.let { s ->
                            Spacer(Modifier.height(16.dp))
                            Text(
                                s, color = Color.White.copy(alpha = 0.8f), fontSize = 14.sp,
                                maxLines = if (expanded) Int.MAX_VALUE else 3, overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.animateContentSize().clickable { expanded = !expanded },
                            )
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }
            }
            item {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp, vertical = 6.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    item { Pill("Alla", filter == 0) { filter = 0 } }
                    item { Pill("Ospelade", filter == 1) { filter = 1 } }
                    item { Pill("Nedladdade", filter == 2) { filter = 2 } }
                }
            }
            if (episodes.size > 8) {
                item { SearchField(query, "Sök avsnitt", Modifier.padding(horizontal = 20.dp, vertical = 6.dp)) { query = it } }
            }
            when {
                loading -> item {
                    Box(Modifier.fillMaxWidth().padding(40.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(color = W.accent)
                    }
                }
                failed -> item {
                    Column(Modifier.fillMaxWidth().padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("Kunde inte hämta avsnitten.", color = W.secondary)
                        Spacer(Modifier.height(12.dp))
                        AccentButton("Försök igen") {
                            scope.launch {
                                loading = true
                                failed = lib.refresh(p) == null
                                loading = false
                            }
                        }
                    }
                }
                shown.isEmpty() -> item {
                    Text("Inga avsnitt att visa.", color = W.secondary, modifier = Modifier.padding(20.dp))
                }
                else -> {
                    item {
                        Text(
                            "${shown.size} avsnitt", color = W.secondary, fontSize = 13.sp,
                            modifier = Modifier.padding(start = 20.dp, top = 8.dp, bottom = 2.dp),
                        )
                    }
                    items(shown.take(300), key = { it.id }) { e -> EpisodeRow(e, showPodcast = false) { Nav.push(Route.Ep(e)) } }
                }
            }
        }
    }

    if (confirmRemove) {
        AlertDialog(
            onDismissRequest = { confirmRemove = false },
            containerColor = W.card2,
            title = { Text("Ta bort podden?") },
            text = { Text("Podden försvinner för alla användare. Det går inte att ångra.") },
            confirmButton = {
                TextButton(onClick = {
                    confirmRemove = false
                    scope.launch {
                        try {
                            catalog.remove(p)
                            WaveApp.toast("Podden togs bort")
                            Nav.pop()
                        } catch (e: Exception) {
                            WaveApp.toast(e.message ?: "Kunde inte ta bort podden")
                        }
                    }
                }) { Text("Ta bort", color = W.accent) }
            },
            dismissButton = { TextButton(onClick = { confirmRemove = false }) { Text("Avbryt", color = Color.White) } },
        )
    }

    if (introDialog) {
        val options = listOf(0, 15, 30, 45, 60, 90, 120)
        AlertDialog(
            onDismissRequest = { introDialog = false },
            containerColor = W.card2,
            title = { Text("Hoppa över intro") },
            text = {
                Column {
                    options.forEach { s ->
                        val selected = (lib.introSkip[p.feedUrl] ?: 0) == s
                        Row(
                            Modifier.fillMaxWidth().clickable { lib.setIntroSkip(p.feedUrl, s); introDialog = false }.padding(vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(if (s == 0) "Av" else "$s sekunder", modifier = Modifier.weight(1f), fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal)
                            if (selected) Box(Modifier.size(8.dp).background(W.accent, androidx.compose.foundation.shape.CircleShape))
                        }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { introDialog = false }) { Text("Klar", color = W.accent) } },
        )
    }
}

@Composable
fun EpisodeScreen(e: com.danielape.wave.Episode) {
    val lib = WaveApp.library
    val player = WaveApp.player
    val context = androidx.compose.ui.platform.LocalContext.current
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 32.dp)) {
        item { BackBar() }
        item {
            Column(Modifier.fillMaxWidth().padding(horizontal = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Artwork(e.artworkUrl, 220.dp, 20.dp)
                Spacer(Modifier.height(18.dp))
                Text(
                    e.podcastTitle, color = W.accent, fontWeight = FontWeight.Bold, fontSize = 14.sp,
                    modifier = Modifier.clickable {
                        val pod = lib.subscriptions.firstOrNull { it.feedUrl == e.podcastFeed }
                            ?: WaveApp.catalog.podcasts.firstOrNull { it.feedUrl == e.podcastFeed }
                        if (pod != null) Nav.push(Route.Pod(pod))
                    },
                )
                Spacer(Modifier.height(6.dp))
                Text(e.title, fontSize = 22.sp, fontWeight = FontWeight.Black, textAlign = TextAlign.Center)
                Spacer(Modifier.height(6.dp))
                Text(episodeMeta(e), color = W.secondary, fontSize = 13.sp)
                Spacer(Modifier.height(20.dp))
                val isCurrent = player.current?.id == e.id
                val playing = isCurrent && player.isPlaying
                AccentButton(
                    when {
                        playing -> "Pausa"
                        isCurrent || lib.position(e) > 15 -> "Fortsätt lyssna"
                        else -> "Spela avsnitt"
                    },
                    modifier = Modifier.fillMaxWidth(),
                    icon = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                ) { player.togglePlay(e) }
                Spacer(Modifier.height(12.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    ActionChip(if (lib.inQueue(e)) Icons.Rounded.PlaylistAddCheck else Icons.Rounded.PlaylistAdd, if (lib.inQueue(e)) "I kön" else "Kö") {
                        if (lib.inQueue(e)) lib.dequeue(e) else { lib.enqueue(e); WaveApp.toast("Tillagd i kön") }
                    }
                    ActionChip(if (lib.isSaved(e)) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder, if (lib.isSaved(e)) "Sparad" else "Spara") {
                        lib.toggleSaved(e)
                    }
                    Column(
                        Modifier.weight(1f).clipRounded().background(W.card2).pressable {
                            if (lib.isDownloaded(e)) lib.deleteDownload(e) else lib.download(e)
                        }.padding(vertical = 10.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        DownloadIcon(e, Color.White)
                        Spacer(Modifier.height(4.dp))
                        Text(if (lib.isDownloaded(e)) "Nedladdat" else "Ladda ner", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                    }
                    ActionChip(Icons.Rounded.Share, "Dela") { share(context, e) }
                }
                Spacer(Modifier.height(24.dp))
                Text(
                    e.summary ?: "Ingen beskrivning.", color = Color.White.copy(alpha = 0.85f), fontSize = 15.sp, lineHeight = 22.sp,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}

private fun Modifier.clipRounded() = this.then(Modifier.clip(androidx.compose.foundation.shape.RoundedCornerShape(14.dp)))

@Composable
private fun androidx.compose.foundation.layout.RowScope.ActionChip(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, onClick: () -> Unit) {
    Column(
        Modifier.weight(1f).clipRounded().background(W.card2).pressable(haptic = true, onClick = onClick).padding(vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(icon, label, tint = Color.White)
        Spacer(Modifier.height(4.dp))
        Text(label, fontSize = 12.sp, fontWeight = FontWeight.Bold)
    }
}
