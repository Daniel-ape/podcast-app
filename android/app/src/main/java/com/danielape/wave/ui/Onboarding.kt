package com.danielape.wave.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.border
import androidx.compose.ui.layout.layout
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.School
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Group
import androidx.compose.material.icons.rounded.WbSunny
import androidx.compose.material.icons.rounded.WorkOutline
import androidx.compose.material.icons.rounded.Newspaper
import androidx.compose.material.icons.rounded.TheaterComedy
import androidx.compose.material.icons.rounded.Memory
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.EmojiEvents
import androidx.compose.material.icons.rounded.Science
import androidx.compose.material.icons.rounded.ChatBubbleOutline
import androidx.compose.material.icons.rounded.MenuBook
import androidx.compose.material.icons.rounded.SentimentSatisfied
import androidx.compose.material.icons.rounded.Search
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
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = androidx.compose.foundation.layout.Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                        androidx.compose.foundation.Image(
                            painter = androidx.compose.ui.res.painterResource(com.danielape.wave.R.drawable.mark),
                            contentDescription = null, modifier = Modifier.size(46.dp),
                        )
                        Spacer(Modifier.width(12.dp))
                        Text("Athena", fontSize = 42.sp, fontWeight = FontWeight.SemiBold,
                            fontFamily = androidx.compose.ui.text.font.FontFamily.Serif, color = W.accent2)
                    }
                    Spacer(Modifier.height(12.dp))
                    Text("Utvalda poddar, samlade på ett ställe", fontSize = 16.sp, color = W.secondary,
                        modifier = Modifier.fillMaxWidth(), textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                    Spacer(Modifier.height(40.dp))
                    WelcomeGrid(Modifier.padding(horizontal = 0.dp).layout { m, c ->
                        // Rutnätet går ut till skärmkanterna trots sidans marginal
                        val extra = 28.dp.roundToPx() * 2
                        val p = m.measure(c.copy(maxWidth = c.maxWidth + extra, minWidth = c.maxWidth + extra))
                        layout(c.maxWidth, p.height) { p.place(-extra / 2, 0) }
                    })
                    Spacer(Modifier.weight(1f))
                    Dots(0)
                    Spacer(Modifier.height(22.dp))
                    // Konton kommer senare – knapparna syns men går inte att trycka på än
                    SoonButton("Skapa konto", filled = true)
                    Spacer(Modifier.height(10.dp))
                    SoonButton("Logga in", filled = false)
                    Spacer(Modifier.height(4.dp))
                    Box(
                        Modifier.fillMaxWidth().height(48.dp).clip(CircleShape).pressable { step = 1 },
                        contentAlignment = Alignment.Center,
                    ) {
                        Text("Fortsätt utan konto", color = W.accent2, fontWeight = FontWeight.SemiBold, fontSize = 16.sp)
                    }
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

private val gridCategories = listOf(
    Triple("True crime", Icons.Rounded.Search, listOf(0xFF1C2A54, 0xFF2C4A8F)),
    Triple("Humor", Icons.Rounded.SentimentSatisfied, listOf(0xFF3B1F2C, 0xFF7A3A55)),
    Triple("Historia", Icons.Rounded.MenuBook, listOf(0xFF0F2F4F, 0xFF2E6BA0)),
    Triple("Samtal", Icons.Rounded.ChatBubbleOutline, listOf(0xFF6B5A2E, 0xFFC9B27C)),
    Triple("Vetenskap", Icons.Rounded.Science, listOf(0xFF20253F, 0xFF4B5480)),
    Triple("Sport", Icons.Rounded.EmojiEvents, listOf(0xFF2E2340, 0xFF5C4A86)),
    Triple("Hälsa", Icons.Rounded.FavoriteBorder, listOf(0xFF123B3A, 0xFF2C7A72)),
    Triple("Teknik", Icons.Rounded.Memory, listOf(0xFF1C2A54, 0xFF2C4A8F)),
    Triple("Kultur", Icons.Rounded.TheaterComedy, listOf(0xFF4A3A1A, 0xFF9E8650)),
    Triple("Nyheter", Icons.Rounded.Newspaper, listOf(0xFF0F2F4F, 0xFF2E6BA0)),
    Triple("Ekonomi", Icons.Rounded.WorkOutline, listOf(0xFF20253F, 0xFF4B5480)),
    Triple("Fritid", Icons.Rounded.WbSunny, listOf(0xFF6B5A2E, 0xFFC9B27C)),
    Triple("Familj", Icons.Rounded.Group, listOf(0xFF3B1F2C, 0xFF7A3A55)),
    Triple("Musik", Icons.Rounded.MusicNote, listOf(0xFF2E2340, 0xFF5C4A86)),
    Triple("Lärande", Icons.Rounded.School, listOf(0xFF123B3A, 0xFF2C7A72)),
    Triple("Politik", Icons.Rounded.AccountBalance, listOf(0xFF4A3A1A, 0xFF9E8650)),
)

/** Rutnät med poddomslag från katalogen, blandat med kategorirutor (som i Podme) */
@Composable
private fun WelcomeGrid(modifier: Modifier = Modifier) {
    val covers = com.danielape.wave.WaveApp.catalog.podcasts.mapNotNull { it.artworkUrl }
    val slots = if (covers.isEmpty()) 0 else minOf(24, maxOf(covers.size, minOf(covers.size * 4, 24)))
    var c = 0
    var k = 0
    // Omslagen hamnar på platser som syns mitt på skärmen först
    val priority = listOf(2, 9, 13, 20, 3, 8, 14, 19, 1, 10, 15, 21, 4, 7, 12, 18, 0, 6, 16, 22, 5, 11, 17, 23)
    val coverAt = priority.take(slots).toSet()
    val tiles: List<Any> = (0 until 24).map { i ->
        if (i in coverAt) covers[(c++) % covers.size] else (k++) % gridCategories.size
    }
    val offsets = listOf(-40, -88, -20, -70)
    Column(modifier.fillMaxWidth().clipToBounds(), verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(10.dp)) {
        for (r in 0 until 4) {
            Row(
                Modifier.wrapContentWidth(Alignment.Start, unbounded = true).offset(x = offsets[r].dp),
                horizontalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(10.dp),
            ) {
                for (i in 0 until 6) {
                    when (val t = tiles[r * 6 + i]) {
                        is String -> Artwork(t, 88.dp, 14.dp)
                        is Int -> {
                            val (label, icon, colors) = gridCategories[t]
                            Box(
                                Modifier.size(88.dp).clip(RoundedCornerShape(14.dp))
                                    .background(Brush.linearGradient(colors.map { Color(it) })).padding(10.dp),
                            ) {
                                Box(
                                    Modifier.size(30.dp).clip(RoundedCornerShape(9.dp)).background(Color.White.copy(alpha = 0.14f)),
                                    contentAlignment = Alignment.Center,
                                ) { Icon(icon, null, tint = Color.White, modifier = Modifier.size(17.dp)) }
                                Text(label, fontSize = 12.5.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1,
                                    modifier = Modifier.align(Alignment.BottomStart))
                            }
                        }
                    }
                }
            }
        }
    }
}

/** Knapp för något som inte finns än: syns, men är avstängd och märkt "Kommer snart" */
@Composable
private fun SoonButton(text: String, filled: Boolean) {
    Row(
        Modifier.fillMaxWidth().height(50.dp).clip(CircleShape)
            .background(if (filled) W.accent.copy(alpha = 0.45f) else Color.White.copy(alpha = 0.04f))
            .border(1.dp, Color.White.copy(alpha = if (filled) 0f else 0.12f), CircleShape)
            .semantics(mergeDescendants = true) { contentDescription = "$text, kommer snart" },
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val c = if (filled) W.onAccent.copy(alpha = 0.75f) else Color.White.copy(alpha = 0.45f)
        Text(text, color = c, fontWeight = FontWeight.Bold, fontSize = 16.sp)
        Spacer(Modifier.width(8.dp))
        Text(
            "Kommer snart", color = c, fontWeight = FontWeight.Bold, fontSize = 11.sp,
            modifier = Modifier.clip(CircleShape).background(Color.White.copy(alpha = 0.12f))
                .padding(horizontal = 8.dp, vertical = 3.dp),
        )
    }
}
