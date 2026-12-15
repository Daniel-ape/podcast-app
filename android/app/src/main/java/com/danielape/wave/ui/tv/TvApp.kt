@file:OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class, androidx.compose.ui.ExperimentalComposeUiApi::class)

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
import androidx.compose.material.icons.rounded.Bluetooth
import androidx.compose.material.icons.rounded.Cast
import androidx.compose.material.icons.rounded.CastConnected
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.Speaker
import androidx.compose.material.icons.rounded.Tv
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
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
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
import androidx.compose.ui.draw.blur
import androidx.compose.animation.togetherWith
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.focus.focusRestorer
import androidx.compose.foundation.focusGroup
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.asImageBitmap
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
import com.danielape.wave.ui.screenBackground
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

/** Bara för testbilderna: öppna enhetslistan i spelaren */
private var showDevicesShot by mutableStateOf(false)

/** Det som öppnats ovanpå en sektion: en podd/bok eller en topplista */
/** Det som visas just nu: hur djupt man är, vad som är öppnat och vilken flik */
private data class Screen(val depth: Int, val detail: Detail?, val section: Section)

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
    // Innehållet byggs först när uppstartsanimationen nästan är klar, så att animationen går jämnt
    // (annars byggdes Hem med alla rader och bilder samtidigt som ugglan ritades, och båda hackade)
    var contentReady by remember { mutableStateOf(com.danielape.wave.ui.Nav.splashDone) }
    LaunchedEffect(Unit) { if (!contentReady) { kotlinx.coroutines.delay(2000); contentReady = true } }
    var query by remember { mutableStateOf("") }

    // Fokus: innehållet är en grupp som man kan hoppa in i från menyn (pil ned),
    // och som får fokus när en ny sida öppnas (annars "fastnar" fjärrkontrollen)
    val contentFocus = remember { FocusRequester() }
    val dockFocus = remember { FocusRequester() }
    LaunchedEffect(stack.size, showPlayer, contentReady) {
        if (!showPlayer) {
            // Vänta tills animationen mellan sidorna är klar, annars kunde markeringen hamna på sidan som försvinner
            kotlinx.coroutines.delay(320)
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
            "chart" -> {
                var waited = 0
                TopCharts.refresh()
                while (TopCharts.lists.values.all { it.isEmpty() } && waited < 60) { kotlinx.coroutines.delay(500); waited++ }
                TopCharts.countries.firstOrNull { !TopCharts.lists[it.code].isNullOrEmpty() }?.let { stack.add(Detail.Chart(it.code)) }
            }
            "devices", "playerfocus" -> {
                val c = WaveApp.catalog
                var waited = 0
                while (c.podcasts.isEmpty() && waited < 60) { kotlinx.coroutines.delay(500); waited++ }
                val p = c.featured.firstOrNull() ?: c.podcasts.firstOrNull()
                if (p != null) WaveApp.library.refresh(p)?.episodes?.firstOrNull()?.let { e ->
                    player.play(e); kotlinx.coroutines.delay(3000); player.pause(); showPlayer = true
                    if (shot == "devices") { kotlinx.coroutines.delay(1500); showDevicesShot = true }
                }
            }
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

    // När man håller in en pil skickar fjärrkontrollen fler tryck än listan hinner med. De köades upp och
    // listan fortsatte bläddra efter att man släppt. Nu släpps bara ett upprepat tryck igenom var 110:e ms.
    val lastMove = remember { longArrayOf(0L) }
    Box(
        Modifier.fillMaxSize().screenBackground().onPreviewKeyEvent { ev ->
            if (ev.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
            val native = ev.nativeKeyEvent
            when (native.keyCode) {
                KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_DPAD_LEFT, KeyEvent.KEYCODE_DPAD_RIGHT -> {
                    val now = android.os.SystemClock.uptimeMillis()
                    if (native.repeatCount > 0 && now - lastMove[0] < 110) return@onPreviewKeyEvent true
                    lastMove[0] = now
                    return@onPreviewKeyEvent false
                }
            }
            // Mediaknapparna på fjärrkontrollen
            when (native.keyCode) {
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
                    // Tillbaka från spelaren hamnar markeringen där man var. Medan spelaren är öppen går det inte
                    // att flytta markeringen hit bakom den (då "fastnade" man på något osynligt).
                    .focusRestorer()
                    .focusProperties { enter = { if (showPlayer) FocusRequester.Cancel else FocusRequester.Default } }
                    .focusGroup(),
            ) {
                // Animation när man öppnar något: en podd eller topplista glider in från höger och tonar fram,
                // Tillbaka glider åt andra hållet. Byte av flik i menyn tonar bara över.
                if (contentReady) androidx.compose.animation.AnimatedContent(
                    targetState = Screen(stack.size, stack.lastOrNull(), section),
                    transitionSpec = {
                        val spec = androidx.compose.animation.core.tween<androidx.compose.ui.unit.IntOffset>(260, easing = androidx.compose.animation.core.FastOutSlowInEasing)
                        val fade = androidx.compose.animation.core.tween<Float>(220)
                        when {
                            targetState.depth > initialState.depth ->
                                (androidx.compose.animation.slideInHorizontally(spec) { it / 12 } + androidx.compose.animation.fadeIn(fade) +
                                    androidx.compose.animation.scaleIn(androidx.compose.animation.core.tween(260), initialScale = 0.98f)) togetherWith
                                    (androidx.compose.animation.slideOutHorizontally(spec) { -it / 20 } + androidx.compose.animation.fadeOut(androidx.compose.animation.core.tween(160)))
                            targetState.depth < initialState.depth ->
                                (androidx.compose.animation.slideInHorizontally(spec) { -it / 20 } + androidx.compose.animation.fadeIn(fade)) togetherWith
                                    (androidx.compose.animation.slideOutHorizontally(spec) { it / 12 } + androidx.compose.animation.fadeOut(androidx.compose.animation.core.tween(160)))
                            else -> androidx.compose.animation.fadeIn(fade) togetherWith androidx.compose.animation.fadeOut(androidx.compose.animation.core.tween(140))
                        }
                    },
                    contentKey = { "${it.depth}|${it.detail}|${if (it.detail == null) it.section else ""}" },
                    label = "screen",
                ) { sc ->
                    when (val d = sc.detail) {
                        is Detail.Pod -> TvPodcastScreen(d.p, ::playAndOpen)
                        is Detail.Chart -> TvChartScreen(d.code, ::open)
                        null -> when (sc.section) {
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
        }
        TopDock(section, nowPlaying = player.current != null, onSelect = { section = it; stack.clear() }, onPlayer = { showPlayer = true },
            down = contentFocus,
            modifier = Modifier.align(Alignment.TopCenter).focusRequester(dockFocus)
                .focusProperties { enter = { if (showPlayer) FocusRequester.Cancel else FocusRequester.Default } }
                .focusGroup())
        // Spelaren glider upp och tonar fram, och glider ner när den stängs
        androidx.compose.animation.AnimatedVisibility(
            visible = showPlayer && player.current != null,
            enter = androidx.compose.animation.fadeIn(androidx.compose.animation.core.tween(220)) +
                androidx.compose.animation.slideInVertically(androidx.compose.animation.core.tween(280, easing = androidx.compose.animation.core.FastOutSlowInEasing)) { it / 10 },
            exit = androidx.compose.animation.fadeOut(androidx.compose.animation.core.tween(180)) +
                androidx.compose.animation.slideOutVertically(androidx.compose.animation.core.tween(220)) { it / 10 },
        ) {
            TvPlayer(onOpenPodcast = { p -> showPlayer = false; stack.add(Detail.Pod(p)) })
        }

        // Samma uppstartsanimation som i mobilappen (ugglan som öppnar ögonen), en gång per start
        if (!com.danielape.wave.ui.Nav.splashDone) {
            com.danielape.wave.ui.SplashScreen(lite = true) { com.danielape.wave.ui.Nav.splashDone = true }
        }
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
        androidx.compose.animation.core.tween(durationMillis = 120, easing = androidx.compose.animation.core.FastOutSlowInEasing), label = "focus")
    Box(
        modifier
            .graphicsLayer { scaleX = s; scaleY = s }
            .then(if (focusRequester != null) Modifier.focusRequester(focusRequester) else Modifier)
            .clip(shape)
            .then(if (focused) Modifier.border(3.dp, Color.White, shape) else Modifier)
            .clickable(interactionSource = src, indication = null, onClick = onClick),
    ) { content(focused) }
}

@Composable
private fun RowTitle(text: String) {
    Text(text, fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Color.White,
        modifier = Modifier.padding(start = 48.dp, top = 26.dp, bottom = 0.dp))
}

/** Knapp med ikon och text (Spela, Följ …) */
@Composable
private fun TvButton(text: String, icon: ImageVector?, primary: Boolean = false, focusRequester: FocusRequester? = null, onClick: () -> Unit) {
    TvClickable(onClick, shape = CircleShape, focusScale = 1.08f, focusRequester = focusRequester) { focused ->
        Row(
            // Som Spotify på tv: markerad knapp blir vit med svart text
            Modifier.background(when { focused -> Color.White; primary -> W.accent; else -> Color.White.copy(alpha = 0.12f) })
                .padding(horizontal = 30.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val fg = when { focused -> Color.Black; primary -> W.onAccent; else -> Color.White }
            if (icon != null) { Icon(icon, null, tint = fg, modifier = Modifier.size(28.dp)); Spacer(Modifier.width(10.dp)) }
            Text(text, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = fg)
        }
    }
}

/** Kort som på Spotify/YouTube på tv: omslaget får en vit ram när det är markerat och namnet lyser upp */
@Composable
private fun PodcastCard(p: Podcast, size: Dp = 200.dp, onClick: () -> Unit) {
    var focused by remember { mutableStateOf(false) }
    Column(Modifier.width(size)) {
        TvClickable(onClick, Modifier.onFocusChanged { focused = it.isFocused }, shape = RoundedCornerShape(10.dp), focusScale = 1.06f) {
            Artwork(p.artworkUrl, size, 10.dp)
        }
        androidx.compose.material3.Text(p.title, fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
            color = if (focused) Color.White else Color.White.copy(alpha = 0.78f), maxLines = 1,
            overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(top = 12.dp))
        androidx.compose.material3.Text(p.author, fontSize = 15.sp, color = if (focused) Color.White.copy(alpha = 0.7f) else W.secondary,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun PodcastRow(title: String, pods: List<Podcast>, onOpen: (Podcast) -> Unit) {
    if (pods.isEmpty()) return
    RowTitle(title)
    LazyRow(contentPadding = PaddingValues(horizontal = 48.dp, vertical = 16.dp), horizontalArrangement = Arrangement.spacedBy(28.dp)) {
        items(pods, key = { it.feedUrl }) { p -> PodcastCard(p) { onOpen(p) } }
    }
}

@Composable
private fun EpisodeCard(e: Episode, onPlay: (Episode) -> Unit) {
    val lib = WaveApp.library
    val d = e.duration ?: 0.0
    val pos = lib.position(e)
    Column(Modifier.width(400.dp)) {
        TvClickable({ onPlay(e) }, shape = RoundedCornerShape(12.dp), focusScale = 1.04f) { focused ->
            // Markerat kort blir vitt med svart text, som i Spotify på tv
            Row(Modifier.background(if (focused) Color.White else Color.White.copy(alpha = 0.07f)).padding(12.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Artwork(e.artworkUrl, 100.dp, 8.dp)
                Spacer(Modifier.width(16.dp))
                Column(Modifier.weight(1f)) {
                    androidx.compose.material3.Text(e.podcastTitle, fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                        color = if (focused) Color.Black.copy(alpha = 0.6f) else W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    androidx.compose.material3.Text(e.title, fontSize = 18.sp, fontWeight = FontWeight.Bold,
                        color = if (focused) Color.Black else Color.White, maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 22.sp)
                    if (d > 0) {
                        Row(Modifier.padding(top = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                            Box(Modifier.weight(1f).height(4.dp).clip(CircleShape).background(if (focused) Color.Black.copy(alpha = 0.15f) else Color.White.copy(alpha = 0.18f))) {
                                Box(Modifier.fillMaxWidth((pos / d).toFloat().coerceIn(0f, 1f)).height(4.dp).background(if (focused) Color.Black else W.accent))
                            }
                            Spacer(Modifier.width(10.dp))
                            androidx.compose.material3.Text(tr("${((d - pos) / 60).toInt().coerceAtLeast(1)} min kvar"), fontSize = 13.sp,
                                color = if (focused) Color.Black.copy(alpha = 0.6f) else W.secondary, maxLines = 1)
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
    LazyRow(contentPadding = PaddingValues(horizontal = 48.dp, vertical = 16.dp), horizontalArrangement = Arrangement.spacedBy(28.dp)) {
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
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 60.dp)) {
        // Plats för den svävande menyn högst upp
        item(key = "top") {
            // Hälsning högst upp, som Spotify på tv
            Column(Modifier.padding(start = 48.dp, top = LocalTopInset.current - 12.dp, bottom = 2.dp)) {
                val h = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
                Text(when { h < 5 -> "God natt"; h < 10 -> "God morgon"; h < 17 -> "Hej"; else -> "God kväll" },
                    fontSize = 40.sp, fontWeight = FontWeight.Black, color = Color.White)
                Text("Vad vill du lyssna på?", fontSize = 18.sp, color = W.secondary)
            }
        }
        val cont = rows.cont
        if (cont.isNotEmpty()) item(key = "cont") {
            RowTitle("Fortsätt lyssna")
            LazyRow(contentPadding = PaddingValues(horizontal = 48.dp, vertical = 16.dp), horizontalArrangement = Arrangement.spacedBy(28.dp)) {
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

/** Topplistan ser ut som poddsidan: omslag och info står still till vänster, placeringarna bläddras till höger */
@Composable
private fun TvChartScreen(code: String, onOpen: (Podcast) -> Unit) {
    val chart = TopCharts.countries.first { it.code == code }
    val list = TopCharts.lists[code] ?: emptyList()
    val first = remember { FocusRequester() }
    LaunchedEffect(code, list.isNotEmpty()) { kotlinx.coroutines.delay(150); runCatching { first.requestFocus() } }
    Row(
        Modifier.fillMaxSize()
            .background(Brush.horizontalGradient(listOf(W.accent.copy(alpha = 0.16f), Color.Transparent)))
            .padding(start = 56.dp, end = 40.dp, top = LocalTopInset.current, bottom = 24.dp),
    ) {
        Column(Modifier.width(380.dp).fillMaxHeight().padding(end = 36.dp)) {
            ChartCover(chart, 240.dp)
            Text("TOPPLISTA", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = W.accent,
                letterSpacing = 2.sp, modifier = Modifier.padding(top = 18.dp))
            Text(chart.title, fontSize = 30.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 2,
                overflow = TextOverflow.Ellipsis, lineHeight = 35.sp, modifier = Modifier.padding(top = 4.dp))
            Text("Från Apple Podcasts", fontSize = 17.sp, color = Color.White.copy(alpha = 0.7f), modifier = Modifier.padding(top = 4.dp))
            if (list.isNotEmpty()) Text(tr("${list.size} poddar"), fontSize = 15.sp, color = W.secondary, modifier = Modifier.padding(top = 4.dp))
            Spacer(Modifier.weight(1f))
            list.firstOrNull()?.let { top ->
                TvButton("Visa nummer 1", null, primary = true) { onOpen(top) }
            }
        }
        Column(Modifier.weight(1f).fillMaxHeight()) {
            Text("Placering", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Color.White,
                modifier = Modifier.padding(bottom = 12.dp, start = 4.dp))
            if (list.isEmpty()) Text("Laddar …", fontSize = 18.sp, color = W.secondary, modifier = Modifier.padding(start = 4.dp))
            LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(4.dp)) {
                itemsIndexed(list, key = { i, _ -> "rank$i" }) { i, p ->
                    TvClickable({ onOpen(p) }, Modifier.fillMaxWidth().padding(vertical = 3.dp), focusScale = 1.015f,
                        focusRequester = if (i == 0) first else null) { focused ->
                        Row(
                            Modifier.fillMaxWidth().background(if (focused) Color.White else Color.White.copy(alpha = 0.06f))
                                .padding(horizontal = 18.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            androidx.compose.material3.Text("${i + 1}", fontSize = 20.sp, fontWeight = FontWeight.Black,
                                color = if (focused) Color.Black else if (i < 3) W.accent else W.secondary, modifier = Modifier.width(48.dp))
                            Artwork(p.artworkUrl, 56.dp, 8.dp)
                            Spacer(Modifier.width(16.dp))
                            Column(Modifier.weight(1f)) {
                                androidx.compose.material3.Text(p.title, fontSize = 18.sp, fontWeight = FontWeight.SemiBold,
                                    color = if (focused) Color.Black else Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                androidx.compose.material3.Text(p.author, fontSize = 15.sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
                                    color = if (focused) Color.Black.copy(alpha = 0.6f) else W.secondary)
                            }
                        }
                    }
                }
            }
        }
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
            .background(Brush.horizontalGradient(listOf(bg.copy(alpha = 0.45f), Color.Transparent)))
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
            LazyRow(contentPadding = PaddingValues(horizontal = 48.dp, vertical = 16.dp), horizontalArrangement = Arrangement.spacedBy(28.dp)) {
                items(cont, key = { it.id }) { EpisodeCard(it, onPlay) }
            }
        }
        if (lib.queue.isNotEmpty()) item {
            RowTitle("Härnäst")
            LazyRow(contentPadding = PaddingValues(horizontal = 48.dp, vertical = 16.dp), horizontalArrangement = Arrangement.spacedBy(28.dp)) {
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
private fun TvPlayer(onOpenPodcast: (Podcast) -> Unit) {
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
    var showDevices by remember { mutableStateOf(false) }
    BackHandler(enabled = showDevices) { showDevices = false }
    LaunchedEffect(showDevicesShot) { if (showDevicesShot) { showDevices = true; showDevicesShot = false } }
    // När enhetslistan stängs försvinner det som var markerat – flytta markeringen tillbaka till spela-knappen,
    // annars gick det inte att trycka på något längre
    var devicesWasOpen by remember { mutableStateOf(false) }
    LaunchedEffect(showDevices) {
        if (showDevices) devicesWasOpen = true
        else if (devicesWasOpen) { kotlinx.coroutines.delay(60); runCatching { playFocus.requestFocus() } }
    }

    // Markeringen stannar i spelaren tills man stänger den med Tillbaka
    Box(Modifier.fillMaxSize().background(bg.copy(alpha = 0.6f).compositeOver(Color.Black))
        .focusProperties { exit = { FocusRequester.Cancel } }.focusGroup()) {
        // Bakgrunden är alltid omslaget, suddigt och uppförstorat, med en mörk ton så att texten syns
        val blurred = rememberBlurredArt(e.artworkUrl)
        androidx.compose.animation.Crossfade(blurred, Modifier.fillMaxSize(), androidx.compose.animation.core.tween(500), label = "bg") { bmp ->
            // Omslaget suddas i förväg (i bakgrunden) och ritas med mjuk uppskalning, så att det inte blir pixligt
            if (bmp != null) androidx.compose.foundation.Image(
                bmp, null, Modifier.fillMaxSize(),
                contentScale = androidx.compose.ui.layout.ContentScale.Crop,
                filterQuality = androidx.compose.ui.graphics.FilterQuality.High,
            )
        }
        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.35f), Color.Black.copy(alpha = 0.5f), Color.Black.copy(alpha = 0.85f)))))
        Column(Modifier.fillMaxSize().padding(horizontal = 80.dp, vertical = 48.dp)) {
            // Överst: varifrån det spelas
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("SPELAS FRÅN", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Color.White.copy(alpha = 0.6f), letterSpacing = 2.sp)
                    androidx.compose.material3.Text(e.podcastTitle, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White, maxLines = 1)
                }
            }

            // Mitten: omslag och titel
            Row(Modifier.weight(1f).fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.shadow(36.dp, RoundedCornerShape(12.dp)).clip(RoundedCornerShape(12.dp))) {
                    Artwork(e.artworkUrl, 380.dp, 12.dp)
                }
                Spacer(Modifier.width(64.dp))
                Column(Modifier.weight(1f)) {
                    androidx.compose.material3.Text(e.title, fontSize = 46.sp, fontWeight = FontWeight.Black, color = Color.White, maxLines = 3,
                        overflow = TextOverflow.Ellipsis, lineHeight = 52.sp)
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
            // Tidslinjen går att markera: vänster/höger spolar 10 sekunder
            val barSrc = remember { MutableInteractionSource() }
            val barFocused by barSrc.collectIsFocusedAsState()
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            androidx.compose.material3.Text(clock(pos), fontSize = 16.sp, color = Color.White.copy(alpha = 0.75f),
                modifier = Modifier.width(84.dp))
            Box(
                Modifier.weight(1f).height(24.dp)
                    .onPreviewKeyEvent { ev ->
                        if (ev.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
                        when (ev.nativeKeyEvent.keyCode) {
                            KeyEvent.KEYCODE_DPAD_LEFT -> { player.skip(-10); true }
                            KeyEvent.KEYCODE_DPAD_RIGHT -> { player.skip(10); true }
                            else -> false
                        }
                    }
                    .clickable(interactionSource = barSrc, indication = null) { player.toggle() },
                contentAlignment = Alignment.CenterStart,
            ) {
                val h = if (barFocused) 9.dp else 5.dp
                val frac = if (dur > 0) (pos / dur).toFloat().coerceIn(0f, 1f) else 0f
                Box(Modifier.fillMaxWidth().height(h).clip(CircleShape).background(Color.White.copy(alpha = 0.25f))) {
                    Box(Modifier.fillMaxWidth(frac).height(h).background(Color.White))
                }
            }
            androidx.compose.material3.Text("-" + clock(maxOf(0.0, dur - pos)), fontSize = 16.sp, color = Color.White.copy(alpha = 0.75f),
                textAlign = androidx.compose.ui.text.style.TextAlign.End, modifier = Modifier.width(84.dp))
            }
            Box(Modifier.fillMaxWidth().height(20.dp), contentAlignment = Alignment.Center) {
                if (barFocused) Text("Spola med vänster och höger", fontSize = 14.sp, color = Color.White.copy(alpha = 0.8f))
            }

            // Alla knappar längst ner: följ, visa podden och hastighet till vänster, uppspelningen i mitten,
            // sovtimer och Lyssna på till höger. Kapitelknapparna (ljudböcker) sitter runt bakåt/framåt.
            Row(Modifier.fillMaxWidth().padding(top = 14.dp), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                if (pod != null) {
                    val following = lib.isSubscribed(pod.feedUrl)
                    PlayerTextButton("", icon = if (following) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder, active = following,
                        desc = tr(if (following) "Följer" else "Följ")) { lib.toggleSubscription(pod) }
                    Spacer(Modifier.width(14.dp))
                    PlayerTextButton(tr(if (pod.isAudiobook) "Visa boken" else "Visa podden"), icon = Icons.AutoMirrored.Rounded.LibraryBooks) {
                        onOpenPodcast(pod)
                    }
                    Spacer(Modifier.width(14.dp))
                }
                val rates = listOf(1f, 1.2f, 1.5f, 1.75f, 2f, 0.8f)
                PlayerTextButton(com.danielape.wave.ui.rateText(prefs.rate), active = kotlin.math.abs(prefs.rate - 1f) > 0.01f) {
                    val i = rates.indexOfFirst { kotlin.math.abs(it - prefs.rate) < 0.01f }
                    player.setRate(rates[(i + 1) % rates.size])
                }
                Spacer(Modifier.width(28.dp))
                if (chapterIndex > 0) {
                    PlayerIcon(Icons.Rounded.SkipPrevious, tr("Förra kapitlet")) { player.play(chapters[chapterIndex - 1]) }
                    Spacer(Modifier.width(16.dp))
                }
                PlayerIcon(Icons.Rounded.Replay, "Bakåt ${prefs.skipBack} sekunder") { player.skip(-prefs.skipBack) }
                Spacer(Modifier.width(20.dp))
                PlayerIcon(if (player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, if (player.isPlaying) "Pausa" else "Spela",
                    big = true, focusRequester = playFocus) { player.toggle() }
                Spacer(Modifier.width(20.dp))
                PlayerIcon(Icons.Rounded.Forward30, "Framåt ${prefs.skipForward} sekunder") { player.skip(prefs.skipForward) }
                if (chapterIndex >= 0 && chapterIndex + 1 < chapters.size) {
                    Spacer(Modifier.width(16.dp))
                    PlayerIcon(Icons.Rounded.SkipNext, tr("Nästa kapitel")) { player.play(chapters[chapterIndex + 1]) }
                }
                Spacer(Modifier.width(28.dp))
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
                Spacer(Modifier.width(14.dp))
                PlayerTextButton(tr(if (player.isCasting) "Chromecast" else "Lyssna på"),
                    icon = if (player.isCasting) Icons.Rounded.CastConnected else Icons.Rounded.Speaker, active = player.isCasting) {
                    showDevices = true
                }
            }
        }
        if (showDevices) TvDeviceSheet { showDevices = false }
    }
}

/**
 * Välj var ljudet ska spelas: tv:n själv, en Chromecast eller Google Home på samma wifi,
 * eller Bluetooth-hörlurar och högtalare (öppnar tv:ns Bluetooth-inställningar).
 */
@Composable
private fun TvDeviceSheet(onClose: () -> Unit) {
    val context = androidx.compose.ui.platform.LocalContext.current
    val player = WaveApp.player
    val cast = remember { com.danielape.wave.Cast.context(context) }
    val router = remember { androidx.mediarouter.media.MediaRouter.getInstance(context) }
    val selector = remember { cast?.mergedSelector ?: androidx.mediarouter.media.MediaRouteSelector.EMPTY }
    var routes by remember { mutableStateOf(listOf<androidx.mediarouter.media.MediaRouter.RouteInfo>()) }
    var selectedId by remember { mutableStateOf(router.selectedRoute.id) }
    androidx.compose.runtime.DisposableEffect(Unit) {
        fun update() {
            routes = router.routes.filter { !it.isDefault && it.isEnabled && it.matchesSelector(selector) }
            selectedId = router.selectedRoute.id
        }
        val cb = object : androidx.mediarouter.media.MediaRouter.Callback() {
            override fun onRouteAdded(r: androidx.mediarouter.media.MediaRouter, route: androidx.mediarouter.media.MediaRouter.RouteInfo) = update()
            override fun onRouteRemoved(r: androidx.mediarouter.media.MediaRouter, route: androidx.mediarouter.media.MediaRouter.RouteInfo) = update()
            override fun onRouteChanged(r: androidx.mediarouter.media.MediaRouter, route: androidx.mediarouter.media.MediaRouter.RouteInfo) = update()
            override fun onRouteSelected(r: androidx.mediarouter.media.MediaRouter, route: androidx.mediarouter.media.MediaRouter.RouteInfo, reason: Int) = update()
            override fun onRouteUnselected(r: androidx.mediarouter.media.MediaRouter, route: androidx.mediarouter.media.MediaRouter.RouteInfo, reason: Int) = update()
        }
        router.addCallback(selector, cb, androidx.mediarouter.media.MediaRouter.CALLBACK_FLAG_PERFORM_ACTIVE_SCAN)
        update()
        onDispose { router.removeCallback(cb) }
    }
    // Namnet på Bluetooth-enheten som ljudet går till just nu, om någon
    val bluetooth = remember {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager
        am.getDevices(android.media.AudioManager.GET_DEVICES_OUTPUTS).firstOrNull {
            it.type == android.media.AudioDeviceInfo.TYPE_BLUETOOTH_A2DP || it.type == android.media.AudioDeviceInfo.TYPE_BLE_HEADSET ||
                it.type == android.media.AudioDeviceInfo.TYPE_BLE_SPEAKER
        }?.productName?.toString()
    }
    val first = remember { FocusRequester() }
    LaunchedEffect(Unit) { kotlinx.coroutines.delay(80); runCatching { first.requestFocus() } }

    Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.6f)).clickable(indication = null, interactionSource = remember { MutableInteractionSource() }) { onClose() }) {
        Column(
            Modifier.align(Alignment.CenterEnd).fillMaxHeight().width(460.dp)
                .background(Color(0xF20B1433))
                .border(1.dp, Color.White.copy(alpha = 0.08f))
                .padding(horizontal = 32.dp, vertical = 48.dp)
                .focusProperties { exit = { FocusRequester.Cancel } }
                .focusGroup(),
        ) {
            Text("Lyssna på", fontSize = 30.sp, fontWeight = FontWeight.Bold, color = Color.White)
            Text("Välj var ljudet ska spelas", fontSize = 16.sp, color = W.secondary, modifier = Modifier.padding(top = 4.dp, bottom = 20.dp))

            DeviceRow(if (bluetooth != null) tr("Den här TV:n") + " · " + bluetooth else tr("Den här TV:n"),
                if (bluetooth != null) Icons.Rounded.Headphones else Icons.Rounded.Tv, selected = !player.isCasting, focusRequester = first) {
                if (player.isCasting) cast?.sessionManager?.endCurrentSession(true)
                onClose()
            }
            routes.forEach { route ->
                val on = route.id == selectedId && player.isCasting
                androidx.compose.runtime.key(route.id) {
                    DeviceRow(route.name, if (on) Icons.Rounded.CastConnected else Icons.Rounded.Cast, selected = on) {
                        if (!on) route.select()
                        onClose()
                    }
                }
            }
            if (routes.isEmpty()) {
                Text("Letar efter Chromecast och Google Home på ditt wifi …", fontSize = 15.sp, color = W.secondary,
                    modifier = Modifier.padding(horizontal = 6.dp, vertical = 10.dp))
            }
            Spacer(Modifier.height(16.dp))
            DeviceRow(tr("Bluetooth-hörlurar och högtalare"), Icons.Rounded.Bluetooth, selected = false) {
                runCatching {
                    context.startActivity(android.content.Intent(android.provider.Settings.ACTION_BLUETOOTH_SETTINGS)
                        .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK))
                }
                onClose()
            }
        }
    }
}

@Composable
private fun DeviceRow(name: String, icon: ImageVector, selected: Boolean, focusRequester: FocusRequester? = null, onClick: () -> Unit) {
    TvClickable(onClick, Modifier.fillMaxWidth().padding(vertical = 4.dp), focusScale = 1.02f, focusRequester = focusRequester) { focused ->
        Row(
            Modifier.fillMaxWidth().background(if (focused) Color.White else Color.White.copy(alpha = 0.06f)).padding(horizontal = 18.dp, vertical = 16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val fg = if (focused) Color.Black else if (selected) W.accent else Color.White
            Icon(icon, null, tint = fg, modifier = Modifier.size(28.dp))
            Spacer(Modifier.width(16.dp))
            // Namnen är redan översatta (eller är enhetens eget namn), så de visas som de är
            androidx.compose.material3.Text(name, fontSize = 19.sp, fontWeight = FontWeight.SemiBold, color = fg, maxLines = 1,
                overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
            if (selected) Icon(Icons.Rounded.Check, null, tint = fg, modifier = Modifier.size(26.dp))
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
                    big -> Color.White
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
private fun PlayerTextButton(text: String, icon: ImageVector? = null, active: Boolean = false, desc: String? = null, onClick: () -> Unit) {
    TvClickable(onClick, shape = CircleShape, focusScale = 1.06f) { focused ->
        Row(
            Modifier.background(if (focused) Color.White else Color.White.copy(alpha = 0.1f))
                .padding(horizontal = if (text.isEmpty()) 14.dp else 20.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val fg = if (focused) Color.Black else if (active) W.accent else Color.White
            if (icon != null) Icon(icon, desc, tint = fg, modifier = Modifier.size(22.dp))
            if (icon != null && text.isNotEmpty()) Spacer(Modifier.width(8.dp))
            if (text.isNotEmpty()) androidx.compose.material3.Text(text, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = fg, maxLines = 1)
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
    // Snabb fjäder utan studs: följer direkt när man trycker och byter mål mjukt mitt i en rörelse
    // (en tween börjar om från noll varje gång, det kändes som att listan släpade efter)
    override val scrollAnimationSpec: androidx.compose.animation.core.AnimationSpec<Float> =
        androidx.compose.animation.core.spring(dampingRatio = 1f, stiffness = 1200f)

    override fun calculateScrollDistance(offset: Float, size: Float, containerSize: Float): Float {
        val horizontal = containerSize > 1000f   // allt är ritat 1280 enheter brett, listorna uppifrån och ned är ~720 höga
        // Stora rader (Hem, Podcast): flytta inte listan uppifrån och ned om raden redan syns bra.
        // Annars knuffades hela sidan lite upp och ned varje gång man bläddrade åt sidan – det var skakningen.
        if (!horizontal && size > containerSize * 0.2f && offset >= containerSize * 0.08f && offset + size <= containerSize * 0.96f) return 0f
        val target = if (horizontal) containerSize * 0.0375f else containerSize * 0.3f
        val start = if (size <= containerSize && containerSize - target < size) containerSize - size else target
        val d = offset - start
        // Små skillnader (avrundning) ger ingen rörelse alls
        return if (kotlin.math.abs(d) < 2f) 0f else d
    }
}

/**
 * Omslaget som en mjuk, suddig bild för spelarens bakgrund. Bilden hämtas liten, suddas med en enkel
 * box-blur några varv (snabbt på en liten bild, fungerar på alla tv-apparater) och skalas sedan upp mjukt.
 */
@Composable
private fun rememberBlurredArt(url: String?): androidx.compose.ui.graphics.ImageBitmap? {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val result by androidx.compose.runtime.produceState<androidx.compose.ui.graphics.ImageBitmap?>(blurCache[url], url) {
        if (url == null) { value = null; return@produceState }
        blurCache[url]?.let { value = it; return@produceState }
        value = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            runCatching {
                val req = coil.request.ImageRequest.Builder(ctx).data(url).size(96).allowHardware(false).build()
                val d = (coil.Coil.imageLoader(ctx).execute(req) as? coil.request.SuccessResult)?.drawable ?: return@runCatching null
                val src = (d as? android.graphics.drawable.BitmapDrawable)?.bitmap
                    ?: android.graphics.Bitmap.createBitmap(96, 96, android.graphics.Bitmap.Config.ARGB_8888).also { b ->
                        d.setBounds(0, 0, 96, 96); d.draw(android.graphics.Canvas(b))
                    }
                val small = android.graphics.Bitmap.createScaledBitmap(src, 48, 48, true).copy(android.graphics.Bitmap.Config.ARGB_8888, true)
                boxBlur(small, 4, 3)
                small.asImageBitmap()
            }.getOrNull()
        }?.also { blurCache[url] = it }
    }
    return result
}

private val blurCache = java.util.Collections.synchronizedMap(object : LinkedHashMap<String, androidx.compose.ui.graphics.ImageBitmap>(16, 0.75f, true) {
    override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, androidx.compose.ui.graphics.ImageBitmap>?) = size > 12
})

/** Box-blur på plats: radie r, ett antal varv (tre varv liknar en riktig gaussisk oskärpa) */
private fun boxBlur(b: android.graphics.Bitmap, r: Int, passes: Int) {
    val w = b.width; val h = b.height
    val px = IntArray(w * h); b.getPixels(px, 0, w, 0, 0, w, h)
    val tmp = IntArray(w * h)
    fun pass(src: IntArray, dst: IntArray, horizontal: Boolean) {
        val len = if (horizontal) w else h
        val lines = if (horizontal) h else w
        for (line in 0 until lines) {
            for (i in 0 until len) {
                var a = 0; var rr = 0; var g = 0; var bb = 0; var n = 0
                for (k in -r..r) {
                    val j = (i + k).coerceIn(0, len - 1)
                    val c = if (horizontal) src[line * w + j] else src[j * w + line]
                    a += c ushr 24; rr += (c shr 16) and 0xff; g += (c shr 8) and 0xff; bb += c and 0xff; n++
                }
                val v = ((a / n) shl 24) or ((rr / n) shl 16) or ((g / n) shl 8) or (bb / n)
                if (horizontal) dst[line * w + i] = v else dst[i * w + line] = v
            }
        }
    }
    repeat(passes) { pass(px, tmp, true); pass(tmp, px, false) }
    b.setPixels(px, 0, w, 0, 0, w, h)
}
