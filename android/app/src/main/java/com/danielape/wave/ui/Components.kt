package com.danielape.wave.ui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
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
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.danielape.wave.Episode
import com.danielape.wave.WaveApp
import com.danielape.wave.dayLabel
import com.danielape.wave.shortDuration

object W {
    // Athena: guld på midnattsblått, från logon
    val accent = Color(0xFFC9B27C)
    val accent2 = Color(0xFFF1E3B8)
    val deep = Color(0xFF9E8650)
    val navy = Color(0xFF0B1633)
    val onAccent = Color(0xFF0B1024)
    val bg = Color(0xFF050916)
    val card = Color(0xFF0E152A)
    val card2 = Color(0xFF171F38)
    val secondary = Color(0xFF9EA8C2)
    val gold = androidx.compose.ui.graphics.Brush.linearGradient(listOf(accent2, accent, deep))
    val line = Color(0x14FFFFFF)
}

@Composable
fun WaveTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = W.accent,
            onPrimary = W.onAccent,
            background = W.bg,
            surface = W.card,
            surfaceVariant = W.card2,
            onSurface = Color.White,
            onBackground = Color.White,
            secondary = W.accent,
            surfaceContainer = W.card,
            surfaceContainerHigh = W.card2,
        ),
    ) {
        // Text utan egen färg blir vit (annars blir den svart och syns inte på mörk bakgrund)
        androidx.compose.runtime.CompositionLocalProvider(
            androidx.compose.material3.LocalContentColor provides Color.White,
            content = content,
        )
    }
}

/** Knapp som krymper lite när man trycker, med en liten vibration. */
@Composable
fun Modifier.pressable(enabled: Boolean = true, haptic: Boolean = false, onClick: () -> Unit): Modifier {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val s by animateFloatAsState(if (pressed) 0.95f else 1f, spring(dampingRatio = 0.6f, stiffness = 600f), label = "press")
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
        modifier
            .size(size)
            .clip(RoundedCornerShape(corner))
            .background(W.card2),
        contentAlignment = Alignment.Center,
    ) {
        Icon(Icons.Rounded.Podcasts, null, tint = W.secondary.copy(alpha = 0.5f), modifier = Modifier.size(size * 0.4f))
        if (url != null) {
            AsyncImage(
                model = url, contentDescription = null, contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
        }
    }
}

@Composable
fun SectionTitle(text: String, modifier: Modifier = Modifier, trailing: @Composable (() -> Unit)? = null) {
    Row(modifier.fillMaxWidth().padding(horizontal = 20.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(text, fontSize = 20.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
        trailing?.invoke()
    }
}

@Composable
fun Pill(text: String, selected: Boolean, onClick: () -> Unit) {
    Box(
        Modifier
            .clip(CircleShape)
            .background(if (selected) Color.White else W.card2)
            .pressable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 8.dp),
    ) {
        Text(
            text, fontSize = 14.sp, fontWeight = FontWeight.Bold,
            color = if (selected) Color.Black else Color.White,
        )
    }
}

@Composable
fun AccentButton(text: String, modifier: Modifier = Modifier, icon: ImageVector? = null, enabled: Boolean = true, loading: Boolean = false, onClick: () -> Unit) {
    Row(
        modifier
            .clip(RoundedCornerShape(14.dp))
            .background(if (enabled) W.gold else androidx.compose.ui.graphics.SolidColor(W.card2))
            .pressable(enabled = enabled && !loading, haptic = true, onClick = onClick)
            .padding(horizontal = 20.dp, vertical = 14.dp),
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
            Text(text, fontWeight = FontWeight.Bold, color = if (enabled) W.onAccent else W.secondary)
        }
    }
}

@Composable
fun GhostButton(text: String, modifier: Modifier = Modifier, icon: ImageVector? = null, color: Color = Color.White, onClick: () -> Unit) {
    Row(
        modifier
            .clip(RoundedCornerShape(14.dp))
            .background(W.card2)
            .pressable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) {
            Icon(icon, null, tint = color, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(6.dp))
        }
        Text(text, fontWeight = FontWeight.Bold, color = color, fontSize = 14.sp)
    }
}

/** Rund spelknapp med en ring som visar hur långt man har lyssnat. */
@Composable
fun RoundPlayButton(e: Episode, size: Dp = 40.dp) {
    val player = WaveApp.player
    val lib = WaveApp.library
    val isCurrent = player.current?.id == e.id
    val playing = isCurrent && player.isPlaying
    val dur = if (isCurrent && player.duration > 0) player.duration else e.duration ?: 0.0
    val pos = if (isCurrent) player.position else lib.position(e)
    val fraction = if (dur > 0) (pos / dur).toFloat().coerceIn(0f, 1f) else 0f
    val played = lib.isPlayed(e)
    Box(
        Modifier
            .size(size)
            .clip(CircleShape)
            .background(if (playing) W.accent else W.card2)
            .pressable(haptic = true) { player.togglePlay(e) },
        contentAlignment = Alignment.Center,
    ) {
        if (fraction > 0f && !played) {
            Canvas(Modifier.fillMaxSize().padding(2.dp)) {
                drawArc(
                    color = if (playing) W.onAccent else W.accent,
                    startAngle = -90f, sweepAngle = 360f * fraction, useCenter = false,
                    style = Stroke(width = 2.5.dp.toPx(), cap = StrokeCap.Round),
                )
            }
        }
        Icon(
            if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, "Spela",
            tint = if (playing) W.onAccent else Color.White, modifier = Modifier.size(size * 0.5f),
        )
    }
}

fun episodeMeta(e: Episode): String {
    val lib = WaveApp.library
    val parts = mutableListOf<String>()
    dayLabel(e.pubDate).takeIf { it.isNotEmpty() }?.let { parts += it }
    val d = e.duration
    when {
        lib.isPlayed(e) -> parts += "Spelat"
        d != null && lib.position(e) > 15 -> parts += "${shortDuration(maxOf(0.0, d - lib.position(e)))} kvar"
        d != null -> parts += shortDuration(d)
    }
    return parts.joinToString(" · ")
}

@Composable
fun EpisodeRow(e: Episode, showPodcast: Boolean = true, onOpen: () -> Unit) {
    val lib = WaveApp.library
    val played = lib.isPlayed(e)
    Row(
        Modifier
            .fillMaxWidth()
            .clickable(onClick = onOpen)
            .padding(horizontal = 20.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Artwork(e.artworkUrl, 56.dp)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            if (showPodcast) {
                Text(e.podcastTitle, fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (lib.isNew(e)) {
                    Box(Modifier.size(7.dp).clip(CircleShape).background(W.accent))
                    Spacer(Modifier.width(6.dp))
                }
                Text(
                    e.title, fontWeight = FontWeight.Bold, fontSize = 15.sp, maxLines = 2,
                    overflow = TextOverflow.Ellipsis, color = if (played) W.secondary else Color.White,
                )
            }
            Spacer(Modifier.height(3.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (lib.isDownloaded(e)) {
                    Icon(Icons.Rounded.DownloadDone, null, tint = W.accent, modifier = Modifier.size(14.dp))
                    Spacer(Modifier.width(4.dp))
                }
                if (played) {
                    Icon(Icons.Rounded.CheckCircle, null, tint = W.secondary, modifier = Modifier.size(14.dp))
                    Spacer(Modifier.width(4.dp))
                }
                Text(episodeMeta(e), fontSize = 12.sp, color = W.secondary, maxLines = 1)
            }
        }
        Spacer(Modifier.width(4.dp))
        EpisodeMenu(e)
        RoundPlayButton(e)
    }
}

@Composable
fun EpisodeMenu(e: Episode, extra: List<Pair<String, () -> Unit>> = emptyList()) {
    var open by remember { mutableStateOf(false) }
    val lib = WaveApp.library
    val context = LocalContext.current
    Box {
        IconButton(onClick = { open = true }) {
            Icon(Icons.Rounded.MoreHoriz, "Mer", tint = W.secondary)
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }, containerColor = W.card2) {
            fun item(label: String, action: () -> Unit) = Pair(label, action)
            val items = buildList {
                add(item("Spela nästa") { lib.playNext(e); WaveApp.toast("Spelas härnäst") })
                if (lib.inQueue(e)) add(item("Ta bort från kön") { lib.dequeue(e) })
                else add(item("Lägg sist i kön") { lib.enqueue(e); WaveApp.toast("Tillagd i kön") })
                add(item(if (lib.isSaved(e)) "Ta bort från sparade" else "Spara avsnitt") { lib.toggleSaved(e) })
                when {
                    lib.isDownloaded(e) -> add(item("Ta bort nedladdning") { lib.deleteDownload(e) })
                    lib.downloading[e.id] == true -> {}
                    else -> add(item("Ladda ner") { lib.download(e); WaveApp.toast("Laddar ner…") })
                }
                add(item(if (lib.isPlayed(e)) "Markera som ospelat" else "Markera som spelat") { lib.setPlayed(e, !lib.isPlayed(e)) })
                add(item("Dela") { share(context, e) })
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
    Column(
        Modifier.fillMaxWidth().padding(horizontal = 32.dp, vertical = 48.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.size(72.dp).clip(CircleShape).background(W.card2), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = W.accent, modifier = Modifier.size(34.dp))
        }
        Spacer(Modifier.height(16.dp))
        Text(title, fontWeight = FontWeight.ExtraBold, fontSize = 18.sp)
        Spacer(Modifier.height(6.dp))
        Text(text, color = W.secondary, fontSize = 14.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        if (action != null) {
            Spacer(Modifier.height(18.dp))
            action()
        }
    }
}

@Composable
fun ProfileAvatar(size: Dp = 36.dp, onClick: (() -> Unit)? = null) {
    val name = WaveApp.prefs.name
    val letter = name.trim().firstOrNull()?.uppercase() ?: ""
    Box(
        Modifier
            .size(size)
            .clip(CircleShape)
            .background(androidx.compose.ui.graphics.Brush.linearGradient(listOf(W.accent2, W.deep)))
            .then(if (onClick != null) Modifier.pressable(onClick = onClick) else Modifier),
        contentAlignment = Alignment.Center,
    ) {
        if (letter.isNotEmpty()) {
            Text(letter, fontWeight = FontWeight.ExtraBold, fontSize = (size.value * 0.42f).sp, color = W.onAccent)
        } else {
            Icon(Icons.Rounded.Person, null, tint = W.onAccent, modifier = Modifier.size(size * 0.55f))
        }
    }
}
