package com.danielape.wave.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.R
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Uppstartsanimation: ugglan tonar fram, namnet glider upp, sedan bleknar allt bort mot appen. */
@Composable
fun SplashScreen(onFinish: () -> Unit) {
    val mark = remember { Animatable(0f) }
    val name = remember { Animatable(0f) }
    val out = remember { Animatable(0f) }

    LaunchedEffect(Unit) {
        launch { mark.animateTo(1f, tween(550, easing = LinearOutSlowInEasing)) }
        delay(250)
        name.animateTo(1f, tween(450, easing = LinearOutSlowInEasing))
        delay(700)
        out.animateTo(1f, tween(350, easing = FastOutSlowInEasing))
        onFinish()
    }

    Box(
        Modifier.fillMaxSize().graphicsLayer { alpha = 1f - out.value }.background(W.bg).blockTouches(),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
            modifier = Modifier.graphicsLayer { val s = 1f + 0.06f * out.value; scaleX = s; scaleY = s },
        ) {
            Image(
                painterResource(R.drawable.mark), contentDescription = null,
                modifier = Modifier.size(96.dp).graphicsLayer {
                    val s = 0.82f + 0.18f * mark.value
                    scaleX = s; scaleY = s; alpha = mark.value
                },
            )
            Spacer(Modifier.height(22.dp))
            Text(
                "Athena", fontSize = 34.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Serif, color = W.accent2,
                modifier = Modifier.graphicsLayer { alpha = name.value; translationY = (1f - name.value) * 10.dp.toPx() },
            )
        }
    }
}
