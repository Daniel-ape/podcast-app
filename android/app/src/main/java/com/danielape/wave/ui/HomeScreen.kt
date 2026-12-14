package com.danielape.wave.ui

import androidx.compose.material3.Icon
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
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
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Episode
import com.danielape.wave.R
import com.danielape.wave.WaveApp
import com.danielape.wave.dayGroup
import com.danielape.wave.shortDuration

/** Stoppar tryck från att gå igenom till det som ligger under. */
fun Modifier.blockTouches(): Modifier = this.pointerInput(Unit) {
    awaitPointerEventScope {
        while (true) {
            awaitPointerEvent().changes.forEach { it.consume() }
        }
    }
}

/** Stor rubrik överst på en sida, som på iPhone */
/** Kugghjulet uppe i hörnet på Hem, Podcast, Ljudböcker och Bibliotek: öppnar inställningarna */
@Composable
fun SettingsGear() {
    Box(
        Modifier.size(40.dp).clip(CircleShape).background(W.card2).pressable { Nav.push(Route.Settings) },
        contentAlignment = Alignment.Center,
    ) {
        Icon(androidx.compose.material.icons.Icons.Rounded.Settings, "Inställningar", tint = Color.White, modifier = Modifier.size(22.dp))
    }
}

@Composable
fun ScreenHeader(title: String, trailing: @Composable (() -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, fontSize = 28.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
        trailing?.invoke()
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
fun HomeScreen() {
    val lib = WaveApp.library
    // Ljudböcker visas i en egen rad, inte bland poddarna och de senaste avsnitten
    val bookFeeds = lib.subscriptions.filter { it.isAudiobook }.map { it.feedUrl }.toSet()
    val subs = lib.subscriptions.filter { !it.isAudiobook }
    val latest = lib.latestEpisodes.filter { it.podcastFeed !in bookFeeds }
    val newTotal = subs.sumOf { lib.newCount(it.feedUrl) }

    // Upp till fem nya avsnitt, ett per podd
    val heroes = buildList {
        val seen = HashSet<String>()
        for (e in latest) {
            if (size >= 5) break
            if (e.podcastFeed in seen || lib.isPlayed(e)) continue
            seen += e.podcastFeed
            add(e)
        }
        if (isEmpty()) latest.firstOrNull()?.let { add(it) }
    }

    val annPrefs = androidx.compose.ui.platform.LocalContext.current.getSharedPreferences("athena", android.content.Context.MODE_PRIVATE)
    var dismissedAnnouncement by remember { mutableStateOf(annPrefs.getString("dismissedAnnouncement", null)) }

    PullToRefreshBox(
        isRefreshing = lib.isRefreshing,
        onRefresh = { lib.refreshAllAsync(); WaveApp.catalog.loadAsync() },
        modifier = Modifier.fillMaxSize().screenBackground().statusBarsPadding(),
    ) {
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp + LocalDockHeight.current)) {
            item {
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 12.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text("Hem", fontSize = 28.sp, fontWeight = FontWeight.ExtraBold)
                        if (subs.isNotEmpty()) {
                            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = 4.dp)) {
                                if (newTotal > 0) {
                                    Box(Modifier.size(7.dp).clip(CircleShape).background(W.accent))
                                    Spacer(Modifier.width(6.dp))
                                }
                                Text(
                                    if (newTotal > 0) "$newTotal ${if (newTotal == 1) "nytt avsnitt" else "nya avsnitt"} den här veckan" else "Du är ikapp med allt",
                                    fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                                    color = if (newTotal > 0) Color(0xFFD9D9D9) else W.secondary,
                                )
                            }
                        }
                    }
                    SettingsGear()
                }
            }

            // Meddelande från Athena (admin), tills man stänger det
            val ann = WaveApp.catalog.announcement
            val annKey = ann?.let { it.updatedAt ?: it.message }
            if (ann != null && ann.active && ann.message.isNotBlank() && annKey != dismissedAnnouncement) {
                item(key = "announcement") {
                    Box(Modifier.padding(start = 16.dp, end = 16.dp, top = 10.dp).animateItem()) {
                        AnnouncementBanner(ann.message) {
                            dismissedAnnouncement = annKey
                            annPrefs.edit().putString("dismissedAnnouncement", annKey).apply()
                        }
                    }
                }
            }

            if (subs.isEmpty()) {
                welcome()
                return@LazyColumn
            }

            if (heroes.isNotEmpty()) {
                item {
                    val pager = rememberPagerState { heroes.size }
                    Column(Modifier.padding(top = 14.dp)) {
                        HorizontalPager(state = pager, contentPadding = PaddingValues(horizontal = 16.dp), pageSpacing = 10.dp) { i ->
                            HeroCard(heroes[i])
                        }
                        if (heroes.size > 1) {
                            Row(Modifier.fillMaxWidth().padding(top = 10.dp), horizontalArrangement = Arrangement.Center) {
                                repeat(heroes.size) { i ->
                                    Box(
                                        Modifier.padding(horizontal = 3.dp).size(6.dp).clip(CircleShape)
                                            .background(if (pager.currentPage == i) Color.White else Color.White.copy(alpha = 0.3f)),
                                    )
                                }
                            }
                        }
                    }
                }
            }

            val cont = lib.inProgress
            if (cont.isNotEmpty()) {
                item { SectionHeader("Fortsätt lyssna") }
                item {
                    LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        items(cont, key = { "c" + it.id }) { ContinueCard(it) }
                    }
                }
            }

            item { SectionHeader("Dina poddar", "Visa alla", kind = "podcast") { Nav.selectTab(3) } }
            item {
                LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    items(subs, key = { it.feedUrl }) { p ->
                        val n = lib.newCount(p.feedUrl)
                        PodcastTile(p, badge = if (n > 0) "$n ny${if (n > 1) "a" else ""}" else null) { Nav.push(Route.Pod(p)) }
                    }
                }
            }
            // Topp 50 i Finland, Sverige och USA
            item(key = "home-top") { TopChartsRow() }

            // Poddar som admin har lagt till och som man inte följer än
            val fresh = WaveApp.catalog.podcasts.filter { !lib.isSubscribed(it.feedUrl) }.take(10)
            if (fresh.isNotEmpty()) {
                item { SectionHeader("Nytt i Athena", "Visa alla", kind = "podcast") { Nav.selectTab(1) } }
                item {
                    LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        items(fresh, key = { "f" + it.feedUrl }) { p -> PodcastTile(p) { Nav.push(Route.Pod(p)) } }
                    }
                }
            }

            // Ljudböcker: de man lyssnar på först, sedan nya
            val books = WaveApp.catalog.audiobooks
            if (books.isNotEmpty()) {
                val mine = lib.subscriptions.filter { it.isAudiobook }
                val rest = books.filter { !lib.isSubscribed(it.feedUrl) }
                item { SectionHeader(if (mine.isEmpty()) "Nya ljudböcker" else "Ljudböcker", "Visa alla", kind = "audiobook") { Nav.selectTab(2) } }
                item { BookRow((mine + rest).take(12), "hb") }
            }

            // Poddar man inte följer än, sorterade efter språk
            languageRows(WaveApp.catalog.podcasts.filter { !lib.isSubscribed(it.feedUrl) }, keyPrefix = "hl", limit = 12)

            item { SectionHeader("Senaste avsnitt") }
            if (latest.isEmpty()) {
                item {
                    Text(
                        if (lib.isRefreshing) "Hämtar avsnitt…" else "Inga avsnitt än. Dra nedåt för att uppdatera.",
                        color = W.secondary, modifier = Modifier.padding(horizontal = 16.dp),
                    )
                }
            }
            val shown = latest.take(60)
            shown.forEachIndexed { i, e ->
                val group = dayGroup(e.pubDate)
                if (i == 0 || dayGroup(shown[i - 1].pubDate) != group) {
                    item(key = "g$i$group") {
                        Text(group, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = W.secondary,
                            modifier = Modifier.padding(start = 16.dp, top = 14.dp, bottom = 2.dp))
                    }
                }
                item(key = "l" + e.id) { EpisodeRow(e) { playAndOpen(e) } }
            }
        }
    }
}

/** Stort kort med senaste avsnittet, som på iPhone */
@Composable
private fun HeroCard(e: Episode) {
    val lib = WaveApp.library
    Box(
        Modifier.fillMaxWidth().height(200.dp).clip(RoundedCornerShape(18.dp))
            .pressable { playAndOpen(e) },
    ) {
        BlurredArtwork(e.artworkUrl, Modifier.fillMaxSize(), dim = 0.45f)
        Artwork(e.artworkUrl, 106.dp, 12.dp, Modifier.align(Alignment.TopEnd).padding(16.dp))
        Column(Modifier.fillMaxHeight().padding(16.dp).padding(end = 112.dp), verticalArrangement = Arrangement.Bottom) {
            Text(if (lib.isNew(e)) "NYTT AVSNITT" else "SENASTE AVSNITT", fontSize = 11.sp, fontWeight = FontWeight.Bold,
                letterSpacing = 1.sp, color = Color.White.copy(alpha = 0.75f))
            Text(e.title, fontSize = 20.sp, fontWeight = FontWeight.ExtraBold, maxLines = 3, overflow = TextOverflow.Ellipsis, lineHeight = 24.sp)
            Text(e.podcastTitle + (e.duration?.let { " · " + shortDuration(it) } ?: ""), fontSize = 13.sp,
                color = Color.White.copy(alpha = 0.78f), maxLines = 1, overflow = TextOverflow.Ellipsis)
            Spacer(Modifier.height(10.dp))
            RoundPlayButton(e, 44.dp, white = true)
        }
    }
}

@Composable
private fun ContinueCard(e: Episode) {
    val lib = WaveApp.library
    val d = e.duration ?: 0.0
    val pos = if (WaveApp.player.current?.id == e.id) WaveApp.player.position else lib.position(e)
    val frac = if (d > 0) (pos / d).toFloat().coerceIn(0f, 1f) else 0.3f
    Row(
        Modifier.width(250.dp).clip(RoundedCornerShape(14.dp)).background(W.card)
            .pressable { WaveApp.player.play(e) }.padding(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Artwork(e.artworkUrl, 58.dp, 8.dp)
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(e.title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(e.podcastTitle + " · " + remainingLabel(e), fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            LinearProgressIndicator(
                progress = { frac }, color = W.accent, trackColor = Color.White.copy(alpha = 0.12f),
                modifier = Modifier.fillMaxWidth().padding(top = 8.dp).height(4.dp).clip(CircleShape),
            )
        }
    }
}

/** Startsidan innan man följer något: kort välkomsttext och poddar att börja med (som Apple Podcasts) */
private fun androidx.compose.foundation.lazy.LazyListScope.welcome() {
    val all = WaveApp.catalog.podcasts.toList()
    if (all.isEmpty()) {
        item { SectionHeader("Populärt i Athena", kind = "podcast") }
        item { Box(Modifier.fillMaxWidth().padding(32.dp), contentAlignment = Alignment.Center) { androidx.compose.material3.CircularProgressIndicator(color = W.accent) } }
        return
    }
    item { SectionHeader("Populärt i Athena", "Visa alla", kind = "podcast") { Nav.selectTab(1) } }
    item { ChartPager(all.filter { it.featured } + all.filter { !it.featured }, showFollow = true) }
    // Topp 50 i Finland, Sverige och USA
    item(key = "welcome-top") { TopChartsRow() }
    val books = WaveApp.catalog.audiobooks
    if (books.isNotEmpty()) {
        item { SectionHeader("Nya ljudböcker", "Visa alla", kind = "audiobook") { Nav.selectTab(2) } }
        item { BookRow(books.take(12), "wb") }
    }
    languageRows(all, keyPrefix = "wl", limit = 12)
    val groups = all.groupBy { com.danielape.wave.Categories.name(it.category) ?: "" }
        .filter { it.key.isNotEmpty() && it.value.size >= 2 }
        .entries.sortedByDescending { it.value.size }.take(3)
    groups.forEach { (cat, pods) ->
        item { SectionHeader(cat, actionTitle = "Visa alla", kind = "podcast") { Nav.push(Route.Category(cat)) } }
        item {
            LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                items(pods.take(15), key = { "w" + cat + it.feedUrl }) { p -> PodcastTile(p) { Nav.push(Route.Pod(p)) } }
            }
        }
    }
}
