package com.danielape.wave.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.WaveApp

@Composable
fun OnboardingScreen() {
    val prefs = WaveApp.prefs
    var step by remember { mutableIntStateOf(0) }
    var name by remember { mutableStateOf(prefs.name) }

    fun finish() {
        prefs.updateName(name.trim())
        prefs.updateOnboarded(true)
    }

    Box(
        Modifier
            .fillMaxSize()
            .background(W.bg)
            .blockTouches()
            .statusBarsPadding()
            .navigationBarsPadding()
            .imePadding(),
    ) {
        AnimatedContent(
            targetState = step,
            transitionSpec = {
                (slideInHorizontally(tween(320)) { it / 3 } + fadeIn(tween(260)))
                    .togetherWith(slideOutHorizontally(tween(320)) { -it / 4 } + fadeOut(tween(200)))
            },
            label = "onb",
        ) { s ->
            Column(Modifier.fillMaxSize().padding(28.dp)) {
                if (s == 0) {
                    Spacer(Modifier.weight(1f))
                    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                        androidx.compose.foundation.Image(
                            painter = androidx.compose.ui.res.painterResource(com.danielape.wave.R.drawable.mark),
                            contentDescription = "Athena",
                            modifier = Modifier.size(92.dp),
                        )
                        Spacer(Modifier.height(28.dp))
                        Text("Athena", fontSize = 44.sp, fontWeight = FontWeight.SemiBold,
                            fontFamily = androidx.compose.ui.text.font.FontFamily.Serif, color = W.accent2)
                        Spacer(Modifier.height(10.dp))
                        Text("Utvalda poddar, samlade på ett ställe.", fontSize = 16.sp, color = W.secondary)
                    }
                    Spacer(Modifier.weight(1f))
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = androidx.compose.foundation.layout.Arrangement.SpaceEvenly) {
                        Feature(Icons.Rounded.Explore, "Utforska")
                        Feature(Icons.Rounded.Headphones, "Fortsätt där\ndu slutade")
                        Feature(Icons.Rounded.Download, "Lyssna\nutan nät")
                    }
                    Spacer(Modifier.height(36.dp))
                    Dots(0)
                    Spacer(Modifier.height(22.dp))
                    AccentButton("Kom igång", Modifier.fillMaxWidth()) { step = 1 }
                } else {
                    Spacer(Modifier.weight(1f))
                    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("Vad heter du?", fontSize = 30.sp, fontWeight = FontWeight.SemiBold,
                            fontFamily = androidx.compose.ui.text.font.FontFamily.Serif, color = W.accent2)
                        Spacer(Modifier.height(8.dp))
                        Text("Visas i din profil. Du kan hoppa över.", fontSize = 16.sp, color = W.secondary)
                        Spacer(Modifier.height(36.dp))
                        Box(Modifier.width(280.dp), contentAlignment = Alignment.Center) {
                            if (name.isEmpty()) Text("Ditt namn", fontSize = 20.sp, color = W.secondary.copy(alpha = 0.6f))
                            androidx.compose.foundation.text.BasicTextField(
                                value = name, onValueChange = { name = it.take(30) }, singleLine = true,
                                textStyle = androidx.compose.ui.text.TextStyle(color = Color.White, fontSize = 20.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center),
                                cursorBrush = androidx.compose.ui.graphics.SolidColor(W.accent),
                                keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = ImeAction.Done),
                                keyboardActions = KeyboardActions(onDone = { finish() }),
                                modifier = Modifier.fillMaxWidth().padding(vertical = 14.dp),
                            )
                        }
                        Box(Modifier.width(280.dp).height(1.dp).background(Color.White.copy(alpha = 0.15f)))
                    }
                    Spacer(Modifier.weight(2f))
                    Dots(1)
                    Spacer(Modifier.height(22.dp))
                    AccentButton("Börja lyssna", Modifier.fillMaxWidth()) { finish() }
                }
            }
        }
    }
}

@Composable
private fun Feature(icon: ImageVector, text: String) {
    Column(Modifier.width(96.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Icon(icon, null, tint = W.accent, modifier = Modifier.size(22.dp))
        Spacer(Modifier.height(8.dp))
        Text(text, color = W.secondary, fontSize = 12.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center, lineHeight = 16.sp)
    }
}

@Composable
private fun Dots(page: Int) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = androidx.compose.foundation.layout.Arrangement.Center) {
        repeat(2) { i ->
            Box(
                Modifier.padding(horizontal = 3.dp).width(if (i == page) 18.dp else 6.dp).height(6.dp)
                    .clip(RoundedCornerShape(3.dp)).background(if (i == page) W.accent else Color.White.copy(alpha = 0.18f)),
            )
        }
    }
}
