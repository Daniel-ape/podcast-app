package com.danielape.wave.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.height

import androidx.compose.foundation.shape.RoundedCornerShape

import androidx.compose.material.icons.rounded.Headphones


import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DownloadForOffline
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.FormatListBulleted
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Podcast
import com.danielape.wave.WaveApp

object LibraryState {
    var segment by androidx.compose.runtime.mutableIntStateOf(0)
}

@Composable
fun LibraryScreen() {
    val lib = WaveApp.library

    LazyColumn(Modifier.fillMaxSize().screenBackground().statusBarsPadding(), contentPadding = PaddingValues(bottom = 24.dp + LocalDockHeight.current)) {
        item {
            ScreenHeader("Bibliotek") {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    if (WaveApp.catalog.isAdmin) SmallCircleIcon(Icons.Rounded.VerifiedUser, "Adminpanel", size = 36) { Nav.push(Route.Admin) }
                    SettingsGear()
                }
            }
        }
        // Som i Apple Podcasts: en lista med genvägar, sedan poddarna man följer
        item {
            Column(Modifier.padding(start = 16.dp, end = 16.dp, top = 8.dp)) {
                MenuRow(Icons.Rounded.FormatListBulleted, "Kö", lib.queue.size) { Nav.push(Route.LibPage(1)) }
                MenuRow(Icons.Rounded.FavoriteBorder, "Sparade", lib.saved.size) { Nav.push(Route.LibPage(2)) }
                MenuRow(Icons.Rounded.DownloadForOffline, "Nedladdat", lib.downloads.size) { Nav.push(Route.Downloads) }
                MenuRow(Icons.Rounded.History, "Historik", null, last = true) { Nav.push(Route.LibPage(3)) }
            }
        }
        item { SectionHeader("Poddar") }
        val subs = lib.subscriptions.toList()
        if (subs.isEmpty()) {
            item {
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp).clip(RoundedCornerShape(16.dp)).background(W.card).padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(Modifier.size(44.dp).clip(RoundedCornerShape(12.dp)).background(W.accent.copy(alpha = 0.14f)), contentAlignment = Alignment.Center) {
                        Icon(Icons.Rounded.Headphones, null, tint = W.accent, modifier = Modifier.size(22.dp))
                    }
                    Spacer(Modifier.width(14.dp))
                    Column {
                        Text("Du följer inga poddar än", fontWeight = FontWeight.SemiBold, fontSize = 15.sp)
                        Text("Tryck på Följ på en podd under Podcast så hamnar den här.", color = W.secondary, fontSize = 13.sp)
                    }
                }
            }
        } else {
            items(subs.chunked(2), key = { "p" + it.first().feedUrl }) { row ->
                Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 9.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    row.forEach { p -> LibraryTile(p, Modifier.weight(1f)) }
                    if (row.size == 1) Spacer(Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
private fun MenuRow(icon: androidx.compose.ui.graphics.vector.ImageVector, title: String, count: Int?, last: Boolean = false, onClick: () -> Unit) {
    Column(Modifier.fillMaxWidth().appear().clickable(onClick = onClick)) {
        Row(Modifier.fillMaxWidth().height(50.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, null, tint = W.accent, modifier = Modifier.size(22.dp))
            Spacer(Modifier.width(14.dp))
            Text(title, fontSize = 17.sp, modifier = Modifier.weight(1f))
            if (count != null && count > 0) Text("$count", color = W.secondary, fontSize = 15.sp)
            Icon(Icons.Rounded.ChevronRight, null, tint = Color.White.copy(alpha = 0.3f))
        }
        if (!last) Box(Modifier.padding(start = 36.dp).fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.08f)))
    }
}

/** Podd i bibliotekets rutnät: omslag, namn och hur många nya avsnitt */
@Composable
private fun LibraryTile(p: Podcast, modifier: Modifier) {
    val n = WaveApp.library.newCount(p.feedUrl)
    Column(modifier.appear().pressable { Nav.push(Route.Pod(p)) }) {
        androidx.compose.foundation.layout.BoxWithConstraints(Modifier.fillMaxWidth()) {
            Artwork(p.artworkUrl, maxWidth, 12.dp)
        }
        Text(p.title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(top = 8.dp))
        Text(if (n > 0) "$n ny${if (n > 1) "a" else ""} avsnitt" else p.author, fontSize = 12.sp,
            color = if (n > 0) W.accent else W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** Undersida i Biblioteket: 1 = kö, 2 = sparade, 3 = historik */
@Composable
fun LibraryPage(kind: Int) {
    val lib = WaveApp.library
    LazyColumn(Modifier.fillMaxSize().screenBackground(), contentPadding = PaddingValues(bottom = 120.dp + LocalDockHeight.current)) {
        item {
            BackBar {
                if (kind == 3 && lib.history.isNotEmpty()) {
                    Text("Rensa", color = W.accent, fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.clip(CircleShape).clickable { lib.clearHistoryList() }.padding(horizontal = 12.dp, vertical = 8.dp))
                }
            }
        }
        item {
            Text(when (kind) { 1 -> "Kö"; 2 -> "Sparade"; else -> "Historik" }, fontSize = 28.sp, fontWeight = FontWeight.Black,
                modifier = Modifier.padding(horizontal = 16.dp))
        }
        when (kind) {
            1 -> queue()
            2 -> {
                val saved = lib.saved.toList()
                if (saved.isEmpty()) {
                    item { EmptyState(Icons.Rounded.FavoriteBorder, "Inga sparade avsnitt", "Tryck på hjärtat i spelaren eller välj ”Spara avsnitt” i •••-menyn.") }
                } else {
                    items(saved, key = { "s" + it.id }) { e -> EpisodeRow(e) { playAndOpen(e) } }
                }
            }
            else -> {
                val hist = lib.history.toList()
                if (hist.isEmpty()) {
                    item { EmptyState(Icons.Rounded.History, "Ingen historik än", "Avsnitt du lyssnar på hamnar här.") }
                } else {
                    items(hist, key = { "h" + it.id }) { e -> EpisodeRow(e) { playAndOpen(e) } }
                }
            }
        }
    }
}

@Composable
private fun PodcastListRow(p: Podcast) {
    val lib = WaveApp.library
    val n = lib.newCount(p.feedUrl)
    val count = lib.episodesByFeed[p.feedUrl]?.size ?: 0
    Row(
        Modifier.fillMaxWidth().clickable { Nav.push(Route.Pod(p)) }.padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Artwork(p.artworkUrl, 68.dp, 10.dp)
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(p.title, fontWeight = FontWeight.Bold, fontSize = 17.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            val sub = listOfNotNull(p.author.takeIf { it.isNotBlank() }, if (count > 0) "$count avsnitt" else null).joinToString(" · ")
            if (sub.isNotEmpty()) Text(sub, color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (n > 0) {
            Text(
                "$n ny${if (n > 1) "a" else ""}", fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = W.accent,
                modifier = Modifier.clip(CircleShape).background(W.accent.copy(alpha = 0.16f)).padding(horizontal = 9.dp, vertical = 4.dp),
            )
            Spacer(Modifier.width(6.dp))
        }
        Icon(Icons.Rounded.ChevronRight, null, tint = Color.White.copy(alpha = 0.3f))
    }
}

private fun LazyListScope.queue() {
    val lib = WaveApp.library
    val player = WaveApp.player
    player.current?.let { cur ->
        item { QueueLabel("Spelas nu") }
        item {
            Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                CompactEpisodeRow(cur, Modifier.weight(1f))
                if (player.isPlaying) Icon(Icons.Rounded.GraphicEq, "Spelas", tint = W.accent)
            }
        }
    }
    item { QueueLabel("Härnäst") }
    val q = lib.queue.toList()
    if (q.isEmpty()) {
        item { EmptyState(Icons.Rounded.FormatListBulleted, "Kön är tom", "Tryck på ••• vid ett avsnitt och välj ”Spela härnäst”.") }
        return
    }
    itemsIndexed(q, key = { _, e -> "q" + e.id }) { i, e ->
        Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 8.dp, top = 4.dp, bottom = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            CompactEpisodeRow(e, Modifier.weight(1f).clickable { player.play(e) })
            if (i > 0) {
                Box(Modifier.size(40.dp).clip(CircleShape).clickable { lib.moveQueue(i, i - 1) }, contentAlignment = Alignment.Center) {
                    Icon(Icons.Rounded.ArrowUpward, "Flytta upp", tint = W.secondary, modifier = Modifier.size(20.dp))
                }
            }
            Box(Modifier.size(40.dp).clip(CircleShape).clickable { lib.dequeue(e) }, contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Close, "Ta bort", tint = W.secondary, modifier = Modifier.size(20.dp))
            }
        }
    }
}

@Composable
private fun QueueLabel(text: String) {
    Text(text, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = W.secondary,
        modifier = Modifier.padding(start = 16.dp, top = 18.dp, bottom = 4.dp))
}

@Composable
fun DownloadsScreen() {
    val lib = WaveApp.library
    val list = lib.downloads.toList()
    LazyColumn(Modifier.fillMaxSize().screenBackground(), contentPadding = PaddingValues(bottom = 24.dp + LocalDockHeight.current)) {
        item { BackBar() }
        item { Text("Nedladdat", fontSize = 28.sp, fontWeight = FontWeight.Black, modifier = Modifier.padding(horizontal = 16.dp)) }
        if (list.isEmpty()) {
            item { EmptyState(Icons.Rounded.DownloadForOffline, "Inga nedladdningar", "Ladda ner avsnitt för att lyssna utan internet.") }
        }
        items(list, key = { "d" + it.id }) { e -> EpisodeRow(e) { playAndOpen(e) } }
    }
}
