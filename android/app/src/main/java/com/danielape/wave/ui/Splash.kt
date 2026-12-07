package com.danielape.wave.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.R
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

private const val TOTAL = 2.8f

/**
 * Uppstartsanimation, "The home of voices" (samma som på iPhone):
 * en röst i form av guldstaplar svänger, drar ihop sig och blir ugglan,
 * sedan kommer namnet och sloganen fram och allt tonar bort mot appen.
 */
@Composable
fun SplashScreen(onFinish: () -> Unit) {
    var t by remember { mutableFloatStateOf(0f) }

    LaunchedEffect(Unit) {
        val start = withFrameNanos { it }
        while (t < TOTAL) {
            withFrameNanos { now -> t = (now - start) / 1_000_000_000f }
        }
        onFinish()
    }

    val collapse = easeInOut((t - 0.75f) / 0.35f)
    val mark = easeOutBack((t - 0.85f) / 0.55f)
    val markAlpha = easeOut((t - 0.85f) / 0.3f)
    val glow = easeOut((t - 0.85f) / 0.9f)
    val name = easeOut((t - 1.15f) / 0.55f)
    val slogan = easeOut((t - 1.5f) / 0.5f)
    val out = easeIn((t - 2.45f) / 0.35f)

    Box(
        Modifier.fillMaxSize().graphicsLayer { alpha = 1f - out }.background(W.bg).blockTouches(),
        contentAlignment = Alignment.Center,
    ) {
        // Mjukt guldsken bakom ugglan
        Canvas(Modifier.size(400.dp).graphicsLayer { translationY = -40.dp.toPx() }) {
            val r = (90f + 90f * glow).dp.toPx()
            drawCircle(Brush.radialGradient(listOf(W.accent.copy(alpha = 0.22f * glow), W.accent.copy(alpha = 0f)), center, r), r, center)
        }

        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier.graphicsLayer {
                val s = 1f + 0.05f * out; scaleX = s; scaleY = s; translationY = -20.dp.toPx()
            },
        ) {
            Box(Modifier.height(100.dp).width(160.dp), contentAlignment = Alignment.Center) {
                // Rösten: sju staplar som rör sig som tal
                Canvas(Modifier.size(width = 100.dp, height = 70.dp).graphicsLayer { scaleX = 1f - 0.75f * collapse; alpha = 1f - collapse }) {
                    val w = 6.dp.toPx(); val gap = 7.dp.toPx()
                    val totalW = 7 * w + 6 * gap
                    val x0 = (size.width - totalW) / 2
                    val brush = Brush.linearGradient(listOf(W.accent2, W.accent, W.deep), Offset.Zero, Offset(size.width, size.height))
                    for (i in 0 until 7) {
                        val appear = easeOut((t - i * 0.045f) / 0.3f)
                        val wave = 0.3f + 0.7f * abs(sin(t * 7.5f + i * 0.95f)) * (1f - 0.35f * abs(i - 3f) / 3f)
                        val h = max(w, 64.dp.toPx() * wave * appear * (1f - collapse))
                        drawRoundRect(brush, Offset(x0 + i * (w + gap), (size.height - h) / 2), Size(w, h), CornerRadius(w / 2))
                    }
                }
                Image(
                    painterResource(R.drawable.mark), contentDescription = null,
                    modifier = Modifier.size(96.dp).graphicsLayer {
                        val s = 0.6f + 0.4f * mark; scaleX = s; scaleY = s; alpha = markAlpha
                    },
                )
            }
            Text(
                "Athena", fontSize = 36.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Serif, color = W.accent2,
                letterSpacing = (14f * (1f - name)).sp,
                modifier = Modifier.padding(top = 22.dp).graphicsLayer { alpha = name; translationY = (1f - name) * 8.dp.toPx() },
            )
            Text(
                "The home of voices", fontSize = 15.sp, color = W.secondary, letterSpacing = 1.2.sp,
                modifier = Modifier.padding(top = 8.dp).graphicsLayer { alpha = slogan; translationY = (1f - slogan) * 6.dp.toPx() },
            )
        }
    }
}

private fun clamp(x: Float) = min(1f, max(0f, x))
private fun easeOut(x: Float): Float { val p = clamp(x); return 1f - (1f - p).pow(3) }
private fun easeIn(x: Float): Float { val p = clamp(x); return p * p * p }
private fun easeInOut(x: Float): Float { val p = clamp(x); return if (p < 0.5f) 4f * p * p * p else 1f - (-2f * p + 2f).pow(3) / 2f }
private fun easeOutBack(x: Float): Float {
    val p = clamp(x); val c1 = 1.4f; val c3 = c1 + 1f
    return 1f + c3 * (p - 1f).pow(3) + c1 * (p - 1f).pow(2)
}
