package com.danielape.wave.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AdminPanelSettings
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material.icons.rounded.QueueMusic
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Categories
import com.danielape.wave.WaveApp

@Composable
fun LibraryScreen() {
    val lib = WaveApp.library
    var seg by rememberSaveable { mutableIntStateOf(0) }
    val segments = listOf("Poddar", "Kö", "Sparade", "Nedladdat", "Historik")

    Column(Modifier.fillMaxSize().statusBarsPadding()) {
        ScreenHeader("Bibliotek") {
            if (WaveApp.catalog.isAdmin) {
                SmallCircleIcon(Icons.Rounded.AdminPanelSettings, "Admin", tint = W.accent) { Nav.push(Route.Admin) }
                Spacer(Modifier.width(10.dp))
            }
            ProfileAvatar { Nav.push(Route.Settings) }
        }
        LazyRow(
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            itemsIndexed(segments) { i, s ->
                val count = when (i) { 1 -> lib.queue.size; else -> 0 }
                Pill(if (count > 0) "$s $count" else s, seg == i) { seg = i }
            }
        }
        AnimatedContent(
            targetState = seg,
            transitionSpec = { fadeIn(tween(180)) togetherWith fadeOut(tween(120)) },
            label = "seg",
            modifier = Modifier.weight(1f),
        ) { s ->
            when (s) {
                0 -> PodsList()
                1 -> QueueList()
                2 -> EpisodeList(lib.saved.toList(), Icons.Rounded.Bookmark, "Inga sparade avsnitt", "Spara avsnitt via •••-menyn så hittar du dem här.")
                3 -> EpisodeList(lib.downloads.toList(), Icons.Rounded.Download, "Inga nedladdade avsnitt", "Ladda ner avsnitt för att lyssna utan internet.")
                else -> HistoryList()
            }
        }
    }
}

@Composable
private fun PodsList() {
    val lib = WaveApp.library
    val subs = lib.subscriptions.toList()
    if (subs.isEmpty()) {
        EmptyState(Icons.Rounded.Podcasts, "Du följer inga poddar", "Hitta poddar under Utforska och tryck på Följ.") {
            AccentButton("Utforska", icon = Icons.Rounded.Explore) { Nav.selectTab(1) }
        }
        return
    }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp)) {
        items(subs, key = { it.feedUrl }) { p ->
            val n = lib.newCount(p.feedUrl)
            Row(
                Modifier.fillMaxWidth().clickable { Nav.push(Route.Pod(p)) }.padding(horizontal = 20.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Artwork(p.artworkUrl, 60.dp, 12.dp)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(p.title, fontWeight = FontWeight.Bold, fontSize = 15.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    val sub = listOfNotNull(p.author.takeIf { it.isNotBlank() }, Categories.name(p.category)).joinToString(" · ")
                    if (sub.isNotEmpty()) Text(sub, color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                if (n > 0) {
                    Text(
                        "$n ny${if (n > 1) "a" else ""}", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = W.onAccent,
                        modifier = Modifier.clip(RoundedCornerShape(50)).background(W.accent).padding(horizontal = 8.dp, vertical = 3.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun QueueList() {
    val lib = WaveApp.library
    val q = lib.queue.toList()
    if (q.isEmpty()) {
        EmptyState(Icons.Rounded.QueueMusic, "Kön är tom", "Lägg till avsnitt via •••-menyn så spelas de efter varandra.")
        return
    }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp)) {
        item {
            Text("Härnäst", fontWeight = FontWeight.ExtraBold, fontSize = 18.sp, modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp))
        }
        itemsIndexed(q, key = { _, e -> "q" + e.id }) { i, e ->
            Row(
                Modifier.fillMaxWidth().clickable { Nav.push(Route.Ep(e)) }.padding(start = 20.dp, end = 8.dp, top = 8.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Artwork(e.artworkUrl, 50.dp)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(e.podcastTitle, fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(e.title, fontWeight = FontWeight.Bold, fontSize = 14.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
                Column {
                    IconButton(onClick = { lib.moveQueue(i, i - 1) }, enabled = i > 0, modifier = Modifier.size(32.dp)) {
                        Icon(Icons.Rounded.KeyboardArrowUp, "Flytta upp", tint = if (i > 0) W.secondary else W.card2)
                    }
                    IconButton(onClick = { lib.moveQueue(i, i + 1) }, enabled = i < q.size - 1, modifier = Modifier.size(32.dp)) {
                        Icon(Icons.Rounded.KeyboardArrowDown, "Flytta ner", tint = if (i < q.size - 1) W.secondary else W.card2)
                    }
                }
                IconButton(onClick = { lib.dequeue(e) }) {
                    Icon(Icons.Rounded.Close, "Ta bort", tint = W.secondary)
                }
                RoundPlayButton(e, 36.dp)
            }
        }
    }
}

@Composable
private fun EpisodeList(list: List<com.danielape.wave.Episode>, icon: androidx.compose.ui.graphics.vector.ImageVector, title: String, text: String) {
    if (list.isEmpty()) {
        EmptyState(icon, title, text)
        return
    }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp)) {
        items(list, key = { it.id }) { e -> EpisodeRow(e) { Nav.push(Route.Ep(e)) } }
    }
}

@Composable
private fun HistoryList() {
    val lib = WaveApp.library
    val list = lib.history.toList()
    if (list.isEmpty()) {
        EmptyState(Icons.Rounded.History, "Ingen historik", "Avsnitt du lyssnar på visas här.")
        return
    }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp)) {
        item {
            Box(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 4.dp), contentAlignment = Alignment.CenterEnd) {
                GhostButton("Rensa historik") { lib.clearHistoryList() }
            }
        }
        items(list, key = { "h" + it.id }) { e -> EpisodeRow(e) { Nav.push(Route.Ep(e)) } }
    }
}
