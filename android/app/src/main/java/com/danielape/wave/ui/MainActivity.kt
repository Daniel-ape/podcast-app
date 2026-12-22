package com.danielape.wave.ui

import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.runtime.remember
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.role
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Explore
import androidx.compose.material.icons.outlined.LibraryBooks
import androidx.compose.material.icons.outlined.AutoStories
import androidx.compose.material.icons.outlined.Podcasts
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material.icons.rounded.AutoStories
import android.Manifest
import android.os.Build
import android.os.Bundle
import kotlinx.coroutines.launch
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.animation.scaleIn
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.material.icons.rounded.Forward30
import androidx.compose.material.icons.rounded.LibraryBooks
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Episode
import com.danielape.wave.Podcast
import com.danielape.wave.WaveApp
import kotlinx.coroutines.delay

sealed interface Route {
    data class Pod(val podcast: Podcast) : Route
    data class Ep(val episode: Episode) : Route
    data object Settings : Route
    data object AppSettings : Route
    data object About : Route
    data class Info(val kind: String) : Route
    data object Login : Route
    data object Admin : Route
    data object AdminAdd : Route
    data class AdminEdit(val podcast: Podcast) : Route
    data object AdminMessage : Route
    data object AdminUsers : Route
    data class AdminOrder(val books: Boolean) : Route
    data object AdminStats : Route
    data object AdminTrash : Route
    data object Downloads : Route
    /** "Visa alla" för en rad: en kategori, eller ett språk (lang = "sv"/"fi"/"en", name = rubriken) */
    data class Category(val name: String, val books: Boolean = false, val lang: String? = null, val chart: String? = null) : Route
    data class LibPage(val kind: Int) : Route
    /** Egna källor: listan (kind = "metadata" eller "download"), en källa, bläddra/sök och en bok */
    data class Sources(val kind: String) : Route
    data class SourceDetail(val id: String) : Route
    data object SourceBrowse : Route
    data class SourceBookPage(val book: com.danielape.wave.SourceBook) : Route
    data object TorBoxSettings : Route
    data class TorBoxFiles(val torrentId: Int?, val link: String?, val book: com.danielape.wave.SourceBook) : Route
    data object MyTorBox : Route
    /** Upptäck: kategorierna som stora bildkort */
    data class Discover(val books: Boolean = false) : Route
}

object Nav {
    val stack = mutableStateListOf<Route>()
    var tab by mutableIntStateOf(0)
    var nowPlaying by mutableStateOf(false)
    var splashDone by mutableStateOf(false)

    fun push(r: Route) { stack.add(r) }
    fun pop() { if (stack.isNotEmpty()) stack.removeAt(stack.size - 1) }
    fun selectTab(i: Int) {
        if (tab == i) stack.clear()
        tab = i
        stack.clear()
    }
}

class MainActivity : ComponentActivity() {
    private var lastRefresh = 0L

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        handleLink(intent)
    }

    /** Länkar som öppnar appen: delade avsnitt (athena://play?f=…&e=…&t=…) och widgeten (athena://resume) */
    private fun handleLink(intent: android.content.Intent?) {
        val uri = intent?.data ?: return
        if (uri.scheme != "athena") return
        val player = WaveApp.player
        if (uri.host == "resume") {
            val e = player.current ?: WaveApp.library.history.firstOrNull() ?: return
            if (player.current?.id == e.id) { if (!player.isPlaying) player.play() } else player.play(e)
            Nav.nowPlaying = true
            return
        }
        val feed = uri.getQueryParameter("f") ?: return
        val id = uri.getQueryParameter("e") ?: return
        val t = uri.getQueryParameter("t")?.toDoubleOrNull() ?: 0.0
        lifecycleScope.launch {
            val lib = WaveApp.library
            val pod = lib.subscriptions.firstOrNull { it.feedUrl == feed } ?: WaveApp.catalog.all.firstOrNull { it.feedUrl == feed }
                ?: Podcast(feedUrl = feed, title = "")
            var eps = lib.episodesByFeed[feed].orEmpty()
            if (eps.none { it.id == id }) eps = lib.refresh(pod)?.episodes.orEmpty()
            val e = eps.firstOrNull { it.id == id }
            if (e == null) { Nav.push(Route.Pod(pod)); return@launch }
            player.play(e)
            kotlinx.coroutines.delay(900)
            player.seek(t)
            Nav.nowPlaying = true
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        super.onCreate(savedInstanceState)
        handleLink(intent)
        // Tv-appen (AthenaTV.apk) visar ett eget gränssnitt som styrs med fjärrkontrollen
        val tv = com.danielape.wave.BuildConfig.IS_TV
        if (Build.VERSION.SDK_INT >= 33 && !tv) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
        val tvShot = intent?.getStringExtra("tvshot")
        setContent {
            WaveTheme {
                // Dynamiskt tema: färgen från omslaget som spelas
                val art = WaveApp.player.current?.artworkUrl
                androidx.compose.runtime.LaunchedEffect(art) { AppTheme.tint = artTint(this@MainActivity, art) }
                if (tv) com.danielape.wave.ui.tv.TvRoot(tvShot) else Root()
            }
        }
        runFeedTest(intent?.getStringExtra("feedtest"))
        // Poddkatalogen hämtas när appen öppnas och sedan varannan minut medan den syns,
        // så nya poddar från admin dyker upp för alla
        lifecycleScope.launch {
            repeatOnLifecycle(androidx.lifecycle.Lifecycle.State.STARTED) {
                while (true) {
                    WaveApp.catalog.load()
                    kotlinx.coroutines.delay(120_000)
                }
            }
        }
    }

    /** Används av testet på GitHub: hämtar flera flöden och skriver resultatet i loggen */
    private fun runFeedTest(list: String?) {
        if (list.isNullOrBlank()) return
        lifecycleScope.launch {
            for (url in list.split("|")) {
                val t0 = System.currentTimeMillis()
                try {
                    val r = com.danielape.wave.FeedParser.fetch(url)
                    android.util.Log.i("FeedTest", "OK ${System.currentTimeMillis() - t0}ms | ${r.podcast.title} | ${r.episodes.size} avsnitt | bild=${r.podcast.artworkUrl != null} | $url")
                } catch (e: Exception) {
                    android.util.Log.i("FeedTest", "FEL ${System.currentTimeMillis() - t0}ms | ${e.message} | $url")
                }
            }
            android.util.Log.i("FeedTest", "KLART")
        }
    }

    override fun onStart() {
        super.onStart()
        val now = System.currentTimeMillis()
        WaveApp.catalog.checkAdminAsync()
        if (now - lastRefresh > 5 * 60_000) {
            lastRefresh = now
            WaveApp.library.refreshAllAsync()
        }
    }
}

/** Hur hög flikraden + miniaspelaren är, så att listor kan scrolla in bakom dem men sluta ovanför */
val LocalDockHeight = androidx.compose.runtime.staticCompositionLocalOf { 0.dp }

@Composable
fun Root() {
    val prefs = WaveApp.prefs
    val player = WaveApp.player

    BackHandler(enabled = Nav.nowPlaying || Nav.stack.isNotEmpty() || Nav.tab != 0) {
        when {
            Nav.nowPlaying -> Nav.nowPlaying = false
            Nav.stack.isNotEmpty() -> Nav.pop()
            else -> Nav.tab = 0
        }
    }

    // Flikraden och miniaspelaren ligger ovanpå innehållet, med en mjuk övertoning upptill
    var dockHeight by remember { androidx.compose.runtime.mutableIntStateOf(0) }
    val density = LocalDensity.current
    // Spotify-stilen har en toning ovanför menyn som innehållet får synas igenom
    val fade = if (AppTheme.dock == "spotify") 44.dp else 0.dp

    Box(Modifier.fillMaxSize().background(W.bg)) {
        Box(Modifier.fillMaxSize()) {
            androidx.compose.runtime.CompositionLocalProvider(LocalDockHeight provides with(density) { (dockHeight.toDp() - fade).coerceAtLeast(0.dp) }) {
            Box(Modifier.fillMaxSize()) {
                AnimatedContent(
                    targetState = Nav.stack.toList(),
                    transitionSpec = {
                        // Som på iPhone: nya sidan glider in från höger, den gamla glider lite åt vänster och mörknar
                        val ease = CubicBezierEasing(0.2f, 0.9f, 0.25f, 1f)
                        if (targetState.size >= initialState.size) {
                            (slideInHorizontally(tween(380, easing = ease)) { it } + fadeIn(tween(150)))
                                .togetherWith(slideOutHorizontally(tween(380, easing = ease)) { -it / 4 } + fadeOut(tween(380), targetAlpha = 0.6f))
                                .apply { targetContentZIndex = 1f }
                        } else {
                            (slideInHorizontally(tween(340, easing = ease)) { -it / 4 } + fadeIn(tween(340), initialAlpha = 0.6f))
                                .togetherWith(slideOutHorizontally(tween(340, easing = ease)) { it })
                                .apply { targetContentZIndex = -1f }
                        }
                    },
                    label = "nav",
                ) { stack ->
                    // Ogenomskinlig bakgrund så att sidorna inte syns igenom varandra under övergången
                    Box(Modifier.fillMaxSize().background(W.bg)) {
                    when (val r = stack.lastOrNull()) {
                        null -> AnimatedContent(
                            targetState = Nav.tab,
                            transitionSpec = {
                                // Flikbyte: nya fliken glider in en bit från det håll man trycker åt och tonar in
                                val dir = if (targetState > initialState) 1 else -1
                                val ease = CubicBezierEasing(0.2f, 0.9f, 0.25f, 1f)
                                (slideInHorizontally(tween(320, easing = ease)) { dir * it / 10 } + fadeIn(tween(240, delayMillis = 40)))
                                    .togetherWith(slideOutHorizontally(tween(260, easing = ease)) { -dir * it / 14 } + fadeOut(tween(140)))
                            },
                            label = "tab",
                        ) { t ->
                            when (t) {
                                0 -> HomeScreen()
                                1 -> ExploreScreen()
                                2 -> ExploreScreen(books = true)
                                else -> LibraryScreen()
                            }
                        }
                        is Route.Pod -> PodcastScreen(r.podcast)
                        is Route.Ep -> EpisodeScreen(r.episode)
                        Route.Settings -> SettingsScreen()
                        Route.Login -> LoginScreen()
                        Route.Admin -> AdminScreen()
                        Route.AdminAdd -> AdminAddScreen()
                        is Route.AdminEdit -> AdminEditScreen(r.podcast)
                        Route.AdminMessage -> AnnouncementScreen()
                        Route.AdminUsers -> AdminUsersScreen()
                        Route.Downloads -> DownloadsScreen()
                        is Route.Category -> CategoryScreen(r.name, r.books, r.lang, r.chart)
                        is Route.Discover -> DiscoverScreen(r.books)
                        is Route.AppSettings -> AppSettingsScreen()
                        is Route.AdminOrder -> AdminOrderScreen(r.books)
                        is Route.AdminStats -> AdminStatsScreen()
                        is Route.AdminTrash -> AdminTrashScreen()
                        is Route.About -> AboutScreen()
                        is Route.Info -> InfoScreen(r.kind)
                        is Route.LibPage -> LibraryPage(r.kind)
                        is Route.Sources -> SourceListScreen(r.kind)
                        is Route.SourceDetail -> SourceDetailScreen(r.id)
                        is Route.SourceBrowse -> SourceBrowseScreen()
                        is Route.SourceBookPage -> SourceBookScreen(r.book)
                        is Route.TorBoxSettings -> TorBoxSettingsScreen()
                        is Route.TorBoxFiles -> TorBoxFilesScreen(r.torrentId, r.link, r.book)
                        is Route.MyTorBox -> MyTorBoxScreen()
                    }
                    }
                }
            }
            }
            Dock(Modifier.align(Alignment.BottomCenter).onSizeChanged { dockHeight = it.height })
        }

        AnimatedVisibility(
            visible = Nav.nowPlaying && player.current != null,
            enter = slideInVertically(spring(dampingRatio = 0.9f, stiffness = 380f)) { it } + fadeIn(tween(120)),
            exit = slideOutVertically(tween(280, easing = CubicBezierEasing(0.4f, 0f, 1f, 1f))) { it },
        ) {
            NowPlayingScreen()
        }

        Toast()

        AnimatedVisibility(visible = !prefs.onboarded, enter = fadeIn(), exit = fadeOut(tween(300))) {
            OnboardingScreen()
        }

        // Uppstartsanimationen visas en gång per kallstart, ovanpå allt
        if (!Nav.splashDone) {
            SplashScreen { Nav.splashDone = true }
        }
    }
}

/** Menyn längst ner i den stil man valt under Inställningar → Utseende → Menyrad */
@Composable
private fun Dock(modifier: Modifier) {
    val player = WaveApp.player
    val playing = player.current != null
    @Composable fun Mini(style: String) = AnimatedVisibility(
        visible = playing,
        enter = slideInVertically { it } + fadeIn(),
        exit = slideOutVertically { it } + fadeOut(),
    ) { MiniPlayer(style) }

    when (AppTheme.dock) {
        // iOS 26: svävande glas, både minispelaren och flikraden som runda kapslar
        "ios26" -> Column(
            modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal = 12.dp).padding(bottom = 6.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Mini("ios26")
            Box(
                Modifier.fillMaxWidth().clip(CircleShape).background(W.card2.copy(alpha = 0.92f))
                    .border(0.5.dp, Color.White.copy(alpha = 0.12f), CircleShape),
            ) { BottomBar(labels = false, height = 58.dp) }
        }
        // Spotify: ingen platta eller kant, bara en mjuk toning mot svart
        "spotify" -> Column(
            modifier.fillMaxWidth()
                .background(Brush.verticalGradient(0f to Color.Transparent, 0.45f to Color.Black.copy(alpha = 0.75f), 0.8f to Color.Black))
                .padding(top = 44.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Mini("spotify")
            Box(Modifier.navigationBarsPadding()) { BottomBar(selected = Color.White, other = Color.White.copy(alpha = 0.7f)) }
        }
        // Kompakt: en liten kapsel med flikarna och spelknappen inbyggd
        "compact" -> Box(modifier.fillMaxWidth().navigationBarsPadding().padding(bottom = 8.dp), contentAlignment = Alignment.Center) {
            Row(
                Modifier.height(58.dp).clip(CircleShape).background(W.card2.copy(alpha = 0.94f))
                    .border(0.5.dp, Color.White.copy(alpha = 0.12f), CircleShape).padding(horizontal = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                listOf(Icons.Rounded.Home to "Hem", Icons.Rounded.Podcasts to "Podcast", Icons.Rounded.AutoStories to "Ljudböcker", Icons.Rounded.LibraryBooks to "Bibliotek")
                    .forEachIndexed { i, (ic, label) ->
                        val on = Nav.tab == i
                        val c by androidx.compose.animation.animateColorAsState(if (on) W.accent else Color.White.copy(alpha = 0.55f), tween(220), label = "c")
                        Box(Modifier.size(48.dp).pressable(haptic = true) { Nav.selectTab(i) }
                            .semantics { selected = on; contentDescription = label }, contentAlignment = Alignment.Center) {
                            Icon(ic, null, tint = c, modifier = Modifier.size(24.dp))
                        }
                    }
                val e = player.current
                if (e != null) {
                    Box(Modifier.padding(horizontal = 6.dp).size(0.5.dp, 26.dp).background(Color.White.copy(alpha = 0.15f)))
                    Box(Modifier.clip(CircleShape).clickable { Nav.nowPlaying = true }) { Artwork(e.artworkUrl, 36.dp, 18.dp) }
                    Spacer(Modifier.width(6.dp))
                    Box(Modifier.size(44.dp).clip(CircleShape).background(W.accent).pressable(haptic = true) { player.toggle() }, contentAlignment = Alignment.Center) {
                        Icon(if (player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, if (player.isPlaying) "Pausa" else "Spela",
                            tint = W.onAccent, modifier = Modifier.size(26.dp))
                    }
                }
            }
        }
        // Klassisk: hela rader, minispelaren ovanför en fast flikrad
        else -> Column(modifier.fillMaxWidth()) {
            Mini("classic")
            Box(Modifier.fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.08f)))
            Box(Modifier.fillMaxWidth().background(W.card)) { BottomBar() }
        }
    }
}

/**
 * Flikrad längst ner som i Spotify: halvgenomskinlig med övertoning upptill (bakgrunden ritas av
 * behållaren), ikoner utan ringar. Fliken man är på visas i guld. Följer systemets navigeringsfält,
 * så den passar både gester och de tre knapparna.
 */
@Composable
private fun BottomBar(labels: Boolean = true, height: androidx.compose.ui.unit.Dp = 60.dp, selected: Color = W.accent, other: Color = Color.White.copy(alpha = 0.55f)) {
    Row(
        Modifier.fillMaxWidth().then(if (AppTheme.dock == "classic") Modifier.navigationBarsPadding() else Modifier).height(height).padding(horizontal = 8.dp),
        horizontalArrangement = Arrangement.SpaceEvenly,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        TabItem(Icons.Rounded.Home, Icons.Outlined.Home, "Hem", 0, labels, selected, other)
        TabItem(Icons.Rounded.Podcasts, Icons.Outlined.Podcasts, "Podcast", 1, labels, selected, other)
        TabItem(Icons.Rounded.AutoStories, Icons.Outlined.AutoStories, "Ljudböcker", 2, labels, selected, other)
        TabItem(Icons.Rounded.LibraryBooks, Icons.Outlined.LibraryBooks, "Bibliotek", 3, labels, selected, other)
    }
}

@Composable
private fun RowScope.TabItem(icon: ImageVector, iconOff: ImageVector, label: String, index: Int,
                            labels: Boolean = true, on: Color = W.accent, off: Color = Color.White.copy(alpha = 0.55f)) {
    val selected = Nav.tab == index
    val color by androidx.compose.animation.animateColorAsState(if (selected) on else off, tween(220), label = "tab")
    Column(
        Modifier.weight(1f).fillMaxHeight()
            .pressable(haptic = true) { Nav.selectTab(index) }
            .semantics { this.selected = selected; role = androidx.compose.ui.semantics.Role.Tab },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Icon(if (selected) icon else iconOff, null, tint = color, modifier = Modifier.size(26.dp))
        if (labels) Spacer(Modifier.height(3.dp))
        // Fast textstorlek så att stor systemtext inte spräcker raden
        if (labels) Text(label, fontSize = with(LocalDensity.current) { 11.dp.toSp() }, fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            color = color, maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis)
    }
}

/** Miniaspelaren ovanför flikraden, som i Spotify: bred ruta med omslag, titel och en tunn tidslinje i botten */
@Composable
private fun MiniPlayer(style: String = "spotify") {
    val player = WaveApp.player
    val e = player.current ?: return
    val fraction = if (player.duration > 0) (player.position / player.duration).toFloat().coerceIn(0f, 1f) else 0f
    // Spotify: kortet tar färg från omslaget. iOS 26: rund glaskapsel. Klassisk: hel rad.
    val shape = when (style) { "ios26" -> RoundedCornerShape(22.dp); "classic" -> RoundedCornerShape(0.dp); else -> RoundedCornerShape(8.dp) }
    val bg = when (style) {
        "spotify" -> androidx.compose.ui.graphics.lerp(AppTheme.tint ?: Color(0xFF1B2442), Color.Black, 0.35f)
        "ios26" -> W.card2.copy(alpha = 0.92f)
        "classic" -> W.card2
        else -> Color(0xFF1B2442).copy(alpha = 0.84f)
    }
    Box(
        Modifier.padding(horizontal = if (style == "spotify") 8.dp else 0.dp).widthIn(max = 600.dp).fillMaxWidth()
            .clip(shape).background(bg)
            .then(if (style == "ios26") Modifier.border(0.5.dp, Color.White.copy(alpha = 0.12f), shape) else Modifier)
            .clickable { Nav.nowPlaying = true },
    ) {
        Row(Modifier.padding(start = 8.dp, end = 4.dp, top = 8.dp, bottom = 10.dp), verticalAlignment = Alignment.CenterVertically) {
            Artwork(e.artworkUrl, 42.dp, 6.dp)
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(e.title, fontWeight = FontWeight.SemiBold, fontSize = 15.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(e.podcastTitle, fontSize = 13.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            Box(Modifier.size(44.dp).pressable(haptic = true) { player.skip(WaveApp.prefs.skipForward) }, contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Forward30, "Framåt", tint = Color.White, modifier = Modifier.size(26.dp))
            }
            Box(Modifier.size(44.dp).pressable(haptic = true) { player.toggle() }, contentAlignment = Alignment.Center) {
                Icon(if (player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, if (player.isPlaying) "Pausa" else "Spela",
                    tint = Color.White, modifier = Modifier.size(32.dp))
            }
        }
        // Tidslinje längst ner i rutan
        Box(Modifier.align(Alignment.BottomCenter).padding(horizontal = 10.dp).fillMaxWidth().height(2.dp).clip(RoundedCornerShape(1.dp))
            .background(Color.White.copy(alpha = 0.15f))) {
            Box(Modifier.fillMaxWidth(fraction).fillMaxHeight().background(Color.White))
        }
    }
}

@Composable
private fun Toast() {
    val msg = WaveApp.message
    LaunchedEffect(msg) {
        if (msg != null) {
            delay(2200)
            WaveApp.message = null
        }
    }
    Box(Modifier.fillMaxSize().statusBarsPadding().padding(top = 8.dp), contentAlignment = Alignment.TopCenter) {
        AnimatedVisibility(
            visible = msg != null,
            enter = slideInVertically { -it } + fadeIn(),
            exit = slideOutVertically { -it } + fadeOut(),
        ) {
            Text(
                msg ?: "",
                fontWeight = FontWeight.Bold, fontSize = 14.sp,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(Color(0xFF2A2935))
                    .padding(horizontal = 18.dp, vertical = 10.dp),
            )
        }
    }
}
