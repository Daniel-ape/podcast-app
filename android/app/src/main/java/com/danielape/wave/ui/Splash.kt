package com.danielape.wave.ui

import android.os.Build
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/** Hela animationen tar 3,5 s (samma rörelser som v3, bara lugnare) */
private const val SLOW = 3.5f / 1.85f
val SplashLight = Color(0xFFF3EEE2)
private val ExpoOut = CubicBezierEasing(0.16f, 1f, 0.3f, 1f)
private val PopOut = CubicBezierEasing(0.3f, 1.4f, 0.5f, 1f)

/**
 * Uppstartsanimation (ca 1,5 s), samma som på iPhone:
 * 1. ugglan avslöjas nerifrån på ljus bakgrund, med slutna ögon,
 * 2. kort paus,
 * 3. ögonen öppnas samtidigt som en blå yta växer ut från mitten och tar över skärmen.
 * Sedan tonar allt bort mot appen.
 */
@Composable
fun SplashScreen(lite: Boolean = false, onFinish: () -> Unit) {
    var t by remember { mutableFloatStateOf(0f) }

    LaunchedEffect(Unit) {
        val start = withFrameNanos { it }
        while (t < 1.85f) {
            withFrameNanos { now -> t = (now - start) / 1_000_000_000f / SLOW }
        }
        onFinish()
    }

    val reveal = ExpoOut.transform(clamp((t - 0.05f) / 0.45f))
    val eye = PopOut.transform(clamp((t - 0.5f) / 0.45f))
    val wipe = ExpoOut.transform(clamp((t - 0.5f) / 1.0f))
    val out = easeInOut((t - 1.55f) / 0.3f)

    BoxWithConstraints(
        Modifier.fillMaxSize().graphicsLayer { alpha = 1f - out }.background(SplashLight).blockTouches(),
        contentAlignment = Alignment.Center,
    ) {
        val w = min(min(maxWidth, maxHeight) * 0.52f, 300.dp)
        val h = w * (700f / 724f)

        // Ljus yta med mörk uggla som avslöjas nerifrån
        Owl(
            W.bg, eye,
            Modifier.size(w, h)
                .graphicsLayer {
                    val s = 0.96f + 0.04f * reveal
                    scaleX = s; scaleY = s; alpha = reveal
                    translationY = 26.dp.toPx() * (1f - reveal)
                }
                .then(if (!lite && Build.VERSION.SDK_INT >= 31 && reveal < 0.99f) Modifier.blur((8f * (1f - reveal)).dp) else Modifier)
                .drawWithContent { clipRect(top = size.height * (1f - reveal)) { this@drawWithContent.drawContent() } },
        )

        // Blå yta som växer ut från mitten, med ljus uggla
        Box(
            Modifier.fillMaxSize()
                .then(
                    if (lite) Modifier.drawWithContent {
                        // Tv: bara klipp till cirkeln (inget extra lager över hela skärmen, det hackade på tv-apparater)
                        val r = 0.8f * sqrt(size.width * size.width + size.height * size.height) / sqrt(2f) * wipe
                        if (r > 0.5f) clipPath(Path().apply { addOval(androidx.compose.ui.geometry.Rect(center, r)) }) {
                            this@drawWithContent.drawContent()
                        }
                    } else Modifier
                        .graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)
                        .drawWithContent {
                    val r = 0.8f * sqrt(size.width * size.width + size.height * size.height) / sqrt(2f) * wipe
                    drawContent()
                    // Behåll bara cirkeln: allt utanför raderas
                    val p = Path().apply {
                        addRect(androidx.compose.ui.geometry.Rect(0f, 0f, size.width, size.height))
                        addOval(androidx.compose.ui.geometry.Rect(center, r))
                        fillType = androidx.compose.ui.graphics.PathFillType.EvenOdd
                    }
                    drawPath(p, Color.Black, blendMode = BlendMode.Clear)
                        }
                )
                .background(W.bg),
            contentAlignment = Alignment.Center,
        ) {
            Owl(SplashLight, eye, Modifier.size(w, h))
        }
    }
}

/** Ugglan ritad som i logotypens SVG (viewBox 150 170 724 700). eye = 0 ger slutna ögon, 1 öppna. */
@Composable
fun Owl(color: Color, eye: Float, modifier: Modifier = Modifier) {
    Canvas(modifier.graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)) { drawOwl(color, eye) }
}

private fun DrawScope.drawOwl(color: Color, eye: Float) {
    val s = min(size.width / 724f, size.height / 700f)
    val ox = (size.width - 724f * s) / 2f - 150f * s
    val oy = (size.height - 700f * s) / 2f - 170f * s
    fun p(x: Float, y: Float) = Offset(ox + x * s, oy + y * s)

    val body = Path().apply {
        p(240f, 796f).let { moveTo(it.x, it.y) }
        listOf(406f to 226f, 512f to 304f, 618f to 226f, 784f to 796f).forEach { (x, y) -> p(x, y).let { lineTo(it.x, it.y) } }
        close()
    }
    drawPath(body, color)
    drawPath(body, color, style = Stroke(width = 20f * s, join = StrokeJoin.Round))

    // Hål: dörrvalvet, ögonen och näbben
    val door = Path().apply {
        p(392f, 820f).let { moveTo(it.x, it.y) }
        p(392f, 740f).let { lineTo(it.x, it.y) }
        for (i in 1..32) {
            val a = PI + PI * i / 32
            p(512f + 120f * cos(a).toFloat(), 740f + 120f * sin(a).toFloat()).let { lineTo(it.x, it.y) }
        }
        p(632f, 820f).let { lineTo(it.x, it.y) }
        close()
    }
    drawPath(door, Color.Black, blendMode = BlendMode.Clear)

    if (eye > 0.001f) {
        drawCircle(Color.Black, 56f * eye * s, p(438f, 474f), blendMode = BlendMode.Clear)
        drawCircle(Color.Black, 56f * eye * s, p(586f, 474f), blendMode = BlendMode.Clear)
        val beak = Path().apply {
            p(512f - 22f * eye, 572f - 24f * eye).let { moveTo(it.x, it.y) }
            p(512f + 22f * eye, 572f - 24f * eye).let { lineTo(it.x, it.y) }
            p(512f, 572f + 24f * eye).let { lineTo(it.x, it.y) }
            close()
        }
        drawPath(beak, Color.Black, blendMode = BlendMode.Clear)
        drawCircle(color, 26f * eye * s, p(438f, 474f))
        drawCircle(color, 26f * eye * s, p(586f, 474f))
    }
}

private fun clamp(x: Float) = min(1f, max(0f, x))
private fun easeInOut(x: Float): Float { val p = clamp(x); return if (p < 0.5f) 4f * p * p * p else 1f - (-2f * p + 2f).pow(3) / 2f }
