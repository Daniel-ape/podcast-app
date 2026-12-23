package com.danielape.wave.ui

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.draw.drawBehind
import androidx.compose.animation.core.animateFloat
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.animation.togetherWith
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ArrowDownward
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.AutoStories
import android.os.Build
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.lazy.items
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.composed
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.danielape.wave.Episode
import com.danielape.wave.Podcast
import com.danielape.wave.WaveApp
import com.danielape.wave.episodeLabel
import com.danielape.wave.shortDuration
import com.danielape.wave.shortEpisodeTitle

/** Athenas färger – samma som i iPhone-appen */
object W {
    // Accentfärgen går att byta i Inställningar → Utseende (guld är standard)
    val accent get() = AppTheme.accentColor
    val accent2 get() = androidx.compose.ui.graphics.lerp(AppTheme.accentColor, Color.White, 0.6f)
    val deep get() = androidx.compose.ui.graphics.lerp(AppTheme.accentColor, Color.Black, 0.22f)
    val navy = Color(0xFF0B1633)
    val onAccent = Color(0xFF0B1024)
    // Bakgrund och kort följer temat i Inställningar → Utseende (Athena, Svart OLED eller Dynamiskt)
    val bg get() = AppTheme.colors.first
    val card get() = AppTheme.colors.second
    val card2 get() = AppTheme.colors.third
    val secondary = Color(0xFF9EA8C2)
    val gold: Brush get() = Brush.linearGradient(listOf(accent2, accent, deep))
}

@Composable
fun WaveTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = W.accent, onPrimary = W.onAccent, secondary = W.accent,
            background = W.bg, surface = W.card, surfaceVariant = W.card2,
            onSurface = Color.White, onBackground = Color.White,
            surfaceContainer = W.card, surfaceContainerHigh = W.card2,
        ),
    ) {
        // Text utan egen färg blir vit
        CompositionLocalProvider(LocalContentColor provides Color.White, content = content)
    }
}

/** Klocka för temats rörelser (~24 bilder/s). Står still om animationer är avstängda i telefonen eller temat inte rör sig. */
@androidx.compose.runtime.Composable
private fun themeClock(on: Boolean): androidx.compose.runtime.State<Float> {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val motion = androidx.compose.runtime.remember {
        android.provider.Settings.Global.getFloat(ctx.contentResolver, android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 1f) > 0f
    }
    return androidx.compose.runtime.produceState(0f, on, motion) {
        if (!on || !motion) return@produceState
        val start = androidx.compose.runtime.withFrameNanos { it }
        while (true) {
            androidx.compose.runtime.withFrameNanos { value = (it - start) / 1_000_000_000f }
            kotlinx.coroutines.delay(33)
        }
    }
}

private val movingThemes = setOf("christmas", "newyear", "goldenhour", "aurora")

/** Huvudsidornas bakgrund: midnattsblått med ett svagt sken uppifrån, som på iPhone. Säsongstemana rör sig sakta. */
fun Modifier.screenBackground(): Modifier = composed {
    val mode = AppTheme.mode
    val clock = themeClock(mode in movingThemes)
    when (mode) {
        // Helt svart, inget sken
        "oled" -> background(Color.Black)
        // Omslagets färg uppifrån som en mjuk glöd
        "dynamic" -> background(W.bg).background(Brush.verticalGradient(
            0f to (AppTheme.tint ?: Color(0xFF1A3375)).copy(alpha = 0.75f), 0.65f to Color.Transparent))
        // Jul: röd och grön glöd, fallande snö och en ljusslinga
        "christmas" -> background(W.bg).drawBehind {
            drawRect(Brush.radialGradient(listOf(Color(0xFFBF1A24).copy(alpha = 0.38f), Color.Transparent), center = Offset(0f, 0f), radius = size.width * 1.1f))
            drawRect(Brush.radialGradient(listOf(Color(0xFF1A8C4D).copy(alpha = 0.30f), Color.Transparent), center = Offset(size.width, 0f), radius = size.width))
            themeDecor("christmas", clock.value)
        }
        // Nyår: guldglöd, glittrande stjärnor och fyrverkerier
        "newyear" -> background(W.bg).drawBehind {
            drawRect(Brush.radialGradient(listOf(Color(0xFFF2C766).copy(alpha = 0.28f), Color.Transparent), center = Offset(size.width / 2, 0f), radius = size.width * 1.2f))
            drawRect(Brush.radialGradient(listOf(Color(0xFF7340D9).copy(alpha = 0.30f), Color.Transparent), center = Offset(0f, 0f), radius = size.width))
            themeDecor("newyear", clock.value)
        }
        // Golden hour: varm solnedgång uppifrån med sol och dis
        "goldenhour" -> background(W.bg).background(Brush.verticalGradient(
            0f to Color(0xFFFF9E40).copy(alpha = 0.55f), 0.28f to Color(0xFFE6526B).copy(alpha = 0.38f),
            0.5f to Color(0xFF662966).copy(alpha = 0.18f), 0.75f to Color.Transparent)).drawBehind { themeDecor("goldenhour", clock.value) }
        // Norrsken: böljande ridåer av ljus överst, med svaga stjärnor bakom
        "aurora" -> background(W.bg).drawBehind { themeDecor("aurora", clock.value) }
        else -> background(W.bg)
            .background(Brush.radialGradient(listOf(Color(0xFF1A3375).copy(alpha = 0.5f), Color.Transparent), radius = 1400f, center = Offset(0f, 0f)))
    }
}

/** Temats färgsken uppifrån i spelaren, så att spelaren känns som en del av temat */
fun Modifier.themeGlowLayer(): Modifier = drawBehind {
    when (AppTheme.mode) {
        "christmas" -> {
            drawRect(Brush.radialGradient(listOf(Color(0xFFBF1A24).copy(alpha = 0.5f), Color.Transparent), center = Offset(0f, 0f), radius = size.width * 1.1f))
            drawRect(Brush.radialGradient(listOf(Color(0xFF1A8C4D).copy(alpha = 0.4f), Color.Transparent), center = Offset(size.width, 0f), radius = size.width))
        }
        "newyear" -> {
            drawRect(Brush.radialGradient(listOf(Color(0xFFF2C766).copy(alpha = 0.36f), Color.Transparent), center = Offset(size.width / 2, 0f), radius = size.width * 1.2f))
            drawRect(Brush.radialGradient(listOf(Color(0xFF7340D9).copy(alpha = 0.4f), Color.Transparent), center = Offset(0f, 0f), radius = size.width))
        }
        "goldenhour" -> drawRect(Brush.verticalGradient(0f to Color(0xFFFF9E40).copy(alpha = 0.5f), 0.3f to Color(0xFFE6526B).copy(alpha = 0.32f), 0.65f to Color.Transparent))
        "aurora" -> drawRect(Brush.verticalGradient(0f to Color(0xFF1A8C73).copy(alpha = 0.42f), 0.35f to Color(0xFF40338C).copy(alpha = 0.22f), 0.7f to Color.Transparent))
    }
}

/** Bara temats rörliga dekor (snö, ljus, fyrverkerier, sol, norrsken) – används även i spelaren */
fun Modifier.themeDecorLayer(): Modifier = composed {
    val mode = AppTheme.mode
    if (mode !in movingThemes) return@composed this
    val clock = themeClock(true)
    drawBehind { themeDecor(mode, clock.value) }
}

private typealias DS = androidx.compose.ui.graphics.drawscope.DrawScope

private fun DS.themeDecor(mode: String, t: Float) {
    when (mode) {
        "christmas" -> { snow(t); christmasLights(t) }
        "newyear" -> { dots(34, 0.42f) { a -> Color(0xFFFFE09E).copy(alpha = 0.8f * a * (0.6f + 0.4f * kotlin.math.sin(t * 2f + a * 20f))) }; fireworks(t) }
        "goldenhour" -> sunHaze(t)
        "aurora" -> aurora(t)
    }
}

private fun rnd(a: Double, b: Double) = Math.abs((Math.sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1.0).toFloat()

/** Jul: snöflingor som faller sakta och vajar */
private fun DS.snow(t: Float) {
    val d = density
    val h = size.height * 0.85f
    for (i in 0 until 46) {
        val speed = (14 + rnd(i.toDouble(), 4.0) * 22) * d
        val y = (rnd(i.toDouble(), 2.0) * h + t * speed) % h
        val x = rnd(i.toDouble(), 1.0) * size.width + kotlin.math.sin(t * 0.8f + i) * 8 * d
        val fade = 1f - y / h
        drawCircle(Color.White.copy(alpha = 0.6f * fade), radius = (1.2f + rnd(i.toDouble(), 3.0) * 2.4f) * d, center = Offset(x, y))
    }
}

/** Jul: en ljusslinga i bågar överst, lamporna lyser och skiftar sakta */
private fun DS.christmasLights(t: Float) {
    val d = density
    val colors = listOf(Color(0xFFFF4545), Color(0xFFFFD161), Color(0xFF4DE67A), Color(0xFF66B3FF))
    val spans = maxOf(3, (size.width / (140 * d)).toInt())
    val seg = size.width / spans
    val y0 = 44 * d; val cy = y0 + 28 * d
    val wire = androidx.compose.ui.graphics.Path()
    for (i in 0 until spans) {
        val ax = i * seg; val bx = ax + seg; val cx = ax + seg / 2
        wire.moveTo(ax, y0); wire.quadraticBezierTo(cx, cy, bx, y0)
    }
    drawPath(wire, Color(0xFF14331F).copy(alpha = 0.9f), style = androidx.compose.ui.graphics.drawscope.Stroke(1.4f * d))
    for (i in 0 until spans) {
        val ax = i * seg; val bx = ax + seg; val cx = ax + seg / 2
        for (j in 1..5) {
            val u = j / 6f; val v = 1 - u
            val x = v * v * ax + 2 * v * u * cx + u * u * bx
            val y = v * v * y0 + 2 * v * u * cy + u * u * y0
            val k = i * 5 + j
            val on = 0.45f + 0.55f * (0.5f + 0.5f * kotlin.math.sin(t * 1.8f + k * 1.7f))
            val c = colors[k % 4]
            val glow = Offset(x, y + 6 * d)
            drawCircle(Brush.radialGradient(listOf(c.copy(alpha = 0.6f * on), Color.Transparent), center = glow, radius = 16 * d), radius = 16 * d, center = glow)
            drawOval(c.copy(alpha = 0.55f + 0.45f * on), topLeft = Offset(x - 3 * d, y + 1.5f * d), size = androidx.compose.ui.geometry.Size(6 * d, 8.5f * d))
            drawCircle(Color.White.copy(alpha = 0.6f * on), radius = 1f * d, center = Offset(x - 0.6f * d, y + 4 * d))
        }
    }
}

/** Nyår: raketer som slår ut i gnistor här och där högst upp, då och då */
private fun DS.fireworks(t: Float) {
    val d = density
    val palette = listOf(Color(0xFFFFD673), Color(0xFFFF7390), Color(0xFF8CB3FF), Color(0xFFBF8CFF), Color.White)
    for (slot in 0 until 5) {
        val period = 2.6f + slot * 0.7f
        val tt = t + slot * 1.3f
        val cycle = kotlin.math.floor(tt / period)
        val local = tt - cycle * period
        val life = 2.3f
        if (local >= life) continue
        val k = local / life
        val cx = (0.12f + 0.76f * rnd(slot.toDouble(), cycle.toDouble())) * size.width
        val cy = 70 * d + rnd(cycle.toDouble(), slot + 3.0) * size.height * 0.22f
        val grow = 1f - (1f - k) * (1f - k) * (1f - k)
        val radius = (60 + rnd(cycle.toDouble(), slot + 7.0) * 55) * d * grow
        val color = palette[(rnd(cycle + 2.0, slot.toDouble()) * 5).toInt() % 5]
        val alpha = Math.pow((1f - k).toDouble(), 1.4).toFloat()
        val center = Offset(cx, cy)
        drawCircle(Brush.radialGradient(listOf(color.copy(alpha = 0.2f * alpha), Color.Transparent), center = center, radius = radius.coerceAtLeast(1f)), radius = radius.coerceAtLeast(1f), center = center)
        val n = 26
        val fall = k * k * 18 * d
        for (i in 0 until n) {
            val ang = i * 2 * Math.PI / n + rnd(i.toDouble(), cycle.toDouble()) * 0.2
            val dx = (Math.cos(ang) * radius).toFloat(); val dy = (Math.sin(ang) * radius).toFloat()
            val p1 = Offset(cx + dx, cy + dy + fall)
            val p0 = Offset(cx + dx * 0.72f, cy + dy * 0.72f + fall * 0.7f)
            drawLine(color.copy(alpha = 0.45f * alpha), p0, p1, strokeWidth = 1f * d)
            val twinkle = 0.6f + 0.4f * kotlin.math.sin(t * 30f + i)
            drawCircle(color.copy(alpha = (alpha * twinkle).coerceIn(0f, 1f)), radius = 1.3f * d, center = p1)
        }
    }
}

/** Golden hour: en låg sol som pulserar svagt, med dis som driver förbi */
private fun DS.sunHaze(t: Float) {
    val d = density
    val sun = Offset(size.width * 0.8f, (118 + kotlin.math.sin(t * 0.1f) * 3) * d)
    val pulse = 1f + 0.04f * kotlin.math.sin(t * 0.7f)
    val r = 170 * d * pulse
    drawCircle(Brush.radialGradient(listOf(Color(0xFFFFB259).copy(alpha = 0.5f), Color.Transparent), center = sun, radius = r), radius = r, center = sun)
    drawCircle(Brush.radialGradient(listOf(Color(0xFFFFF8DA), Color(0xFFFFCC7A), Color(0xFFFFCC7A).copy(alpha = 0f)), center = sun, radius = 26 * d), radius = 26 * d, center = sun)
    val span = size.width + 400 * d
    for (i in 0 until 4) {
        val y = (70 + i * 46) * d
        val x = ((t * (6 + i * 3) * d + i * 140 * d) % span) - 300 * d
        drawOval(Brush.radialGradient(listOf(Color(0xFFFFC79E).copy(alpha = 0.24f - i * 0.04f), Color.Transparent),
            center = Offset(x + 180 * d, y), radius = 180 * d),
            topLeft = Offset(x, y - 10 * d), size = androidx.compose.ui.geometry.Size(360 * d, 20 * d))
    }
}

/** Norrsken: tre ridåer av ljus som böljar sakta, med svaga stjärnor bakom */
private fun DS.aurora(t: Float) {
    val d = density
    for (i in 0 until 40) {
        fun r(k: Double) = Math.abs((Math.sin(i * 37.719 + k * 11.137) * 15731.743) % 1.0).toFloat()
        val y = r(2.0) * size.height * 0.5f
        drawCircle(Color.White.copy(alpha = (0.35f * (1 - r(2.0) * 1.6f)).coerceAtLeast(0f)), radius = (0.5f + r(3.0) * 0.7f) * d, center = Offset(r(1.0) * size.width, y))
    }
    data class C(val color: Color, val base: Float, val h: Float, val k: Float, val speed: Float, val amp: Float, val a: Float)
    val cs = listOf(C(Color(0xFF40FF9E), 70f, 190f, 2.1f, 0.22f, 34f, 0.38f), C(Color(0xFF1FCCE6), 120f, 150f, 3.0f, -0.17f, 26f, 0.28f), C(Color(0xFF9E66FF), 30f, 120f, 1.5f, 0.13f, 22f, 0.22f))
    val w = size.width
    for (c in cs) {
        fun top(x: Float): Float {
            val u = x / w * Math.PI * c.k
            return (c.base + Math.sin(u + t * c.speed) * c.amp + Math.sin(u * 2.7 - t * c.speed * 1.6) * c.amp * 0.35).toFloat() * d
        }
        val path = androidx.compose.ui.graphics.Path()
        val step = 8 * d
        path.moveTo(-20 * d, top(-20 * d))
        var x = -20 * d
        while (x <= w + 20 * d) { path.lineTo(x, top(x)); x += step }
        x = w + 20 * d
        while (x >= -20 * d) { path.lineTo(x, top(x) + c.h * d * (0.75f + 0.25f * kotlin.math.sin(x / w * 9 + t * 0.4f))); x -= step }
        path.close()
        drawPath(path, Brush.verticalGradient(listOf(c.color.copy(alpha = c.a * 0.15f), c.color.copy(alpha = c.a), Color.Transparent),
            startY = (c.base - c.amp) * d, endY = (c.base + c.h) * d))
    }
}

/** Små prickar utspridda högst upp (snö eller stjärnor), alltid på samma ställen */
private fun androidx.compose.ui.graphics.drawscope.DrawScope.dots(n: Int, depth: Float, color: (Float) -> Color) {
    for (i in 0 until n) {
        fun r(k: Double) = Math.abs((Math.sin(i * 12.9898 + k * 78.233) * 43758.5453) % 1.0).toFloat()
        val y = r(2.0) * size.height * depth
        val fade = 1f - y / (size.height * depth)
        drawCircle(color(fade), radius = 1.5f + r(3.0) * 3.5f, center = Offset(r(1.0) * size.width, y))
    }
}

/** Appens tema: "athena" (midnattsblått), "oled" (helt svart) eller "dynamic" (färg från omslaget som spelas) */
object AppTheme {
    var mode by androidx.compose.runtime.mutableStateOf(WaveApp.prefs.getString("appTheme") ?: "athena")
        private set
    /** Färgen från omslaget som spelas, för det dynamiska temat */
    var tint by androidx.compose.runtime.mutableStateOf<Color?>(null)

    fun set(m: String) { mode = m; WaveApp.prefs.putString("appTheme", m) }

    /** Temana i Inställningar → Utseende → Tema: nyckel och namn */
    val themes = listOf(
        "athena" to "Athena", "oled" to "Svart (OLED)", "dynamic" to "Dynamiskt", "christmas" to "Jul",
        "newyear" to "Nyår", "goldenhour" to "Golden hour", "aurora" to "Norrsken",
    )

    /** Bakgrund, kort och ljusare kort för temat */
    val colors: Triple<Color, Color, Color> get() = when (mode) {
        "oled" -> Triple(Color.Black, Color(0xFF111113), Color(0xFF1C1C20))
        "christmas" -> Triple(Color(0xFF050E0A), Color(0xFF0D1B14), Color(0xFF16261D))
        "newyear" -> Triple(Color(0xFF090611), Color(0xFF130F20), Color(0xFF1D182E))
        "goldenhour" -> Triple(Color(0xFF160A0F), Color(0xFF261318), Color(0xFF341C21))
        "aurora" -> Triple(Color(0xFF030A0F), Color(0xFF09161C), Color(0xFF0F2027))
        else -> Triple(Color(0xFF050916), Color(0xFF0E152A), Color(0xFF171F38))
    }

    /** Accentfärger att välja mellan: nyckel, namn, färg */
    val accents = listOf(
        Triple("gold", "Guld", Color(0xFFC9B27C)), Triple("blue", "Blå", Color(0xFF6B9EFF)),
        Triple("teal", "Turkos", Color(0xFF4DD1D1)), Triple("green", "Grön", Color(0xFF66D685)),
        Triple("pink", "Rosa", Color(0xFFFF85B8)), Triple("purple", "Lila", Color(0xFFB38FFF)),
        Triple("orange", "Orange", Color(0xFFFF9E4D)), Triple("red", "Röd", Color(0xFFFF6B6B)),
        Triple("white", "Vit", Color(0xFFEBEBF0)),
    )
    var accent by androidx.compose.runtime.mutableStateOf(WaveApp.prefs.getString("accent") ?: "gold")
        private set
    val accentColor: Color get() = accents.firstOrNull { it.first == accent }?.third ?: accents[0].third

    fun chooseAccent(k: String) { accent = k; WaveApp.prefs.putString("accent", k) }

    /** Menyn längst ner: "ios26", "spotify", "compact" eller "classic" (Spotify är som appen såg ut förut) */
    val docks = listOf(
        Triple("ios26", "iOS 26", "Svävande glas, minispelaren ovanför"),
        Triple("spotify", "Spotify", "Mjuk toning, minispelaren som kort"),
        Triple("compact", "Kompakt", "Liten kapsel med spelknapp"),
        Triple("classic", "Klassisk", "Hel rad med text under"),
    )
    var dock by androidx.compose.runtime.mutableStateOf(WaveApp.prefs.getString("dockStyle") ?: "spotify")
        private set

    fun chooseDock(k: String) { dock = k; WaveApp.prefs.putString("dockStyle", k) }

    /** Tidslinjen i spelaren: "line", "wave", "thick" eller "dots" */
    val scrubbers = listOf("line" to "Klassisk", "wave" to "Våg", "thick" to "Tjock", "dots" to "Prickar")
    var scrubber by androidx.compose.runtime.mutableStateOf(WaveApp.prefs.getString("scrubberStyle") ?: "line")
        private set

    fun chooseScrubber(k: String) { scrubber = k; WaveApp.prefs.putString("scrubberStyle", k) }

    /** Spelarens stil: "athena", "apple" (som Apple Music) eller "spotify" */
    val players = listOf(Triple("athena", "Athena", "Som spelaren alltid sett ut"),
        Triple("apple", "Apple Music", "Suddigt omslag, omslaget krymper vid paus"),
        Triple("spotify", "Spotify", "Färg som tonar mot svart, vit spelknapp"),
        Triple("cover", "Omslag", "Omslaget fyller skärmen och tonar ut suddigt"))
    var player by androidx.compose.runtime.mutableStateOf(WaveApp.prefs.getString("playerStyle") ?: "athena")
        private set

    fun choosePlayer(k: String) { player = k; WaveApp.prefs.putString("playerStyle", k) }

    /** Appikonerna (som på iPhone): nyckel, namn och förhandsbild */
    val icons = listOf(
        Triple("classic", "Klassisk", com.danielape.wave.R.drawable.icon_classic_preview),
        Triple("midnight", "Midnatt", com.danielape.wave.R.drawable.icon_midnight_preview),
        Triple("light", "Ljus", com.danielape.wave.R.drawable.icon_light_preview),
        Triple("gold", "Guld", com.danielape.wave.R.drawable.icon_gold_preview),
        Triple("mono", "Svartvit", com.danielape.wave.R.drawable.icon_mono_preview),
        Triple("christmas", "Jul", com.danielape.wave.R.drawable.icon_christmas_preview),
        Triple("newyear", "Nyår", com.danielape.wave.R.drawable.icon_newyear_preview),
    )
    var icon by androidx.compose.runtime.mutableStateOf(WaveApp.prefs.getString("appIcon") ?: "classic")
        private set

    /** Byter appikon: slår på ingången (activity-alias) för den valda ikonen och stänger av de andra */
    fun chooseIcon(context: android.content.Context, k: String) {
        if (k == icon) return
        val pm = context.packageManager
        icons.forEach { (key, _, _) ->
            val name = "com.danielape.wave.Icon" + if (key == "newyear") "NewYear" else key.replaceFirstChar { it.uppercase() }
            pm.setComponentEnabledSetting(
                android.content.ComponentName(context, name),
                if (key == k) android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                android.content.pm.PackageManager.DONT_KILL_APP,
            )
        }
        icon = k
        WaveApp.prefs.putString("appIcon", k)
    }
}

/** Krymper lite vid tryck, som knapparna på iPhone */
@Composable
fun Modifier.pressable(enabled: Boolean = true, haptic: Boolean = false, onClick: () -> Unit): Modifier {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val s by animateFloatAsState(if (pressed) 0.96f else 1f, spring(dampingRatio = 0.7f, stiffness = 700f), label = "press")
    val h = LocalHapticFeedback.current
    return this
        .scale(s)
        .clickable(interactionSource = source, indication = null, enabled = enabled) {
            if (haptic) h.performHapticFeedback(HapticFeedbackType.TextHandleMove)
            onClick()
        }
}

@Composable
fun Artwork(url: String?, size: Dp, corner: Dp = 10.dp, modifier: Modifier = Modifier) {
    Box(
        modifier.size(size).clip(RoundedCornerShape(corner))
            .background(Brush.linearGradient(listOf(W.deep, W.accent2))),
        contentAlignment = Alignment.Center,
    ) {
        Icon(Icons.Rounded.GraphicEq, null, tint = W.onAccent.copy(alpha = 0.6f), modifier = Modifier.size(size * 0.3f))
        if (url != null) {
            val px = with(androidx.compose.ui.platform.LocalDensity.current) { size.toPx() }
            SmartImage(url, px, Modifier.fillMaxSize())
        }
    }
}

/**
 * Laddar ett omslag snabbt: först en förminskad kopia via bildtjänsten wsrv.nl (ca 30 kB i stället
 * för flera MB), och originalbilden om tjänsten inte svarar. Storlekarna avrundas till några få steg
 * så samma bild återanvänds mellan skärmarna.
 */
@Composable
fun SmartImage(url: String, px: Float, modifier: Modifier = Modifier) {
    var useOriginal by androidx.compose.runtime.remember(url) { androidx.compose.runtime.mutableStateOf(false) }
    val want = px * 0.85f
    val bucket = if (want <= 160f) 160 else if (want <= 400f) 400 else 800
    val model = if (useOriginal) url else smallArtworkUrl(url, bucket)
    AsyncImage(
        model = coil.request.ImageRequest.Builder(androidx.compose.ui.platform.LocalContext.current)
            .data(model).size(bucket).memoryCacheKey("$url#$bucket")
            // Visa en mindre storlek som redan finns i minnet medan rätt storlek laddas
            .placeholderMemoryCacheKey(if (bucket == 160) null else "$url#160").build(),
        contentDescription = null, contentScale = ContentScale.Crop, modifier = modifier.background(W.card),
        onError = { if (!useOriginal) useOriginal = true },
    )
}

fun smallArtworkUrl(url: String, bucket: Int): String {
    val u = url.trim().let { if (it.startsWith("//")) "https:$it" else it }
    return "https://wsrv.nl/?url=" + java.net.URLEncoder.encode(u, "UTF-8") + "&w=$bucket&h=$bucket&fit=cover&output=jpg&q=78"
}

/** Suddig och mörkad omslagsbild som bakgrund */
@Composable
fun BlurredArtwork(url: String?, modifier: Modifier = Modifier, dim: Float = 0.55f) {
    // clipToBounds: suddigheten får inte rinna ut utanför rutan
    Box(modifier.clipToBounds().background(W.card)) {
        if (url != null) {
            SmartImage(url, 200f, Modifier.fillMaxSize().scale(1.3f)
                .then(if (Build.VERSION.SDK_INT >= 31) Modifier.blur(40.dp) else Modifier))
        }
        Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = if (Build.VERSION.SDK_INT >= 31) dim else 0.75f)))
    }
}

@Composable
fun SectionHeader(title: String, actionTitle: String? = null, kind: String? = null, action: (() -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 24.dp, bottom = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, fontSize = 20.sp, fontWeight = FontWeight.Bold)
        if (kind != null) { Spacer(Modifier.width(8.dp)); KindTag(kind) }
        Spacer(Modifier.weight(1f))
        if (actionTitle != null && action != null) {
            Text(actionTitle, color = W.accent, fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                modifier = Modifier.pressable(onClick = action))
        }
    }
}

@Composable
fun SectionTitle(text: String, modifier: Modifier = Modifier, trailing: @Composable (() -> Unit)? = null) {
    Row(modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(text, fontSize = 20.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
        trailing?.invoke()
    }
}

/** Filterknapp: vit när den är vald, som på iPhone */
@Composable
fun Pill(text: String, selected: Boolean, onClick: () -> Unit) {
    Box(
        Modifier.height(36.dp).clip(CircleShape)
            .background(if (selected) Color.White else W.card2)
            .pressable(onClick = onClick)
            .padding(horizontal = 15.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
            color = if (selected) W.bg else Color.White.copy(alpha = 0.85f))
    }
}

/** Segmentväljare som iPhones */
@Composable
fun Segmented(options: List<String>, selected: Int, modifier: Modifier = Modifier, onSelect: (Int) -> Unit) {
    Row(
        modifier.fillMaxWidth().height(36.dp).clip(RoundedCornerShape(10.dp)).background(W.card2).padding(2.dp),
    ) {
        options.forEachIndexed { i, label ->
            Box(
                Modifier.weight(1f).fillMaxSize().clip(RoundedCornerShape(8.dp))
                    .background(if (i == selected) Color(0xFF3A4566) else Color.Transparent)
                    .clickable { onSelect(i) },
                contentAlignment = Alignment.Center,
            ) {
                Text(label, fontSize = 13.sp, fontWeight = if (i == selected) FontWeight.SemiBold else FontWeight.Medium, maxLines = 1)
            }
        }
    }
}

@Composable
fun AccentButton(
    text: String, modifier: Modifier = Modifier, icon: ImageVector? = null,
    enabled: Boolean = true, loading: Boolean = false, onClick: () -> Unit,
) {
    Row(
        modifier.height(50.dp).clip(CircleShape)
            .background(if (enabled) SolidColor(W.accent) else SolidColor(W.card2))
            .pressable(enabled = enabled && !loading, haptic = true, onClick = onClick)
            .padding(horizontal = 22.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (loading) {
            CircularProgressIndicator(Modifier.size(18.dp), color = W.onAccent, strokeWidth = 2.dp)
        } else {
            if (icon != null) {
                Icon(icon, null, tint = if (enabled) W.onAccent else W.secondary, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
            }
            Text(text, fontWeight = FontWeight.Bold, fontSize = 16.sp, color = if (enabled) W.onAccent else W.secondary)
        }
    }
}

@Composable
fun GhostButton(text: String, modifier: Modifier = Modifier, icon: ImageVector? = null, color: Color = Color.White, onClick: () -> Unit) {
    Row(
        modifier.height(36.dp).clip(CircleShape).background(W.card2).pressable(onClick = onClick).padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) {
            Icon(icon, null, tint = color, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(6.dp))
        }
        Text(text, fontWeight = FontWeight.SemiBold, color = color, fontSize = 15.sp)
    }
}

/** Tid kvar eller längd, som i iPhone-appen */
fun remainingLabel(e: Episode): String {
    val lib = WaveApp.library
    val p = WaveApp.player
    val isCurrent = p.current?.id == e.id
    if (lib.isPlayed(e) && !isCurrent) return tr("Spelad")
    val pos = if (isCurrent) p.position else lib.position(e)
    val total = if (isCurrent && p.duration > 0) p.duration else e.duration ?: 0.0
    if (total <= 0) return ""
    return if (pos > 10) "${shortDuration(maxOf(0.0, total - pos))} ${tr("kvar")}" else shortDuration(total)
}

/** Rund spelknapp med förloppsring */
@Composable
fun RoundPlayButton(e: Episode, size: Dp = 40.dp, white: Boolean = false) {
    val player = WaveApp.player
    val lib = WaveApp.library
    val isCurrent = player.current?.id == e.id
    val playing = isCurrent && player.isPlaying
    val played = lib.isPlayed(e)
    val total = if (isCurrent && player.duration > 0) player.duration else e.duration ?: 0.0
    val pos = if (isCurrent) player.position else lib.position(e)
    val fraction = if (total > 0 && pos > 15) (pos / total).toFloat().coerceIn(0f, 1f) else 0f
    val bounce = remember { androidx.compose.animation.core.Animatable(1f) }
    val wasPlaying = remember { booleanArrayOf(playing) }
    LaunchedEffect(playing) {
        // Bara när man trycker, inte när raden visas första gången
        if (wasPlaying[0] == playing) return@LaunchedEffect
        wasPlaying[0] = playing
        bounce.snapTo(0.7f)
        bounce.animateTo(1f, androidx.compose.animation.core.spring(dampingRatio = 0.4f, stiffness = 600f))
    }
    Box(
        Modifier.size(size).clip(CircleShape)
            .then(
                when {
                    white -> Modifier.background(Color.White)
                    playing -> Modifier.background(W.accent)
                    played -> Modifier.border(1.5.dp, Color.White.copy(alpha = 0.18f), CircleShape)
                    else -> Modifier.background(W.card2)
                },
            )
            .pressable(haptic = true) { if (isCurrent) player.toggle() else player.play(e) },
        contentAlignment = Alignment.Center,
    ) {
        if (!white && !playing && fraction > 0f) {
            Canvas(Modifier.fillMaxSize().padding(1.5.dp)) {
                drawArc(Color.White.copy(alpha = 0.14f), 0f, 360f, false, style = Stroke(3.dp.toPx()))
                drawArc(W.accent, -90f, 360f * fraction, false, style = Stroke(3.dp.toPx(), cap = StrokeCap.Round))
            }
        }
        Icon(
            when { played && !isCurrent -> Icons.Rounded.Check; playing -> Icons.Rounded.Pause; else -> Icons.Rounded.PlayArrow },
            if (playing) "Pausa" else "Spela",
            tint = when { white -> W.bg; played -> W.secondary; playing -> W.onAccent; else -> Color.White },
            // Liten studs när man trycker spela/pausa
            modifier = Modifier.size(size * 0.5f).graphicsLayer { val k = bounce.value; scaleX = k; scaleY = k },
        )
    }
}

/** Tre små staplar som studsar vid avsnittet som spelas (står still när det är pausat) */
@Composable
fun PlayingBars(animating: Boolean, color: Color = W.accent) {
    val t = androidx.compose.animation.core.rememberInfiniteTransition(label = "bars")
    val phases = listOf(0, 1, 2).map { i ->
        t.animateFloat(0.3f, 1f, androidx.compose.animation.core.infiniteRepeatable(
            androidx.compose.animation.core.tween(380 + i * 130, easing = androidx.compose.animation.core.FastOutSlowInEasing),
            androidx.compose.animation.core.RepeatMode.Reverse,
            androidx.compose.animation.core.StartOffset(i * 120)), label = "b$i")
    }
    val still = listOf(0.45f, 0.8f, 0.6f)
    Row(Modifier.size(13.dp, 12.dp), horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.Bottom) {
        for (i in 0..2) {
            val h = if (animating) phases[i].value else still[i]
            Box(Modifier.width(3.dp).fillMaxHeight(h).clip(RoundedCornerShape(2.dp)).background(color))
        }
    }
}

/** Nedladdning vid ett avsnitt: en ring som fylls medan det laddas ner, sedan en bock som poppar fram */
@Composable
fun DownloadIndicator(e: Episode) {
    val lib = WaveApp.library
    val progress = lib.downloadProgress[e.id]
    val done = lib.isDownloaded(e)
    androidx.compose.animation.AnimatedContent(
        when { progress != null -> 1; done -> 2; else -> 0 },
        transitionSpec = {
            (androidx.compose.animation.scaleIn(androidx.compose.animation.core.spring(0.5f, 500f), initialScale = 0.4f) +
                androidx.compose.animation.fadeIn()) togetherWith androidx.compose.animation.fadeOut()
        },
        label = "dl",
    ) { state ->
        when (state) {
            1 -> {
                val f by androidx.compose.animation.core.animateFloatAsState(maxOf(0.04f, lib.downloadProgress[e.id] ?: 1f), label = "f")
                Box(Modifier.padding(horizontal = 4.dp).size(19.dp), contentAlignment = Alignment.Center) {
                    Canvas(Modifier.fillMaxSize()) {
                        drawArc(Color.White.copy(alpha = 0.15f), 0f, 360f, false, style = Stroke(2.5.dp.toPx()))
                        drawArc(W.accent, -90f, 360f * f, false, style = Stroke(2.5.dp.toPx(), cap = StrokeCap.Round))
                    }
                    Icon(Icons.Rounded.ArrowDownward, "Laddar ner", tint = W.accent, modifier = Modifier.size(10.dp))
                }
            }
            2 -> Icon(Icons.Rounded.CheckCircle, "Nedladdad", tint = W.accent, modifier = Modifier.padding(horizontal = 4.dp).size(18.dp))
            else -> Spacer(Modifier.size(0.dp))
        }
    }
}

/** Avsnittsrad som i iPhone-appen: datum · tid, titel, podd */
@Composable
fun EpisodeRow(e: Episode, showArtwork: Boolean = true, chapter: Int? = null, highlight: List<String> = emptyList(), onOpen: () -> Unit) {
    val lib = WaveApp.library
    val played = lib.isPlayed(e)
    if (chapter != null) { ChapterRow(e, chapter, highlight, onOpen); return }
    Row(
        Modifier.fillMaxWidth().appear().clickable(onClick = onOpen).padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (showArtwork) {
            Artwork(e.artworkUrl, 56.dp, 8.dp)
            Spacer(Modifier.width(12.dp))
        }
        val meta = listOf(episodeLabel(e.pubDate), remainingLabel(e)).filter { it.isNotEmpty() }.joinToString(" · ")
        if (!showArtwork) {
            // I en podds lista: bara titeln, och datum och längd under (ingen beskrivning)
            Column(Modifier.weight(1f)) {
                Text(highlightedTitle(shortEpisodeTitle(e.title, e.podcastTitle), highlight), fontWeight = FontWeight.SemiBold, fontSize = 16.sp,
                    maxLines = 2, overflow = TextOverflow.Ellipsis, color = if (played) W.secondary else Color.White, lineHeight = 20.sp)
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = 3.dp)) {
                    if (WaveApp.player.current?.id == e.id) { PlayingBars(WaveApp.player.isPlaying); Spacer(Modifier.width(6.dp)) }
                    if (lib.isNew(e)) {
                        Box(Modifier.size(7.dp).clip(CircleShape).background(W.accent))
                        Spacer(Modifier.width(5.dp))
                    }
                    Text(meta, fontSize = 12.sp, color = W.secondary, maxLines = 1)
                }
            }
        } else
        Column(Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (WaveApp.player.current?.id == e.id) { PlayingBars(WaveApp.player.isPlaying); Spacer(Modifier.width(6.dp)) }
                Text(meta, fontSize = 12.sp, color = W.secondary, maxLines = 1)
                if (lib.isNew(e)) {
                    Spacer(Modifier.width(5.dp))
                    Box(Modifier.size(7.dp).clip(CircleShape).background(W.accent))
                }
            }
            Text(
                highlightedTitle(shortEpisodeTitle(e.title, e.podcastTitle), highlight), fontWeight = FontWeight.SemiBold, fontSize = 15.sp, maxLines = 2, overflow = TextOverflow.Ellipsis,
                color = if (played) W.secondary else Color.White, lineHeight = 19.sp,
            )
            if (showArtwork) {
                Text(e.podcastTitle, fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            } else if (!e.summary.isNullOrBlank()) {
                Text(e.summary, fontSize = 13.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(top = 1.dp))
            }
        }
        DownloadIndicator(e)
        EpisodeMenu(e)
        RoundPlayButton(e)
    }
}

/** Titeln med sökorden markerade i guld */
fun highlightedTitle(title: String, toks: List<String>): androidx.compose.ui.text.AnnotatedString {
    val folded = com.danielape.wave.EpisodeSearch.fold(title)
    return androidx.compose.ui.text.buildAnnotatedString {
        append(title)
        if (folded.length != title.length) return@buildAnnotatedString
        for (t in toks) {
            var from = 0
            while (true) {
                val i = folded.indexOf(t, from)
                if (i < 0 || t.isEmpty()) break
                addStyle(androidx.compose.ui.text.SpanStyle(color = W.accent), i, i + t.length)
                from = i + t.length
            }
        }
    }
}

/** Kompakt rad för ett kapitel i en ljudbok: nummer, titel och längd */
@Composable
private fun ChapterRow(e: Episode, n: Int, highlight: List<String>, onOpen: () -> Unit) {
    val lib = WaveApp.library
    val isCurrent = WaveApp.player.current?.id == e.id
    val played = lib.isPlayed(e) && !isCurrent
    Row(
        Modifier.fillMaxWidth().appear().clickable(onClick = onOpen).padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.width(28.dp), contentAlignment = Alignment.CenterEnd) {
            if (isCurrent) PlayingBars(WaveApp.player.isPlaying)
            else Text("$n", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = W.secondary,
                textAlign = androidx.compose.ui.text.style.TextAlign.End)
        }
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(highlightedTitle(shortEpisodeTitle(e.title, e.podcastTitle), highlight), fontWeight = FontWeight.SemiBold, fontSize = 16.sp, maxLines = 1,
                overflow = TextOverflow.Ellipsis, color = if (played) W.secondary else if (isCurrent) W.accent else Color.White)
            val left = remainingLabel(e)
            if (left.isNotEmpty()) Text(left, fontSize = 12.sp, color = W.secondary, maxLines = 1)
        }
        DownloadIndicator(e)
        EpisodeMenu(e)
        RoundPlayButton(e, size = 36.dp)
    }
}

@Composable
fun CompactEpisodeRow(e: Episode, modifier: Modifier = Modifier) {
    Row(modifier.padding(vertical = 2.dp), verticalAlignment = Alignment.CenterVertically) {
        Artwork(e.artworkUrl, 48.dp, 9.dp)
        Spacer(Modifier.width(12.dp))
        Column {
            Text(e.title, fontWeight = FontWeight.SemiBold, fontSize = 15.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Text(e.podcastTitle, fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

/** Poddruta med omslag, titel och upphovsman */
@Composable
fun PodcastTile(p: Podcast, size: Dp = 140.dp, badge: String? = null, onClick: () -> Unit) {
    Column(Modifier.width(size).appear().pressable(onClick = onClick)) {
        Box {
            Artwork(p.artworkUrl, size, 12.dp)
            // Språket (SV, EN, FI) i hörnet på omslaget
            LangBadge(p.languageCode, Modifier.align(Alignment.BottomEnd).padding(7.dp))
            if (p.hidden) {
                // Privat: syns bara för admin
                Icon(Icons.Rounded.Lock, null, tint = Color.White,
                    modifier = Modifier.padding(7.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.65f)).padding(5.dp).size(14.dp))
            } else if (badge != null) {
                Text(
                    badge, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, color = W.onAccent,
                    modifier = Modifier.padding(8.dp).clip(CircleShape).background(W.accent).padding(horizontal = 8.dp, vertical = 3.dp),
                )
            }
        }
        Text(p.title, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(top = 7.dp))
        if (p.author.isNotBlank()) {
            Text(p.author, fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

@Composable
fun EpisodeMenu(e: Episode, color: Color = W.secondary, extra: List<Pair<String, () -> Unit>> = emptyList()) {
    var open by remember { mutableStateOf(false) }
    val lib = WaveApp.library
    val context = LocalContext.current
    Box {
        Box(Modifier.size(40.dp).clip(CircleShape).clickable { open = true }, contentAlignment = Alignment.Center) {
            Icon(Icons.Rounded.MoreHoriz, "Fler val", tint = color)
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }, containerColor = W.card2) {
            val items = buildList<Pair<String, () -> Unit>> {
                add("Om avsnittet" to { Nav.push(Route.Ep(e)) })
                add("Spela härnäst" to { lib.playNext(e); WaveApp.toast("Spelas härnäst") })
                add("Lägg sist i kön" to { lib.enqueue(e); WaveApp.toast("Tillagd i kön") })
                add((if (lib.isSaved(e)) "Ta bort från sparade" else "Spara avsnitt") to { lib.toggleSaved(e) })
                when {
                    lib.isDownloaded(e) -> add("Ta bort nedladdning" to { lib.deleteDownload(e) })
                    lib.downloading[e.id] == true -> Unit
                    else -> add("Ladda ner" to { lib.download(e); WaveApp.toast("Laddar ner…") })
                }
                add((if (lib.isPlayed(e)) "Markera som ospelad" else "Markera som spelad") to { lib.setPlayed(e, !lib.isPlayed(e)) })
                add("Dela" to { share(context, e) })
                addAll(extra)
            }
            items.forEach { (label, action) ->
                DropdownMenuItem(text = { Text(label) }, onClick = { open = false; action() })
            }
        }
    }
}

fun share(context: android.content.Context, e: Episode) {
    val send = android.content.Intent(android.content.Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(android.content.Intent.EXTRA_TEXT, "${e.title} – ${e.podcastTitle}\n${e.audioUrl}")
    }
    context.startActivity(android.content.Intent.createChooser(send, "Dela avsnitt"))
}

@Composable
fun DownloadIcon(e: Episode, tint: Color = W.secondary) {
    val lib = WaveApp.library
    when {
        lib.downloading[e.id] == true -> CircularProgressIndicator(Modifier.size(20.dp), color = W.accent, strokeWidth = 2.dp)
        lib.isDownloaded(e) -> Icon(Icons.Rounded.DownloadDone, "Nedladdat", tint = W.accent)
        else -> Icon(Icons.Rounded.Download, "Ladda ner", tint = tint)
    }
}

@Composable
fun EmptyState(icon: ImageVector, title: String, text: String, action: (@Composable () -> Unit)? = null) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 36.dp, vertical = 48.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Icon(icon, null, tint = W.accent, modifier = Modifier.size(42.dp))
        Spacer(Modifier.height(12.dp))
        Text(title, fontWeight = FontWeight.Bold, fontSize = 20.sp)
        Spacer(Modifier.height(6.dp))
        Text(text, color = W.secondary, fontSize = 15.sp, textAlign = TextAlign.Center)
        if (action != null) {
            Spacer(Modifier.height(18.dp))
            action()
        }
    }
}

/** Rund profilbild med första bokstaven i guld */
@Composable
fun ProfileAvatar(size: Dp = 40.dp, onClick: (() -> Unit)? = null) {
    val name = WaveApp.prefs.name
    val letter = name.trim().firstOrNull()?.uppercase() ?: ""
    Box(
        Modifier.size(size).clip(CircleShape)
            .background(Brush.linearGradient(listOf(W.accent2, W.deep)))
            .then(if (onClick != null) Modifier.pressable(onClick = onClick) else Modifier),
        contentAlignment = Alignment.Center,
    ) {
        if (letter.isNotEmpty()) {
            Text(letter, fontWeight = FontWeight.ExtraBold, fontSize = (size.value * 0.42f).sp, color = W.onAccent)
        } else {
            Icon(Icons.Rounded.Person, null, tint = W.onAccent, modifier = Modifier.size(size * 0.5f))
        }
    }
}


/**
 * Tonar in och glider upp när något visas första gången (som på iPhone). Varje rad animeras bara
 * en gång, även om man scrollar bort och tillbaka.
 */
/** Raderna visas direkt (ingen intoning), så inget ser tomt ut medan man scrollar */
fun Modifier.appear(): Modifier = this

/** Trycker man på ett avsnitt spelas det (om det inte redan är igång) och spelaren glider upp nerifrån */
fun playAndOpen(e: Episode) {
    val player = WaveApp.player
    if (player.current?.id != e.id) player.play(e)
    Nav.nowPlaying = true
}

/** Märkning bredvid rubrikerna på Hem: "podcast" eller "audiobook" */
@Composable
fun KindTag(kind: String) {
    val book = kind == "audiobook"
    val c = if (book) Color(0xFF8CC7F2) else W.accent
    Row(
        Modifier.clip(CircleShape).background(c.copy(alpha = 0.15f)).padding(horizontal = 7.dp, vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (book) Icons.Rounded.AutoStories else Icons.Rounded.Mic, null, tint = c, modifier = Modifier.size(11.dp))
        Spacer(Modifier.width(4.dp))
        Text(if (book) "Ljudbok" else "Podcast", color = c, fontSize = 11.sp, fontWeight = FontWeight.Bold)
    }
}

/** Liten märkning med språket (SV, EN, FI) på omslagen */
@Composable
fun LangBadge(code: String, modifier: Modifier = Modifier) {
    androidx.compose.material3.Text(
        code.uppercase(), color = Color.White, fontSize = 9.sp, fontWeight = FontWeight.ExtraBold,
        modifier = modifier.clip(RoundedCornerShape(5.dp)).background(Color.Black.copy(alpha = 0.6f)).padding(horizontal = 5.dp, vertical = 2.dp),
    )
}


/**
 * Rader med poddar (eller ljudböcker) sorterade efter språk: "Poddar på finska" osv.
 * Appens eget språk visas först.
 */
fun androidx.compose.foundation.lazy.LazyListScope.languageRows(
    list: List<com.danielape.wave.Podcast>, books: Boolean = false, keyPrefix: String, limit: Int = 15,
) {
    val names = mapOf("sv" to "svenska", "fi" to "finska", "en" to "engelska")
    val order = listOf(I18n.lang) + listOf("fi", "sv", "en").filter { it != I18n.lang }
    val grouped = list.groupBy { it.languageCode }
    for (code in order) {
        val pods = grouped[code] ?: continue
        if (pods.size < 2) continue
        val name = names[code] ?: continue
        item(key = keyPrefix + "lh" + code) {
            val title = if (books) "Ljudböcker på $name" else "Poddar på $name"
            SectionHeader(title, actionTitle = "Visa alla", kind = if (books) "audiobook" else "podcast") { Nav.push(Route.Category(title, books, code)) }
        }
        item(key = keyPrefix + "lr" + code) {
            androidx.compose.foundation.lazy.LazyRow(
                contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                items(pods.take(limit), key = { keyPrefix + code + it.feedUrl }) { p -> PodcastTile(p) { Nav.push(Route.Pod(p)) } }
            }
        }
    }
}


/** Tidslinjen i vald stil. Vågen gungar medan det spelas. */
@androidx.compose.runtime.Composable
fun ScrubberTrack(style: String, fraction: Float, dragging: Boolean, playing: Boolean, barHeight: androidx.compose.ui.unit.Dp, knob: androidx.compose.ui.unit.Dp, modifier: Modifier = Modifier) {
    val accent = W.accent
    val phase = if (style == "wave" && playing) {
        val t = androidx.compose.animation.core.rememberInfiniteTransition(label = "wave")
        t.animateFloat(0f, (2 * Math.PI).toFloat(),
            androidx.compose.animation.core.infiniteRepeatable(androidx.compose.animation.core.tween(1000, easing = androidx.compose.animation.core.LinearEasing)), label = "phase").value
    } else 0f
    androidx.compose.foundation.Canvas(modifier) {
        val w = size.width; val mid = size.height / 2
        val x = w * fraction
        val h = barHeight.toPx(); val k = knob.toPx()
        fun bar(a: Float, b: Float, hh: Float, c: Color) = drawRoundRect(c, Offset(a, mid - hh / 2),
            androidx.compose.ui.geometry.Size(maxOf(0f, b - a), hh), androidx.compose.ui.geometry.CornerRadius(hh / 2))
        fun dot() = drawCircle(Color.White, k / 2, Offset(x.coerceIn(k / 2, w - k / 2), mid))
        when (style) {
            "thick" -> {
                val hh = h * 2.4f
                bar(0f, w, hh, Color.White.copy(alpha = 0.2f)); bar(0f, maxOf(hh, x), hh, accent)
                if (dragging) dot()
            }
            "wave" -> {
                val amp = if (dragging) 0f else 3.5.dp.toPx()
                val len = 26.dp.toPx()
                val path = androidx.compose.ui.graphics.Path()
                path.moveTo(0f, mid + amp * kotlin.math.sin(phase))
                var px = 0f
                while (px < x) {
                    px = minOf(x, px + 1.5f)
                    path.lineTo(px, mid + amp * kotlin.math.sin(px / len * 2f * Math.PI.toFloat() + phase))
                }
                drawLine(Color.White.copy(alpha = 0.25f), Offset(minOf(w, x + 4.dp.toPx()), mid), Offset(w, mid), 3.dp.toPx(), androidx.compose.ui.graphics.StrokeCap.Round)
                drawPath(path, Color.White, style = androidx.compose.ui.graphics.drawscope.Stroke(3.5.dp.toPx(), cap = androidx.compose.ui.graphics.StrokeCap.Round, join = androidx.compose.ui.graphics.StrokeJoin.Round))
                val mh = (if (dragging) 22.dp else 16.dp).toPx(); val mw = 5.dp.toPx()
                drawRoundRect(Color.White, Offset((x - mw / 2).coerceIn(0f, w - mw), mid - mh / 2), androidx.compose.ui.geometry.Size(mw, mh), androidx.compose.ui.geometry.CornerRadius(mw / 2))
            }
            "dots" -> {
                val n = maxOf(8, (w / 9.dp.toPx()).toInt())
                val step = w / n
                for (i in 0 until n) {
                    val cx = step * (i + 0.5f)
                    val on = cx <= x
                    drawCircle(if (on) Color.White else Color.White.copy(alpha = 0.25f), (if (on) 5.dp else 4.dp).toPx() / 2, Offset(cx, mid))
                }
                dot()
            }
            else -> {
                bar(0f, w, h, Color.White.copy(alpha = 0.25f)); bar(0f, maxOf(h, x), h, Color.White)
                dot()
            }
        }
    }
}
