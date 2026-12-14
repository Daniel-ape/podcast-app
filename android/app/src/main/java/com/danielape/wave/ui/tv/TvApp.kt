@file:OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)

package com.danielape.wave.ui.tv

import android.app.UiModeManager
import android.content.Context
import android.content.res.Configuration
import android.content.pm.PackageManager
import android.view.KeyEvent
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.LibraryBooks
import androidx.compose.material.icons.rounded.AutoStories
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Forward30
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material.icons.rounded.Replay
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.foundation.focusGroup
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Categories
import com.danielape.wave.Episode
import com.danielape.wave.Podcast
import com.danielape.wave.TopCharts
import com.danielape.wave.WaveApp
import com.danielape.wave.clock
import com.danielape.wave.episodeLabel
import com.danielape.wave.shortDuration
import com.danielape.wave.shortEpisodeTitle
import com.danielape.wave.ui.Artwork
import com.danielape.wave.ui.SmartImage
import com.danielape.wave.ui.ChartCover
import com.danielape.wave.ui.I18n
import com.danielape.wave.ui.Text
import com.danielape.wave.ui.W
import com.danielape.wave.ui.tr

/** Körs appen på en tv (Android TV / Google TV)? Då visas tv-gränssnittet i stället för telefonens. */
fun isTv(context: Context): Boolean {
    val ui = context.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
    return ui?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION ||
        context.packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
}

private enum class Section(val title: String, val icon: ImageVector) {
    Home("Hem", Icons.Rounded.Home),
    Podcasts("Podcast", Icons.Rounded.Podcasts),
    Books("Ljudböcker", Icons.Rounded.AutoStories),
    Library("Bibliotek", Icons.AutoMirrored.Rounded.LibraryBooks),
    Search("Sök", Icons.Rounded.Search),
    Settings("Inställningar", Icons.Rounded.Settings),
}

/** Det som öppnats ovanpå en sektion: en podd/bok eller en topplista */
private sealed interface Detail {
    data class Pod(val p: Podcast) : Detail
    data class Chart(val code: String) : Detail
}

/**
 * Tv-appen: svävande meny högst upp, innehåll under, spelaren i helskärm. Styrs med fjärrkontrollen.
 * Allt är ritat för en skärm som är 1280 enheter bred (läsbart på tre meters avstånd), oavsett tv:ns upplösning och täthet,
 * så att storlekarna blir likadana på alla tv-apparater.
 */
@Composable
fun TvRoot(shot: String? = null) {
    val d = androidx.compose.ui.platform.LocalDensity.current
    val widthPx = androidx.compose.ui.platform.LocalContext.current.resources.displayMetrics.widthPixels
    val tvDensity = androidx.compose.ui.unit.Density(widthPx / 1280f, d.fontScale)
    CompositionLocalProvider(
        androidx.compose.ui.platform.LocalDensity provides tvDensity,
        androidx.compose.foundation.gestures.LocalBringIntoViewSpec provides PivotScroll,
    ) { TvRootContent(shot) }
}

@Composable
private fun TvRootContent(shot: String?) {
    val player = WaveApp.player
    var section by remember { mutableStateOf(Section.Home) }
    val stack = remember { mutableStateListOf<Detail>() }
    var showPlayer by remember { mutableStateOf(false) }
    var query by remember { mutableStateOf("") }

    // Fokus: innehållet är en grupp som man kan hoppa in i från menyn (pil ned),
    // och som får fokus när en ny sida öppnas (annars "fastnar" fjärrkontrollen)
    val contentFocus = remember { FocusRequester() }
    val dockFocus = remember { FocusRequester() }
    LaunchedEffect(stack.size, showPlayer) {
        if (!showPlayer) {
            kotlinx.coroutines.delay(150)
            runCatching { contentFocus.requestFocus() }
        }
    }

    fun open(p: Podcast) { stack.add(Detail.Pod(p)) }
    fun playAndOpen(e: Episode) { player.play(e); showPlayer = true }

    BackHandler(enabled = showPlayer || stack.isNotEmpty()) {
        if (showPlayer) showPlayer = false else stack.removeAt(stack.lastIndex)
    }

    // Testerna på GitHub: öppna en viss skärm direkt
    LaunchedEffect(shot) {
        when (shot) {
            "search" -> { section = Section.Search; query = "history" }
            "books" -> section = Section.Books
            "podcast", "player", "book" -> {
                val c = WaveApp.catalog
                var waited = 0
                while ((if (shot == "book") c.audiobooks else c.podcasts).isEmpty() && waited < 60) {
                    kotlinx.coroutines.delay(500); waited++
                }
                val p = if (shot == "book") c.audiobooks.firstOrNull { it.feedUrl.contains("librivox", true) } ?: c.audiobooks.firstOrNull()
                else c.featured.firstOrNull() ?: c.podcasts.firstOrNull()
                if (p != null) {
                    stack.add(Detail.Pod(p))
                    if (shot == "player") {
                        val r = WaveApp.library.refresh(p)
                        r?.episodes?.firstOrNull()?.let { e ->
                            player.play(e); kotlinx.coroutines.delay(3000); player.pause(); showPlayer = true
                        }
                    }
                }
            }
        }
    }

    Box(
        Modifier.fillMaxSize().background(W.bg).onPreviewKeyEvent { ev ->
            // Mediaknapparna på fjärrkontrollen
            if (ev.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
            when (ev.nativeKeyEvent.keyCode) {
                KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE -> { player.toggle(); true }
                KeyEvent.KEYCODE_MEDIA_PLAY -> { player.play(); true }
                KeyEvent.KEYCODE_MEDIA_PAUSE -> { player.pause(); true }
                KeyEvent.KEYCODE_MEDIA_FAST_FORWARD -> { player.skip(WaveApp.prefs.skipForward); true }
                KeyEvent.KEYCODE_MEDIA_REWIND -> { player.skip(-WaveApp.prefs.skipBack); true }
                else -> false
            }
        },
    ) {
        // Innehållet fyller hela skärmen; menyn svävar ovanpå högst upp
        CompositionLocalProvider(LocalTopInset provides 96.dp) {
            Box(
                Modifier.fillMaxSize()
                    .focusRequester(contentFocus)
                    .focusGroup(),
            ) {
                when (val d = stack.lastOrNull()) {
                    is Detail.Pod -> TvPodcastScreen(d.p, ::playAndOpen)
                    is Detail.Chart -> TvChartScreen(d.code, ::open)
                    null -> when (section) {
                        Section.Home -> TvHome(::open, { stack.add(Detail.Chart(it)) }, ::playAndOpen)
                        Section.Podcasts -> TvBrowse(books = false, onOpen = ::open, onChart = { stack.add(Detail.Chart(it)) })
                        Section.Books -> TvBrowse(books = true, onOpen = ::open, onChart = {})
                        Section.Library -> TvLibrary(::open, ::playAndOpen)
                        Section.Search -> TvSearch(query, { query = it }, ::open)
                        Section.Settings -> TvSettings()
                    }
                }
            }
        }
        TopDock(section, nowPlaying = player.current != null, onSelect = { section = it; stack.clear() }, onPlayer = { showPlayer = true },
            down = contentFocus,
            modifier = Modifier.align(Alignment.TopCenter).focusRequester(dockFocus).focusGroup())
        if (showPlayer && player.current != null) TvPlayer()
    }
}

// ---------- Byggstenar ----------

/** Något man kan markera med fjärrkontrollen: växer lite och får en guldram när det är markerat */
@Composable
fun TvClickable(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    shape: Shape = RoundedCornerShape(14.dp),
    focusScale: Float = 1.06f,
    focusRequester: FocusRequester? = null,
    content: @Composable BoxScope.(focused: Boolean) -> Unit,
) {
    val src = remember { MutableInteractionSource() }
    val focused by src.collectIsFocusedAsState()
    val s by animateFloatAsState(if (focused) focusScale else 1f,
        androidx.compose.animation.core.tween(durationMillis = 180, easing = androidx.compose.animation.core.FastOutSlowInEasing), label = "focus")
    Box(
        modifier
            .graphicsLayer { scaleX = s; scaleY = s }
            .then(if (focusRequester != null) Modifier.focusRequester(focusRequester) else Modifier)
            .clip(shape)
            .then(if (focused) Modifier.border(3.dp, W.accent, shape) else Modifier)
            .clickable(interactionSource = src, indication = null, onClick = onClick),
    ) { content(focused) }
}

@Composable
private fun RowTitle(text: String) {
    Text(text, fontSize = 26.sp, fontWeight = FontWeight.Bold, color = Color.White,
        modifier = Modifier.padding(start = 48.dp, top = 28.dp, bottom = 14.dp))
}

/** Knapp med ikon och text (Spela, Följ …) */
@Composable
private fun TvButton(text: String, icon: ImageVector?, primary: Boolean = false, focusRequester: FocusRequester? = null, onClick: () -> Unit) {
    TvClickable(onClick, shape = CircleShape, focusScale = 1.08f, focusRequester = focusRequester) { focused ->
        Row(
            Modifier.background(if (primary || focused) W.accent else Color.White.copy(alpha = 0.14f))
                .padding(horizontal = 30.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val fg = if (primary || focused) W.onAccent else Color.White
            if (icon != null) { Icon(icon, null, tint = fg, modifier = Modifier.size(28.dp)); Spacer(Modifier.width(10.dp)) }
            Text(text, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = fg)
        }
    }
}

@Composable
private fun PodcastCard(p: Podcast, size: Dp = 200.dp, onClick: () -> Unit) {
    Column(Modifier.width(size)) {
        TvClickable(onClick, focusScale = 1.04f) { Artwork(p.artworkUrl, size, 14.dp) }
        Text(p.title, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White, maxLines = 1,
            overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(top = 10.dp))
        Text(p.author, fontSize = 16.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun PodcastRow(title: String, pods: List<Podcast>, onOpen: (Podcast) -> Unit) {
    if (pods.isEmpty()) return
    RowTitle(title)
    LazyRow(contentPadding = PaddingValues(horizontal = 48.dp), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
        items(pods, key = { it.feedUrl }) { p -> PodcastCard(p) { onOpen(p) } }
    }
}

@Composable
private fun EpisodeCard(e: Episode, onPlay: (Episode) -> Unit) {
    val lib = WaveApp.library
    val d = e.duration ?: 0.0
    val pos = lib.position(e)
    Column(Modifier.width(360.dp)) {
        TvClickable({ onPlay(e) }) {
            Row(Modifier.background(W.card2).padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                Artwork(e.artworkUrl, 96.dp, 10.dp)
                Spacer(Modifier.width(14.dp))
                Column(Modifier.weight(1f)) {
                    Text(e.podcastTitle, fontSize = 15.sp, color = W.accent, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(e.title, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    if (d > 0) {
                        Box(Modifier.padding(top = 8.dp).fillMaxWidth().height(4.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.2f))) {
                            Box(Modifier.fillMaxWidth((pos / d).toFloat().coerceIn(0f, 1f)).height(4.dp).background(W.accent))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ChartsRow(onChart: (String) -> Unit) {
    LaunchedEffect(Unit) { TopCharts.refresh() }
    val charts = TopCharts.countries.filter { !TopCharts.lists[it.code].isNullOrEmpty() }
    if (charts.isEmpty()) return
    RowTitle("Topplistor")
    LazyRow(contentPadding = PaddingValues(horizontal = 48.dp), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
        items(charts, key = { it.code }) { c ->
            Column(Modifier.width(200.dp)) {
                TvClickable({ onChart(c.code) }) { ChartCover(c, 200.dp) }
                Text(c.title, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White, maxLines = 1,
                    modifier = Modifier.padding(top = 10.dp))
                Text("Från Apple Podcasts", fontSize = 16.sp, color = W.secondary, maxLines = 1)
            }
        }
    }
}

// ---------- Menyn: en svävande rad högst upp ----------

/** Hur mycket plats menyn tar högst upp, så att innehållet börjar under den */
val LocalTopInset = androidx.compose.runtime.staticCompositionLocalOf { 0.dp }

@Composable
private fun TopDock(selected: Section, nowPlaying: Boolean, onSelect: (Section) -> Unit, onPlayer: () -> Unit, down: FocusRequester, modifier: Modifier = Modifier) {
    // Pil ned från menyn går alltid till innehållet under, även när inget ligger rakt under knappen
    val toContent = Modifier.focusProperties { this.down = down }
    Row(
        modifier.padding(top = 18.dp)
            .clip(CircleShape)
            .background(Color(0xE6070C1E))
            .border(1.dp, Color.White.copy(alpha = 0.12f), CircleShape)
            .padding(horizontal = 10.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        // Bara ikoner i fast storlek: inget växer eller flyttar sig när man byter sida
        for (s in Section.entries) {
            TvClickable({ onSelect(s) }, toContent, shape = CircleShape, focusScale = 1f) { focused ->
                Box(
                    Modifier.size(52.dp).background(if (focused) W.accent else if (s == selected) Color.White.copy(alpha = 0.14f) else Color.Transparent),
                    contentAlignment = Alignment.Center,
                ) {
                    val fg = if (focused) W.onAccent else if (s == selected) W.accent else Color.White.copy(alpha = 0.85f)
                    Icon(s.icon, tr(s.title), tint = fg, modifier = Modifier.size(26.dp))
                }
            }
        }
        if (nowPlaying) {
            val p = WaveApp.player
            Spacer(Modifier.width(6.dp))
            TvClickable(onPlayer, toContent, shape = CircleShape, focusScale = 1f) { focused ->
                Row(Modifier.background(if (focused) W.accent else Color.White.copy(alpha = 0.1f)).padding(start = 6.dp, end = 18.dp, top = 6.dp, bottom = 6.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(36.dp).clip(CircleShape)) { Artwork(p.current?.artworkUrl, 36.dp, 18.dp) }
                    Spacer(Modifier.width(10.dp))
                    androidx.compose.material3.Text(p.current?.title ?: "", fontSize = 16.sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        color = if (focused) W.onAccent else Color.White, modifier = Modifier.width(180.dp))
                    Icon(if (p.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, null,
                        tint = if (focused) W.onAccent else W.accent, modifier = Modifier.size(24.dp))
                }
            }
        }
    }
}

// ---------- Hem ----------

@Composable
private fun TvHome(onOpen: (Podcast) -> Unit, onChart: (String) -> Unit, onPlay: (Episode) -> Unit) {
    val c = WaveApp.catalog
    val lib = WaveApp.library
    val hero = c.featured.firstOrNull() ?: c.podcasts.firstOrNull()
    val rows by androidx.compose.runtime.produceState(HomeRows(), c.podcasts.size, c.audiobooks.size, lib.subscriptions.size) {
        val pods = c.podcasts.toList(); val books = c.audiobooks.toList(); val feat = c.featured
        val cont = runCatching { lib.inProgress.take(15) }.getOrDefault(emptyList())
        value = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Default) {
            HomeRows(
                popular = (feat + pods.filter { !it.featured }).take(20),
                books = books.take(20),
                byLang = listOf("sv", "fi", "en").associateWith { code -> pods.asSequence().filter { it.languageCode == code }.take(20).toList() },
                cont = cont,
            )
        }
    }
    val first = remember { FocusRequester() }
    LaunchedEffect(hero?.feedUrl) { if (hero != null) runCatching { first.requestFocus() } }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 60.dp)) {
        // Utvalt ligger bakom den svävande menyn
        if (hero != null) item(key = "hero") { Hero(hero, first, onOpen, onPlay) }
        val cont = rows.cont
        if (cont.isNotEmpty()) item(key = "cont") {
            RowTitle("Fortsätt lyssna")
            LazyRow(contentPadding = PaddingValues(horizontal = 48.dp), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
                items(cont, key = { it.id }) { EpisodeCard(it, onPlay) }
            }
        }
        if (lib.subscriptions.isNotEmpty()) item(key = "subs") { PodcastRow("Dina poddar", lib.subscriptions.toList(), onOpen) }
        item(key = "charts") { ChartsRow(onChart) }
        item(key = "pop") { PodcastRow("Populärt i Athena", rows.popular, onOpen) }
        item(key = "books") { PodcastRow("Nya ljudböcker", rows.books, onOpen) }
        for ((code, name) in listOf("sv" to "Poddar på svenska", "fi" to "Poddar på finska", "en" to "Poddar på engelska")) {
            item(key = "lang-$code") { PodcastRow(name, rows.byLang[code] ?: emptyList(), onOpen) }
        }
    }
}

/**
 * Stor utvald podd högst upp på Hem, som på Google TV: omslaget stort till höger som tonar ut mot vänster,
 * titel, beskrivning och knappar till vänster. Byter till nästa utvalda podd var tionde sekund.
 */
@Composable
private fun Hero(first: Podcast, focus: FocusRequester, onOpen: (Podcast) -> Unit, onPlay: (Episode) -> Unit) {
    val c = WaveApp.catalog
    val lib = WaveApp.library
    val picks = remember(c.featured.size, first.feedUrl) { (c.featured.ifEmpty { listOf(first) }).take(6) }
    var index by remember { mutableStateOf(0) }
    LaunchedEffect(picks.size) {
        while (picks.size > 1) { kotlinx.coroutines.delay(10_000); index = (index + 1) % picks.size }
    }
    val p = picks.getOrElse(index) { first }
    LaunchedEffect(p.feedUrl) { if (lib.episodesByFeed[p.feedUrl] == null) lib.refresh(p) }
    val latest = lib.episodesByFeed[p.feedUrl]?.firstOrNull()
    val ctx = androidx.compose.ui.platform.LocalContext.current
    var tint by remember { mutableStateOf<Color?>(null) }
    LaunchedEffect(p.artworkUrl) { tint = com.danielape.wave.ui.artTint(ctx, p.artworkUrl) }
    val bg by androidx.compose.animation.animateColorAsState(tint ?: W.navy, androidx.compose.animation.core.tween(700), label = "hero")

    Box(Modifier.fillMaxWidth().height(460.dp).background(Brush.horizontalGradient(listOf(W.bg, bg.copy(alpha = 0.6f).compositeOver(W.bg))))) {
        // Omslaget stort till höger, tonar ut mot vänster och nedåt
        androidx.compose.animation.Crossfade(
            targetState = p.artworkUrl,
            modifier = Modifier.align(Alignment.CenterEnd).fillMaxHeight().width(620.dp),
            animationSpec = androidx.compose.animation.core.tween(600),
            label = "art",
        ) { url ->
            Box(Modifier.fillMaxSize()) {
                if (url != null) SmartImage(url, 900f, Modifier.fillMaxSize())
                Box(Modifier.fillMaxSize().background(Brush.horizontalGradient(listOf(bg.copy(alpha = 0.6f).compositeOver(W.bg), Color.Transparent), endX = 380f)))
                Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color.Transparent, W.bg), startY = 300f)))
            }
        }
        Column(
            Modifier.fillMaxHeight().width(640.dp).padding(start = 56.dp, top = LocalTopInset.current, bottom = 36.dp),
            verticalArrangement = Arrangement.Center,
        ) {
            Text("UTVALT", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = W.accent, letterSpacing = 2.sp)
            androidx.compose.material3.Text(p.title, fontSize = 46.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 2,
                overflow = TextOverflow.Ellipsis, lineHeight = 52.sp, modifier = Modifier.padding(top = 8.dp))
            androidx.compose.material3.Text(listOfNotNull(p.author.takeIf { it.isNotBlank() }, Categories.name(p.category)).joinToString(" · "),
                fontSize = 19.sp, color = Color.White.copy(alpha = 0.75f), maxLines = 1, modifier = Modifier.padding(top = 6.dp))
            val summary = p.summary?.replace(Regex("<[^>]+>"), "")?.trim()
            if (!summary.isNullOrEmpty()) {
                androidx.compose.material3.Text(summary, fontSize = 17.sp, color = Color.White.copy(alpha = 0.7f), maxLines = 2,
                    overflow = TextOverflow.Ellipsis, lineHeight = 24.sp, modifier = Modifier.padding(top = 12.dp))
            }
            Row(Modifier.padding(top = 24.dp), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                TvButton("Spela senaste", Icons.Rounded.PlayArrow, primary = true, focusRequester = focus) {
                    if (latest != null) onPlay(latest) else onOpen(p)
                }
                TvButton("Visa podden", null) { onOpen(p) }
            }
            // Prickar: vilken av de utvalda som visas
            if (picks.size > 1) Row(Modifier.padding(top = 22.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                picks.indices.forEach { k ->
                    Box(Modifier.size(width = if (k == index) 22.dp else 8.dp, height = 8.dp).clip(CircleShape)
                        .background(if (k == index) W.accent else Color.White.copy(alpha = 0.3f)))
                }
            }
        }
    }
}

// ---------- Podcast / Ljudböcker ----------

@Composable
private fun TvBrowse(books: Boolean, onOpen: (Podcast) -> Unit, onChart: (String) -> Unit) {
    val c = WaveApp.catalog
    val all = if (books) c.audiobooks else c.podcasts
    val data by androidx.compose.runtime.produceState(Pair(emptyMap<String, List<Podcast>>(), emptyList<Map.Entry<String, List<Podcast>>>()), books, all.size) {
        val list = all.toList()
        value = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Default) {
            val langs = listOf("sv", "fi", "en").associateWith { code -> list.asSequence().filter { it.languageCode == code }.take(24).toList() }
            val cats = list.groupBy { Categories.name(it.category) ?: "" }.filterKeys { it.isNotEmpty() }
                .entries.sortedByDescending { it.value.size }.filter { it.value.size >= 3 }
            langs to cats
        }
    }
    val cats = data.second
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(top = LocalTopInset.current, bottom = 60.dp)) {
        item { Text(if (books) "Ljudböcker" else "Podcast", fontSize = 40.sp, fontWeight = FontWeight.Bold, color = Color.White,
            modifier = Modifier.padding(start = 48.dp, top = 20.dp)) }
        if (!books) item(key = "charts") { ChartsRow(onChart) }
        item(key = "featured") {
            PodcastRow(if (books) "Utvalda ljudböcker" else "Utvalt", (if (books) c.featuredBooks else c.featured).ifEmpty { all.take(12) }, onOpen)
        }
        for ((code, name) in listOf("sv" to "på svenska", "fi" to "på finska", "en" to "på engelska")) {
            item(key = "l$code") { PodcastRow((if (books) "Ljudböcker " else "Poddar ") + name, data.first[code] ?: emptyList(), onOpen) }
        }
        for (e in cats.take(8)) item(key = "c" + e.key) { PodcastRow(e.key, e.value.take(24), onOpen) }
    }
}

@Composable
private fun PodcastGrid(title: String, pods: List<Podcast>, onOpen: (Podcast) -> Unit, numbered: Boolean = false, header: @Composable () -> Unit = {}) {
    LazyVerticalGrid(GridCells.Adaptive(200.dp), Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 48.dp, end = 48.dp, top = LocalTopInset.current, bottom = 48.dp),
        horizontalArrangement = Arrangement.spacedBy(28.dp), verticalArrangement = Arrangement.spacedBy(28.dp)) {
        item(span = { androidx.compose.foundation.lazy.grid.GridItemSpan(maxLineSpan) }) {
            Column { header(); Text(title, fontSize = 36.sp, fontWeight = FontWeight.Bold, color = Color.White) }
        }
        items(pods.size) { i ->
            val p = pods[i]
            Column {
                if (numbered) Text("${i + 1}", fontSize = 22.sp, fontWeight = FontWeight.Black, color = if (i < 3) W.accent else W.secondary)
                PodcastCard(p) { onOpen(p) }
            }
        }
    }
}

@Composable
private fun TvChartScreen(code: String, onOpen: (Podcast) -> Unit) {
    val chart = TopCharts.countries.first { it.code == code }
    PodcastGrid(chart.title, TopCharts.lists[code] ?: emptyList(), onOpen, numbered = true) {
        Box(Modifier.padding(bottom = 20.dp)) { ChartCover(chart, 220.dp) }
    }
}

// ---------- Podd- och bokprofil ----------

/**
 * Podd- eller boksidan: allt om podden står still till vänster, avsnitten/kapitlen bläddras till höger.
 * Huvudknappen fortsätter där man var, annars spelar den senaste avsnittet eller första kapitlet.
 */
@Composable
private fun TvPodcastScreen(p: Podcast, onPlay: (Episode) -> Unit) {
    val lib = WaveApp.library
    LaunchedEffect(p.feedUrl) { lib.refresh(p) }
    val eps = lib.episodesByFeed[p.feedUrl] ?: emptyList()
    val list = if (p.isAudiobook) eps.reversed() else eps
    val resume = list.firstOrNull { (lib.position(it)) > 15 && !lib.isPlayed(it) }
    val first = remember { FocusRequester() }
    LaunchedEffect(p.feedUrl) { kotlinx.coroutines.delay(150); runCatching { first.requestFocus() } }
    val ctx = androidx.compose.ui.platform.LocalContext.current
    var tint by remember { mutableStateOf<Color?>(null) }
    LaunchedEffect(p.artworkUrl) { tint = com.danielape.wave.ui.artTint(ctx, p.artworkUrl) }
    val bg by androidx.compose.animation.animateColorAsState(tint ?: W.navy, label = "pod")

    Row(
        Modifier.fillMaxSize()
            .background(Brush.horizontalGradient(listOf(bg.copy(alpha = 0.55f).compositeOver(W.bg), W.bg)))
            .padding(start = 56.dp, end = 40.dp, top = LocalTopInset.current, bottom = 24.dp),
    ) {
        // Vänster: podden
        Column(Modifier.width(380.dp).fillMaxHeight().padding(end = 36.dp)) {
            Artwork(p.artworkUrl, 240.dp, 16.dp)
            Text(if (p.isAudiobook) "LJUDBOK" else "PODCAST", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = W.accent,
                letterSpacing = 2.sp, modifier = Modifier.padding(top = 18.dp))
            androidx.compose.material3.Text(p.title, fontSize = 30.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 2,
                overflow = TextOverflow.Ellipsis, lineHeight = 35.sp, modifier = Modifier.padding(top = 4.dp))
            androidx.compose.material3.Text(p.author, fontSize = 17.sp, color = Color.White.copy(alpha = 0.7f), maxLines = 1,
                modifier = Modifier.padding(top = 4.dp))
            Text(listOfNotNull(Categories.name(p.category), if (list.isNotEmpty()) tr("${list.size} ${if (p.isAudiobook) "kapitel" else "avsnitt"}") else null)
                .joinToString(" · "), fontSize = 15.sp, color = W.secondary, modifier = Modifier.padding(top = 4.dp))
            val summary = p.summary?.replace(Regex("<[^>]+>"), "")?.trim()
            if (!summary.isNullOrEmpty()) {
                androidx.compose.material3.Text(summary, fontSize = 15.sp, color = Color.White.copy(alpha = 0.7f), maxLines = 4,
                    overflow = TextOverflow.Ellipsis, lineHeight = 21.sp, modifier = Modifier.padding(top = 12.dp))
            }
            Spacer(Modifier.weight(1f))
            val mainText = when {
                resume != null -> tr("Fortsätt lyssna")
                p.isAudiobook -> tr("Börja lyssna")
                else -> tr("Spela senaste")
            }
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                TvButton(mainText, Icons.Rounded.PlayArrow, primary = true, focusRequester = first) {
                    (resume ?: list.firstOrNull())?.let(onPlay)
                }
                val subscribed = lib.isSubscribed(p.feedUrl)
                TvButton(if (subscribed) "Följer" else "Följ", if (subscribed) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder) {
                    lib.toggleSubscription(p)
                }
            }
        }

        // Höger: avsnitten eller kapitlen
        Column(Modifier.weight(1f).fillMaxHeight()) {
            Text(if (p.isAudiobook) "Kapitel" else "Avsnitt", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Color.White,
                modifier = Modifier.padding(bottom = 12.dp, start = 4.dp))
            if (list.isEmpty()) {
                Text("Laddar …", fontSize = 18.sp, color = W.secondary, modifier = Modifier.padding(start = 4.dp))
            }
            LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(4.dp)) {
                itemsIndexed(list, key = { _, e -> e.id }) { i, e -> EpisodeRowTv(p, e, i, onPlay) }
            }
        }
    }
}

@Composable
private fun EpisodeRowTv(p: Podcast, e: Episode, i: Int, onPlay: (Episode) -> Unit) {
    val lib = WaveApp.library
    val played = lib.isPlayed(e)
    val pos = lib.position(e)
    val d = e.duration ?: 0.0
    val playing = WaveApp.player.current?.id == e.id
    TvClickable({ onPlay(e) }, Modifier.fillMaxWidth().padding(vertical = 3.dp), focusScale = 1.015f) { focused ->
        Row(
            Modifier.fillMaxWidth().background(if (focused) Color.White else Color.White.copy(alpha = 0.06f)).padding(horizontal = 18.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val fg = if (focused) Color.Black else Color.White
            val sub = if (focused) Color.Black.copy(alpha = 0.6f) else W.secondary
            if (p.isAudiobook) {
                androidx.compose.material3.Text("${i + 1}", fontSize = 18.sp, fontWeight = FontWeight.Bold,
                    color = if (focused) Color.Black else W.accent, modifier = Modifier.width(44.dp))
            }
            Column(Modifier.weight(1f)) {
                androidx.compose.material3.Text(shortEpisodeTitle(e.title, p.title), fontSize = 18.sp, fontWeight = FontWeight.SemiBold,
                    color = if (played && !focused) W.secondary else fg, maxLines = 1, overflow = TextOverflow.Ellipsis)
                val left = if (pos > 15 && d > 0 && !played) tr("${((d - pos) / 60).toInt().coerceAtLeast(1)} min kvar") else null
                val meta = listOfNotNull(e.pubDate?.takeIf { !p.isAudiobook }?.let { episodeLabel(it) },
                    left ?: e.duration?.takeIf { it > 0 }?.let { shortDuration(it) }, if (played) tr("Spelat") else null).joinToString(" · ")
                if (meta.isNotEmpty()) androidx.compose.material3.Text(meta, fontSize = 15.sp, color = sub, maxLines = 1)
                if (pos > 15 && d > 0 && !played) {
                    Box(Modifier.padding(top = 6.dp).fillMaxWidth(0.5f).height(3.dp).clip(CircleShape).background(sub.copy(alpha = 0.3f))) {
                        Box(Modifier.fillMaxWidth((pos / d).toFloat().coerceIn(0f, 1f)).height(3.dp).background(if (focused) Color.Black else W.accent))
                    }
                }
            }
            Icon(if (playing && WaveApp.player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, null,
                tint = if (focused) Color.Black else Color.White.copy(alpha = 0.6f), modifier = Modifier.size(28.dp))
        }
    }
}

// ---------- Bibliotek, sök, inställningar ----------

@Composable
private fun TvLibrary(onOpen: (Podcast) -> Unit, onPlay: (Episode) -> Unit) {
    val lib = WaveApp.library
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(top = LocalTopInset.current, bottom = 60.dp)) {
        item { Text("Bibliotek", fontSize = 40.sp, fontWeight = FontWeight.Bold, color = Color.White, modifier = Modifier.padding(start = 48.dp, top = 20.dp)) }
        val cont = lib.inProgress
        if (cont.isNotEmpty()) item {
            RowTitle("Fortsätt lyssna")
            LazyRow(contentPadding = PaddingValues(horizontal = 48.dp), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
                items(cont, key = { it.id }) { EpisodeCard(it, onPlay) }
            }
        }
        if (lib.queue.isNotEmpty()) item {
            RowTitle("Härnäst")
            LazyRow(contentPadding = PaddingValues(horizontal = 48.dp), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
                items(lib.queue.toList(), key = { "q" + it.id }) { EpisodeCard(it, onPlay) }
            }
        }
        item { PodcastRow("Dina poddar", lib.subscriptions.filter { !it.isAudiobook }, onOpen) }
        item { PodcastRow("Dina ljudböcker", lib.subscriptions.filter { it.isAudiobook }, onOpen) }
        if (lib.subscriptions.isEmpty()) item {
            Text("Du följer inga poddar än. Öppna en podd och välj Följ.", fontSize = 20.sp, color = W.secondary,
                modifier = Modifier.padding(start = 48.dp, top = 30.dp))
        }
    }
}

@Composable
private fun TvSearch(query: String, onQuery: (String) -> Unit, onOpen: (Podcast) -> Unit) {
    val c = WaveApp.catalog
    val q = query.trim().lowercase()
    val hits = if (q.length < 2) emptyList() else (c.podcasts + c.audiobooks).filter {
        it.title.lowercase().contains(q) || it.author.lowercase().contains(q) || (Categories.name(it.category) ?: "").lowercase().contains(q)
    }
    PodcastGrid(if (q.length < 2) "" else tr("${hits.size} träffar"), hits, onOpen) {
        val focus = remember { FocusRequester() }
        Row(
            Modifier.fillMaxWidth().padding(bottom = 24.dp).clip(RoundedCornerShape(14.dp)).background(W.card2)
                .padding(horizontal = 24.dp, vertical = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.Search, null, tint = W.accent, modifier = Modifier.size(32.dp))
            Spacer(Modifier.width(16.dp))
            Box(Modifier.weight(1f)) {
                if (query.isEmpty()) Text("Sök poddar och ljudböcker", fontSize = 24.sp, color = W.secondary)
                BasicTextField(query, onQuery, singleLine = true, cursorBrush = SolidColor(W.accent),
                    textStyle = TextStyle(color = Color.White, fontSize = 24.sp),
                    modifier = Modifier.fillMaxWidth().focusRequester(focus))
            }
        }
    }
}

@Composable
private fun TvSettings() {
    val prefs = WaveApp.prefs
    val player = WaveApp.player
    val lib = WaveApp.library
    val ctx = androidx.compose.ui.platform.LocalContext.current
    var confirmHistory by remember { mutableStateOf(false) }
    var refreshed by remember { mutableStateOf(false) }
    fun <T> next(list: List<T>, cur: T): T = list[(list.indexOf(cur) + 1) % list.size]
    val rates = listOf(0.8f, 1f, 1.2f, 1.5f, 1.75f, 2f)

    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(start = 48.dp, end = 48.dp, top = LocalTopInset.current, bottom = 60.dp)) {
        item { Text("Inställningar", fontSize = 40.sp, fontWeight = FontWeight.Bold, color = Color.White) }

        item { SettingsTitle("Appens språk") }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                for ((code, name) in listOf("sv" to "Svenska", "fi" to "Suomi", "en" to "English")) {
                    TvButton(name, null, primary = I18n.lang == code) { I18n.set(code) }
                }
            }
        }

        item { SettingsTitle("Uppspelning") }
        item { TvSettingRow("Hoppa bakåt", "${prefs.skipBack} s") { prefs.updateSkipBack(next(listOf(10, 15, 30), prefs.skipBack)) } }
        item { TvSettingRow("Hoppa framåt", "${prefs.skipForward} s") { prefs.updateSkipForward(next(listOf(15, 30, 45, 60), prefs.skipForward)) } }
        item {
            TvSettingRow("Hastighet", com.danielape.wave.ui.rateText(prefs.rate)) {
                val i = rates.indexOfFirst { kotlin.math.abs(it - prefs.rate) < 0.01f }
                player.setRate(rates[(i + 1) % rates.size])
            }
        }
        item {
            TvSettingRow("Spela nästa i kön automatiskt", tr(if (prefs.autoNext) "På" else "Av"), sub = "När ett avsnitt tar slut") {
                prefs.updateAutoNext(!prefs.autoNext)
            }
        }

        item { SettingsTitle("Bibliotek") }
        item {
            TvSettingRow("Uppdatera alla poddar", if (refreshed) tr("Uppdaterar…") else null) {
                lib.refreshAllAsync(); refreshed = true
            }
        }
        item {
            TvSettingRow(
                "Rensa lyssningshistorik",
                if (confirmHistory) tr("Tryck igen för att rensa") else null,
                color = if (confirmHistory) Color(0xFFFF6B6B) else Color.White,
            ) {
                if (confirmHistory) { lib.clearHistoryList(); confirmHistory = false } else confirmHistory = true
            }
        }

        item { SettingsTitle("Om") }
        item { TvSettingRow("Version", com.danielape.wave.ui.appVersion(ctx), focusable = false) {} }
        item {
            Text("Athena · The home of voices", fontSize = 18.sp, color = W.secondary, modifier = Modifier.padding(top = 30.dp))
        }
    }
}

@Composable
private fun SettingsTitle(text: String) {
    Text(text, fontSize = 24.sp, fontWeight = FontWeight.Bold, color = W.accent, modifier = Modifier.padding(top = 36.dp, bottom = 12.dp))
}

/** En rad i inställningarna: namnet till vänster, värdet till höger. Tryck byter till nästa värde. */
@Composable
private fun TvSettingRow(label: String, value: String?, sub: String? = null, color: Color = Color.White, focusable: Boolean = true, onClick: () -> Unit) {
    val row: @Composable (Boolean) -> Unit = { focused ->
        Row(
            Modifier.fillMaxWidth().background(if (focused) W.card2 else Color.White.copy(alpha = 0.05f)).padding(horizontal = 24.dp, vertical = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(Modifier.weight(1f)) {
                Text(label, fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = color)
                if (sub != null) Text(sub, fontSize = 16.sp, color = W.secondary)
            }
            if (value != null) androidx.compose.material3.Text(value, fontSize = 20.sp, fontWeight = FontWeight.Bold,
                color = if (focused) W.accent else Color.White.copy(alpha = 0.85f))
        }
    }
    if (focusable) {
        TvClickable(onClick, Modifier.fillMaxWidth().padding(vertical = 4.dp), focusScale = 1.01f) { focused -> row(focused) }
    } else {
        Box(Modifier.fillMaxWidth().padding(vertical = 4.dp).clip(RoundedCornerShape(14.dp))) { row(false) }
    }
}

// ---------- Spelaren (som Spotify på tv: omslag och titel, tidslinje och knappar längst ner) ----------

@Composable
private fun TvPlayer() {
    val player = WaveApp.player
    val prefs = WaveApp.prefs
    val e = player.current ?: return
    val lib = WaveApp.library
    val context = androidx.compose.ui.platform.LocalContext.current
    val pod = lib.subscriptions.firstOrNull { it.feedUrl == e.podcastFeed } ?: WaveApp.catalog.all.firstOrNull { it.feedUrl == e.podcastFeed }
    val chapters = if (pod?.isAudiobook == true) lib.episodesByFeed[e.podcastFeed]?.reversed() ?: emptyList() else emptyList()
    val chapterIndex = chapters.indexOfFirst { it.id == e.id }
    val playFocus = remember { FocusRequester() }
    LaunchedEffect(e.id) { kotlinx.coroutines.delay(100); runCatching { playFocus.requestFocus() } }
    var now by remember { mutableStateOf(System.currentTimeMillis()) }
    LaunchedEffect(player.sleepEnd) { while (player.sleepEnd != null) { now = System.currentTimeMillis(); kotlinx.coroutines.delay(1000) } }
    // Bakgrunden får omslagets färg
    var tint by remember { mutableStateOf<Color?>(null) }
    LaunchedEffect(e.artworkUrl) { tint = com.danielape.wave.ui.artTint(context, e.artworkUrl) }
    val bg by androidx.compose.animation.animateColorAsState(tint ?: W.navy, label = "tint")

    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(bg, bg.copy(alpha = 0.55f).compositeOver(Color.Black), Color.Black)))) {
        Column(Modifier.fillMaxSize().padding(horizontal = 80.dp, vertical = 48.dp)) {
            // Överst: varifrån det spelas
            Text("SPELAS FRÅN", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Color.White.copy(alpha = 0.6f), letterSpacing = 2.sp)
            androidx.compose.material3.Text(e.podcastTitle, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White, maxLines = 1)

            // Mitten: omslag och titel
            Row(Modifier.weight(1f).fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Artwork(e.artworkUrl, 340.dp, 10.dp)
                Spacer(Modifier.width(56.dp))
                Column(Modifier.weight(1f)) {
                    androidx.compose.material3.Text(e.title, fontSize = 44.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 3,
                        overflow = TextOverflow.Ellipsis, lineHeight = 50.sp)
                    androidx.compose.material3.Text(e.podcastTitle, fontSize = 24.sp, color = Color.White.copy(alpha = 0.7f), maxLines = 1,
                        modifier = Modifier.padding(top = 12.dp))
                    if (chapterIndex >= 0) {
                        Text(tr("Kapitel ${chapterIndex + 1} av ${chapters.size}"), fontSize = 20.sp, fontWeight = FontWeight.SemiBold,
                            color = W.accent, modifier = Modifier.padding(top = 10.dp))
                    }
                }
            }

            // Tidslinje över hela bredden
            val dur = player.duration
            val pos = player.position
            Box(Modifier.fillMaxWidth().height(5.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.25f))) {
                Box(Modifier.fillMaxWidth(if (dur > 0) (pos / dur).toFloat().coerceIn(0f, 1f) else 0f).height(5.dp).background(Color.White))
            }
            Row(Modifier.fillMaxWidth().padding(top = 8.dp)) {
                androidx.compose.material3.Text(clock(pos), fontSize = 16.sp, color = Color.White.copy(alpha = 0.7f), modifier = Modifier.weight(1f))
                androidx.compose.material3.Text("-" + clock(maxOf(0.0, dur - pos)), fontSize = 16.sp, color = Color.White.copy(alpha = 0.7f))
            }

            // Knappar i mitten längst ner: hastighet, bakåt, spela, framåt, sovtimer
            Row(Modifier.fillMaxWidth().padding(top = 14.dp), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                val rates = listOf(1f, 1.2f, 1.5f, 1.75f, 2f, 0.8f)
                PlayerTextButton(com.danielape.wave.ui.rateText(prefs.rate), active = kotlin.math.abs(prefs.rate - 1f) > 0.01f) {
                    val i = rates.indexOfFirst { kotlin.math.abs(it - prefs.rate) < 0.01f }
                    player.setRate(rates[(i + 1) % rates.size])
                }
                Spacer(Modifier.width(36.dp))
                PlayerIcon(Icons.Rounded.Replay, "Bakåt ${prefs.skipBack} sekunder") { player.skip(-prefs.skipBack) }
                Spacer(Modifier.width(28.dp))
                PlayerIcon(if (player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, if (player.isPlaying) "Pausa" else "Spela",
                    big = true, focusRequester = playFocus) { player.toggle() }
                Spacer(Modifier.width(28.dp))
                PlayerIcon(Icons.Rounded.Forward30, "Framåt ${prefs.skipForward} sekunder") { player.skip(prefs.skipForward) }
                Spacer(Modifier.width(36.dp))
                val end = player.sleepEnd
                val sleepActive = end != null || player.sleepAtEpisodeEnd
                PlayerTextButton(
                    when {
                        end != null -> clock(maxOf(0L, end - now) / 1000.0)
                        player.sleepAtEpisodeEnd -> tr("Avsnittets slut")
                        else -> tr("Sovtimer")
                    },
                    icon = Icons.Rounded.Bedtime, active = sleepActive,
                ) {
                    // Bläddrar: av → 15 → 30 → 60 min → avsnittets slut → av
                    when {
                        player.sleepAtEpisodeEnd -> player.setSleep(null)
                        end == null -> player.setSleep(15)
                        end - now < 16 * 60_000 -> player.setSleep(30)
                        end - now < 31 * 60_000 -> player.setSleep(60)
                        else -> player.setSleepAtEpisodeEnd()
                    }
                }
                if (chapterIndex >= 0 && chapterIndex + 1 < chapters.size) {
                    Spacer(Modifier.width(20.dp))
                    PlayerTextButton(tr("Nästa kapitel"), icon = null) { player.play(chapters[chapterIndex + 1]) }
                }
            }
        }
    }
}

/** Rund ikonknapp utan ram; den markerade får en vit cirkel, spela-knappen är alltid vit */
@Composable
private fun PlayerIcon(icon: ImageVector, desc: String, big: Boolean = false, focusRequester: FocusRequester? = null, onClick: () -> Unit) {
    val size = if (big) 84.dp else 64.dp
    TvClickable(onClick, Modifier.size(size), shape = CircleShape, focusScale = 1.1f, focusRequester = focusRequester) { focused ->
        Box(
            Modifier.fillMaxSize().background(
                when {
                    big -> if (focused) W.accent else Color.White
                    focused -> Color.White
                    else -> Color.Transparent
                }
            ),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, desc, tint = if (big || focused) Color.Black else Color.White, modifier = Modifier.size(if (big) 48.dp else 38.dp))
        }
    }
}

/** Liten textknapp (hastighet, sovtimer, nästa kapitel) */
@Composable
private fun PlayerTextButton(text: String, icon: ImageVector? = null, active: Boolean = false, onClick: () -> Unit) {
    TvClickable(onClick, shape = CircleShape, focusScale = 1.06f) { focused ->
        Row(
            Modifier.background(if (focused) Color.White else Color.White.copy(alpha = 0.1f)).padding(horizontal = 20.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val fg = if (focused) Color.Black else if (active) W.accent else Color.White
            if (icon != null) { Icon(icon, null, tint = fg, modifier = Modifier.size(22.dp)); Spacer(Modifier.width(8.dp)) }
            androidx.compose.material3.Text(text, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = fg, maxLines = 1)
        }
    }
}

/** Bakgrund av omslaget utan blur (tungt för tv:ns grafikchip): en liten bild uppförstorad blir mjuk av sig själv */
@Composable
private fun TvBackdrop(url: String?, modifier: Modifier = Modifier, dim: Float = 0.55f) {
    Box(modifier.background(W.card)) {
        if (url != null) SmartImage(url, 100f, Modifier.fillMaxSize().graphicsLayer { alpha = 0.9f })
        Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = dim + 0.15f)))
    }
}

/** Raderna på Hem räknas fram i bakgrunden (språkgissning för ~2000 poddar tar tid), så att starten inte hackar */
private class HomeRows(
    val popular: List<Podcast> = emptyList(),
    val books: List<Podcast> = emptyList(),
    val byLang: Map<String, List<Podcast>> = emptyMap(),
    val cont: List<Episode> = emptyList(),
)

/**
 * Som på Google TV: det markerade hamnar alltid på samma ställe (en tredjedel in), i stället för att listan
 * rycker lite fram och tillbaka varje gång man flyttar markeringen. Gäller både rader och listan uppifrån och ned.
 */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
private object PivotScroll : androidx.compose.foundation.gestures.BringIntoViewSpec {
    // Mjuk, jämn glidning (i stället för fjädern som studsar lite)
    override val scrollAnimationSpec: androidx.compose.animation.core.AnimationSpec<Float> =
        androidx.compose.animation.core.tween(durationMillis = 320, easing = androidx.compose.animation.core.CubicBezierEasing(0.2f, 0f, 0f, 1f))

    override fun calculateScrollDistance(offset: Float, size: Float, containerSize: Float): Float {
        val target = containerSize * 0.3f
        val start = if (size <= containerSize && containerSize - target < size) containerSize - size else target
        return offset - start
    }
}
