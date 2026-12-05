package com.danielape.wave.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Episode
import com.danielape.wave.WaveApp

/** Stoppar tryck från att gå igenom till det som ligger under. */
fun Modifier.blockTouches(): Modifier = this.pointerInput(Unit) {
    awaitPointerEventScope {
        while (true) {
            awaitPointerEvent().changes.forEach { it.consume() }
        }
    }
}

@Composable
fun ScreenHeader(title: String, trailing: @Composable (() -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().padding(start = 20.dp, end = 16.dp, top = 12.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, fontSize = 30.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
        trailing?.invoke()
    }
}

@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen() {
    val lib = WaveApp.library
    val subs = lib.subscriptions
    val latest = lib.latestEpisodes
    val inProgress = lib.inProgress.take(10)
    val newThisWeek = latest.count { lib.isNew(it) }

    PullToRefreshBox(
        isRefreshing = lib.isRefreshing,
        onRefresh = { lib.refreshAllAsync(); WaveApp.catalog.loadAsync() },
        modifier = Modifier.fillMaxSize().statusBarsPadding(),
    ) {
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp)) {
            item {
                ScreenHeader("Hem") { ProfileAvatar { Nav.push(Route.Settings) } }
            }
            if (subs.isEmpty()) {
                item { WelcomeCard() }
                return@LazyColumn
            }
            item {
                Text(
                    if (newThisWeek == 0) "Inga nya avsnitt den här veckan"
                    else "$newThisWeek ${if (newThisWeek == 1) "nytt avsnitt" else "nya avsnitt"} den här veckan",
                    color = W.secondary, fontSize = 14.sp,
                    modifier = Modifier.padding(start = 20.dp, bottom = 12.dp),
                )
            }
            if (inProgress.isNotEmpty()) {
                item { SectionTitle("Fortsätt lyssna") }
                item {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(inProgress, key = { it.id }) { e -> ContinueCard(e) }
                    }
                }
            }
            item { SectionTitle("Dina poddar") }
            item {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    items(subs, key = { it.feedUrl }) { p ->
                        val n = lib.newCount(p.feedUrl)
                        Column(Modifier.width(110.dp).pressable { Nav.push(Route.Pod(p)) }) {
                            Box {
                                Artwork(p.artworkUrl, 110.dp, 14.dp)
                                if (n > 0) {
                                    Text(
                                        "$n ny${if (n > 1) "a" else ""}", fontSize = 11.sp, fontWeight = FontWeight.Bold,
                                        modifier = Modifier.align(Alignment.TopEnd).padding(6.dp)
                                            .clip(RoundedCornerShape(50)).background(W.accent)
                                            .padding(horizontal = 7.dp, vertical = 2.dp),
                                    )
                                }
                            }
                            Spacer(Modifier.height(6.dp))
                            Text(p.title, fontSize = 13.sp, fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
            }
            item {
                SectionTitle("Senaste avsnitt")
                Text(
                    "Senaste avsnitten i poddarna du följer", color = W.secondary, fontSize = 13.sp,
                    modifier = Modifier.padding(start = 20.dp, top = 2.dp, bottom = 4.dp),
                )
            }
            if (latest.isEmpty()) {
                item {
                    Text(
                        if (lib.isRefreshing) "Hämtar avsnitt…" else "Inga avsnitt hittades. Dra nedåt för att uppdatera.",
                        color = W.secondary, modifier = Modifier.padding(20.dp),
                    )
                }
            }
            items(latest.take(40), key = { "l" + it.id }) { e ->
                EpisodeRow(e) { Nav.push(Route.Ep(e)) }
            }
        }
    }
}

@Composable
private fun ContinueCard(e: Episode) {
    val lib = WaveApp.library
    val d = e.duration ?: 0.0
    val pos = if (WaveApp.player.current?.id == e.id) WaveApp.player.position else lib.position(e)
    val frac = if (d > 0) (pos / d).toFloat().coerceIn(0f, 1f) else 0f
    Column(
        Modifier
            .width(260.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(W.card)
            .pressable { Nav.push(Route.Ep(e)) }
            .padding(12.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Artwork(e.artworkUrl, 56.dp)
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text(e.podcastTitle, fontSize = 11.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(e.title, fontSize = 14.sp, fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis)
            }
        }
        Spacer(Modifier.height(10.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f).height(4.dp).clip(RoundedCornerShape(2.dp)).background(W.card2)) {
                Box(Modifier.fillMaxWidth(frac).height(4.dp).background(W.accent))
            }
            Spacer(Modifier.width(10.dp))
            RoundPlayButton(e, 34.dp)
        }
    }
}

@Composable
private fun WelcomeCard() {
    Column(
        Modifier
            .padding(20.dp)
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(
                androidx.compose.ui.graphics.Brush.linearGradient(
                    listOf(W.accent.copy(alpha = 0.35f), Color(0xFF8E5CFF).copy(alpha = 0.25f), W.card),
                ),
            )
            .padding(24.dp),
    ) {
        androidx.compose.foundation.Image(
            painter = androidx.compose.ui.res.painterResource(com.danielape.wave.R.drawable.logo),
            contentDescription = "Audiva",
            modifier = Modifier.size(64.dp).clip(RoundedCornerShape(16.dp)),
        )
        Spacer(Modifier.height(14.dp))
        Text("Välkommen till Audiva", fontSize = 24.sp, fontWeight = FontWeight.Black)
        Spacer(Modifier.height(6.dp))
        Text(
            "Följ poddarna du gillar så fylls startsidan med nya avsnitt.",
            color = Color.White.copy(alpha = 0.8f), fontSize = 15.sp,
        )
        Spacer(Modifier.height(20.dp))
        AccentButton("Utforska poddar", icon = Icons.Rounded.Explore) { Nav.selectTab(1) }
    }
}
