package com.danielape.wave.ui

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
import androidx.compose.material3.Text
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
    data object Login : Route
    data object Admin : Route
    data object AdminAdd : Route
    data class AdminEdit(val podcast: Podcast) : Route
    data object AdminMessage : Route
    data object AdminUsers : Route
    data object Downloads : Route
    data class Category(val name: String) : Route
    data class LibPage(val kind: Int) : Route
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

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 33) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
        setContent { WaveTheme { Root() } }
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

    Box(Modifier.fillMaxSize().background(W.bg)) {
        Column(Modifier.fillMaxSize()) {
            Box(Modifier.weight(1f).fillMaxWidth()) {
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
                                (fadeIn(tween(220, delayMillis = 60)) + scaleIn(tween(260), initialScale = 0.985f))
                                    .togetherWith(fadeOut(tween(120)))
                            },
                            label = "tab",
                        ) { t ->
                            when (t) {
                                0 -> HomeScreen()
                                1 -> ExploreScreen()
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
                        is Route.Category -> CategoryScreen(r.name)
                        is Route.LibPage -> LibraryPage(r.kind)
                    }
                    }
                }
            }
            AnimatedVisibility(
                visible = player.current != null,
                enter = slideInVertically { it } + fadeIn(),
                exit = slideOutVertically { it } + fadeOut(),
            ) {
                MiniPlayer()
            }
            BottomBar()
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

/** Avstånd under flikraden: följer systemets navigeringsfält (gester eller tre knappar), men aldrig för tight */
@Composable
private fun dockBottomGap(): androidx.compose.ui.unit.Dp {
    val inset = androidx.compose.foundation.layout.WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    return when {
        inset == 0.dp -> 14.dp          // inget navigeringsfält (äldre/vissa telefoner)
        inset < 32.dp -> inset + 4.dp   // gestnavigering: tunt streck
        else -> inset + 6.dp            // tre knappar: ligger ovanför knapparna
    }
}

/** Flytande flikrad som på iPhone (utan glas). Anpassar bredden efter skärmen och fungerar med alla navigeringslägen. */
@Composable
private fun BottomBar() {
    Box(
        Modifier.fillMaxWidth().background(W.bg).padding(start = 16.dp, end = 16.dp, top = 6.dp, bottom = dockBottomGap()),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            Modifier.widthIn(max = 440.dp).fillMaxWidth().height(62.dp)
                .shadow(16.dp, RoundedCornerShape(50), ambientColor = Color.Black, spotColor = Color.Black)
                .clip(RoundedCornerShape(50)).background(Color(0xFF151C33))
                .border(1.dp, Color.White.copy(alpha = 0.07f), RoundedCornerShape(50)).padding(5.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            TabItem(Icons.Rounded.Home, Icons.Outlined.Home, "Hem", 0)
            TabItem(Icons.Rounded.Explore, Icons.Outlined.Explore, "Utforska", 1)
            TabItem(Icons.Rounded.LibraryBooks, Icons.Outlined.LibraryBooks, "Bibliotek", 2)
        }
    }
}

@Composable
private fun RowScope.TabItem(icon: ImageVector, iconOff: ImageVector, label: String, index: Int) {
    val selected = Nav.tab == index
    val color by androidx.compose.animation.animateColorAsState(if (selected) W.accent else Color.White.copy(alpha = 0.75f), tween(200), label = "tab")
    val bg by androidx.compose.animation.animateColorAsState(if (selected) Color.White.copy(alpha = 0.1f) else Color.Transparent, tween(200), label = "tabbg")
    Column(
        Modifier.weight(1f).fillMaxHeight().clip(RoundedCornerShape(50)).background(bg)
            .pressable(haptic = true) { Nav.selectTab(index) }
            .semantics { this.selected = selected; role = androidx.compose.ui.semantics.Role.Tab },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Icon(if (selected) icon else iconOff, null, tint = color, modifier = Modifier.size(24.dp))
        Spacer(Modifier.height(2.dp))
        // Fast textstorlek så att stor systemtext inte spräcker raden
        Text(label, fontSize = with(LocalDensity.current) { 10.5.dp.toSp() }, fontWeight = FontWeight.SemiBold, color = color,
            maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis)
    }
}

/** Miniaspelaren ovanför flikraden, som på iPhone */
@Composable
private fun MiniPlayer() {
    val player = WaveApp.player
    val e = player.current ?: return
    val fraction = if (player.duration > 0) (player.position / player.duration).toFloat().coerceIn(0f, 1f) else 0f
    Box(Modifier.fillMaxWidth().background(W.bg).padding(horizontal = 16.dp, vertical = 4.dp), contentAlignment = Alignment.Center) {
    Box(
        Modifier.widthIn(max = 440.dp).fillMaxWidth()
            .clip(RoundedCornerShape(50)).background(Color(0xFF151C33))
            .border(1.dp, Color.White.copy(alpha = 0.06f), RoundedCornerShape(50))
            .clickable { Nav.nowPlaying = true },
    ) {
        Row(Modifier.padding(start = 8.dp, end = 6.dp, top = 6.dp, bottom = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Artwork(e.artworkUrl, 34.dp, 7.dp)
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text(e.title, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(e.podcastTitle, fontSize = 11.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            Box(Modifier.size(38.dp).pressable(haptic = true) { player.toggle() }, contentAlignment = Alignment.Center) {
                Icon(if (player.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, if (player.isPlaying) "Pausa" else "Spela",
                    tint = Color.White, modifier = Modifier.size(26.dp))
            }
            Box(Modifier.size(38.dp).pressable(haptic = true) { player.skip(WaveApp.prefs.skipForward) }, contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Forward30, "Framåt", tint = Color.White, modifier = Modifier.size(24.dp))
            }
        }
        Box(Modifier.align(Alignment.BottomStart).padding(horizontal = 18.dp).fillMaxWidth(fraction).height(2.dp).background(W.accent))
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
