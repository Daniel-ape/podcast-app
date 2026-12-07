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
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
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
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Categories
import com.danielape.wave.Episode
import com.danielape.wave.Podcast
import com.danielape.wave.WaveApp
import com.danielape.wave.episodeLabel
import com.danielape.wave.shortDuration
import kotlinx.coroutines.launch

/** Rubrikdel med suddigt omslag bakom, som på iPhone */
@Composable
private fun BlurHeader(artwork: String?, content: @Composable () -> Unit) {
    Box(Modifier.fillMaxWidth()) {
        BlurredArtwork(artwork, Modifier.matchParentSize(), dim = 0.5f)
        Box(Modifier.matchParentSize().background(Brush.verticalGradient(0.45f to Color.Transparent, 1f to W.bg)))
        Column(
            Modifier.fillMaxWidth().statusBarsPadding().padding(start = 20.dp, end = 20.dp, top = 52.dp, bottom = 18.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) { content() }
    }
}

@Composable
private fun TopButtons(menu: @Composable () -> Unit) {
    Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 12.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
        SmallCircleIcon(Icons.AutoMirrored.Rounded.ArrowBack, "Tillbaka", background = Color.Black.copy(alpha = 0.35f)) { Nav.pop() }
        Spacer(Modifier.weight(1f))
        menu()
    }
}

@Composable
fun PodcastScreen(initial: Podcast) {
    val lib = WaveApp.library
    val catalog = WaveApp.catalog
    val player = WaveApp.player
    val scope = rememberCoroutineScope()
    val p = lib.subscriptions.firstOrNull { it.feedUrl == initial.feedUrl }
        ?: catalog.all.firstOrNull { it.feedUrl == initial.feedUrl } ?: initial
    var loading by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    // Ljudböcker visas från början (kapitel 1 först), poddar nyast först
    val isBook = p.isAudiobook || initial.isAudiobook
    var oldestFirst by rememberSaveable { mutableStateOf(isBook) }
    var onlyUnplayed by rememberSaveable { mutableStateOf(false) }
    var query by rememberSaveable { mutableStateOf("") }
    var shown by remember { mutableIntStateOf(40) }
    var expanded by remember { mutableStateOf(false) }
    var menu by remember { mutableStateOf(false) }
    var confirmRemove by remember { mutableStateOf(false) }
    var introDialog by remember { mutableStateOf(false) }

    val episodes = lib.episodesByFeed[p.feedUrl] ?: emptyList()

    LaunchedEffect(p.feedUrl) {
        loading = episodes.isEmpty()
        val r = lib.refresh(p)
        loading = false
        failed = r == null && (lib.episodesByFeed[p.feedUrl]?.isEmpty() ?: true)
    }

    val q = query.trim().lowercase()
    val listed = (if (oldestFirst) episodes.reversed() else episodes)
        .filter { !onlyUnplayed || !lib.isPlayed(it) }
        .filter { q.isEmpty() || it.title.lowercase().contains(q) || (it.summary ?: "").lowercase().contains(q) }

    Box(Modifier.fillMaxSize().background(W.bg)) {
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp + LocalDockHeight.current)) {
            item {
                BlurHeader(p.artworkUrl) {
                    Artwork(p.artworkUrl, 200.dp, 14.dp)
                    Spacer(Modifier.height(12.dp))
                    Text(p.title, fontSize = 22.sp, fontWeight = FontWeight.ExtraBold, textAlign = TextAlign.Center)
                    val sub = listOfNotNull(p.author.takeIf { it.isNotBlank() }, Categories.name(p.category)).joinToString(" · ")
                    if (sub.isNotEmpty()) Text(sub, color = W.secondary, fontSize = 15.sp, textAlign = TextAlign.Center, modifier = Modifier.padding(top = 3.dp))
                    Spacer(Modifier.height(12.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        if (episodes.isNotEmpty()) {
                            Row(
                                Modifier.height(44.dp).clip(CircleShape).background(W.accent)
                                    .pressable(haptic = true) { (episodes.firstOrNull { !lib.isPlayed(it) } ?: episodes.first()).let { player.play(it) } }
                                    .padding(horizontal = 18.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(Icons.Rounded.PlayArrow, null, tint = W.onAccent, modifier = Modifier.size(18.dp))
                                Spacer(Modifier.width(6.dp))
                                Text("Spela senaste", color = W.onAccent, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                            }
                        }
                        FollowButton(p)
                    }
                }
            }
            p.summary?.let { s ->
                item {
                    Text(
                        s, color = Color.White.copy(alpha = 0.8f), fontSize = 15.sp, lineHeight = 21.sp,
                        maxLines = if (expanded) Int.MAX_VALUE else 3, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp).animateContentSize().clickable { expanded = !expanded },
                    )
                }
            }
            when {
                episodes.isEmpty() && loading -> item {
                    Box(Modifier.fillMaxWidth().padding(40.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = W.accent) }
                }
                episodes.isEmpty() && failed -> item {
                    Column(Modifier.fillMaxWidth().padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("Kunde inte ladda avsnitten.", color = W.secondary)
                        Spacer(Modifier.height(12.dp))
                        AccentButton("Försök igen") {
                            scope.launch { loading = true; failed = lib.refresh(p) == null; loading = false }
                        }
                    }
                }
                episodes.isNotEmpty() -> {
                    item { SectionHeader("${episodes.size} ${if (isBook) "kapitel" else "avsnitt"}") }
                    item { SearchField(query, if (isBook) "Sök bland kapitlen" else "Sök bland avsnitten", Modifier.padding(start = 16.dp, end = 16.dp, bottom = 10.dp), height = 44) { query = it } }
                    lib.introSkip[p.feedUrl]?.let { intro ->
                        item { Text("Hoppar över de första $intro sekunderna", color = W.accent, fontSize = 12.sp, modifier = Modifier.padding(start = 16.dp, bottom = 6.dp)) }
                    }
                    item {
                        LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(bottom = 6.dp)) {
                            item { Pill(if (isBook) "Senaste först" else "Nyast först", !oldestFirst) { oldestFirst = false } }
                            item { Pill(if (isBook) "Från början" else "Äldst först", oldestFirst) { oldestFirst = true } }
                            item { Pill("Ospelade", onlyUnplayed) { onlyUnplayed = !onlyUnplayed } }
                        }
                    }
                    if (listed.isEmpty()) {
                        item { Text(if (q.isEmpty()) "Inga ospelade avsnitt." else "Inga avsnitt matchar sökningen.", color = W.secondary, modifier = Modifier.padding(24.dp)) }
                    }
                    items(listed.take(shown), key = { it.id }) { e -> EpisodeRow(e, showArtwork = false) { Nav.push(Route.Ep(e)) } }
                    if (listed.size > shown) {
                        item {
                            Box(Modifier.fillMaxWidth().padding(vertical = 16.dp), contentAlignment = Alignment.Center) {
                                GhostButton("Visa fler") { shown += 40 }
                            }
                        }
                    }
                }
            }
        }

        TopButtons {
            Box {
                SmallCircleIcon(Icons.Rounded.MoreHoriz, "Mer", background = Color.Black.copy(alpha = 0.35f)) { menu = true }
                DropdownMenu(expanded = menu, onDismissRequest = { menu = false }, containerColor = W.card2) {
                    DropdownMenuItem(text = { Text("Markera alla som spelade") }, onClick = { menu = false; lib.markAll(p.feedUrl, true) })
                    DropdownMenuItem(text = { Text("Markera alla som ospelade") }, onClick = { menu = false; lib.markAll(p.feedUrl, false) })
                    DropdownMenuItem(text = { Text("Hoppa över intro…") }, onClick = { menu = false; introDialog = true })
                    if (catalog.isAdmin && catalog.contains(p.feedUrl)) {
                        DropdownMenuItem(text = { Text("Ta bort från Athena", color = Color(0xFFFF6B6B)) }, onClick = { menu = false; confirmRemove = true })
                    }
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
                        try { catalog.remove(p); WaveApp.toast("Podden togs bort"); Nav.pop() } catch (e: Exception) { WaveApp.toast(e.message ?: "Kunde inte ta bort podden") }
                    }
                }) { Text("Ta bort", color = Color(0xFFFF6B6B)) }
            },
            dismissButton = { TextButton(onClick = { confirmRemove = false }) { Text("Avbryt", color = Color.White) } },
        )
    }

    if (introDialog) {
        val opts = listOf(0, 15, 30, 45, 60, 90, 120)
        OptionDialog(
            title = "Hoppa över intro",
            options = opts.map { if (it == 0) "Av" else "$it sekunder" },
            selected = opts.indexOf(lib.introSkip[p.feedUrl] ?: 0),
            onPick = { lib.setIntroSkip(p.feedUrl, opts[it]); introDialog = false },
            onDismiss = { introDialog = false },
        )
    }
}

@Composable
fun EpisodeScreen(e: Episode) {
    val lib = WaveApp.library
    val player = WaveApp.player
    val playing = player.current?.id == e.id && player.isPlaying
    Box(Modifier.fillMaxSize().background(W.bg)) {
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp + LocalDockHeight.current)) {
            item {
                BlurHeader(e.artworkUrl) {
                    Artwork(e.artworkUrl, 170.dp, 12.dp)
                    Spacer(Modifier.height(10.dp))
                    Text(
                        e.podcastTitle, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.8f),
                        modifier = Modifier.clickable {
                            val pod = lib.subscriptions.firstOrNull { it.feedUrl == e.podcastFeed }
                                ?: WaveApp.catalog.all.firstOrNull { it.feedUrl == e.podcastFeed }
                            if (pod != null) Nav.push(Route.Pod(pod))
                        },
                    )
                    Spacer(Modifier.height(10.dp))
                    Text(e.title, fontSize = 22.sp, fontWeight = FontWeight.ExtraBold, textAlign = TextAlign.Center, lineHeight = 27.sp)
                    Spacer(Modifier.height(10.dp))
                    Text(listOf(episodeLabel(e.pubDate), e.duration?.let { shortDuration(it) } ?: "").filter { it.isNotEmpty() }.joinToString(" · "),
                        fontSize = 13.sp, color = W.secondary)
                    Spacer(Modifier.height(16.dp))
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Row(
                            Modifier.height(50.dp).width(190.dp).clip(CircleShape).background(W.accent)
                                .pressable(haptic = true) { if (player.current?.id == e.id) player.toggle() else player.play(e) },
                            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, null, tint = W.onAccent)
                            Spacer(Modifier.width(6.dp))
                            Text(if (playing) "Pausa" else if (lib.position(e) > 10) "Fortsätt" else "Spela",
                                color = W.onAccent, fontWeight = FontWeight.Bold, fontSize = 17.sp)
                        }
                        Box(Modifier.clip(CircleShape).background(W.card2)) { EpisodeMenu(e, color = Color.White) }
                    }
                }
            }
            item {
                Text(
                    e.summary ?: "Ingen beskrivning.", color = Color(0xFFCCCCCC), fontSize = 16.sp, lineHeight = 23.sp,
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp),
                )
            }
        }
        TopButtons {}
    }
}
