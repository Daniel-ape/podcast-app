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

private const val TOTAL = 1.9f

/**
 * Uppstartsanimation: bara ugglan (samma som på iPhone). Den tonar fram med ett svagt
 * guldsken, vilar kort och växer sedan lite medan den bleknar bort mot appen.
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

    val appear = easeOut(t / 0.7f)
    val glow = easeOut((t - 0.15f) / 0.9f)
    val out = easeInOut((t - 1.45f) / 0.45f)

    Box(
        Modifier.fillMaxSize().graphicsLayer { alpha = 1f - out }.background(W.bg).blockTouches(),
        contentAlignment = Alignment.Center,
    ) {
        Canvas(Modifier.size(360.dp)) {
            val r = 150.dp.toPx()
            drawCircle(Brush.radialGradient(listOf(W.accent.copy(alpha = 0.18f * glow), W.accent.copy(alpha = 0f)), center, r), r, center)
        }
        Image(
            painterResource(R.drawable.mark), contentDescription = null,
            modifier = Modifier.size(104.dp).graphicsLayer {
                val s = 0.88f + 0.12f * appear + 0.08f * out; scaleX = s; scaleY = s; alpha = appear
            },
        )
    }
}

private fun clamp(x: Float) = min(1f, max(0f, x))
private fun easeOut(x: Float): Float { val p = clamp(x); return 1f - (1f - p).pow(3) }
private fun easeInOut(x: Float): Float { val p = clamp(x); return if (p < 0.5f) 4f * p * p * p else 1f - (-2f * p + 2f).pow(3) / 2f }
