package com.danielape.wave.ui

import androidx.compose.material.icons.rounded.Apps
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.material.icons.rounded.PlayCircle
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Extension
import androidx.compose.ui.graphics.Brush
import androidx.compose.material.icons.rounded.Contrast
import androidx.compose.material.icons.rounded.ColorLens
import androidx.compose.material.icons.rounded.CallToAction
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.AutoStories
import androidx.compose.material.icons.rounded.LibraryBooks
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.foundation.border
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.PrivacyTip
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Storage
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.foundation.background
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.UnfoldMore
import androidx.compose.material.icons.rounded.IosShare
import androidx.compose.material.icons.rounded.UploadFile
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AdminPanelSettings
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Logout
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.WaveApp
import kotlinx.coroutines.launch

@Composable
fun waveFieldColors() = TextFieldDefaults.colors(
    focusedContainerColor = W.card2, unfocusedContainerColor = W.card2,
    focusedIndicatorColor = Color.Transparent, unfocusedIndicatorColor = Color.Transparent,
    cursorColor = W.accent,
)

@Composable
private fun Group(title: String? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
        if (title != null) {
            Text(title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = W.secondary, modifier = Modifier.padding(start = 16.dp, bottom = 6.dp))
        }
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(W.card), content = content)
    }
}

/** Rad med färgad ikon som öppnar en grupp av inställningar (som i iPhones Inställningar) */
@Composable
private fun GroupLink(label: String, icon: androidx.compose.ui.graphics.vector.ImageVector, color: Color, value: String? = null, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // Bara vita ikoner, ingen platta
        Box(Modifier.size(30.dp), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = Color.White, modifier = Modifier.size(22.dp))
        }
        Spacer(Modifier.width(14.dp))
        Text(label, fontSize = 16.sp, modifier = Modifier.weight(1f))
        if (value != null) Text(value, color = W.secondary, fontSize = 16.sp)
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = W.secondary, modifier = Modifier.size(22.dp))
    }
}

@Composable
private fun SettingRow(label: String, value: String? = null, sub: String? = null, color: Color = Color.White, icon: androidx.compose.ui.graphics.vector.ImageVector? = null, onClick: (() -> Unit)? = null, trailing: (@Composable () -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) {
            Icon(icon, null, tint = if (color == Color.White) W.accent else color, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(12.dp))
        }
        Column(Modifier.weight(1f)) {
            Text(label, color = if (icon != null && color == Color.White) W.accent else color, fontSize = 16.sp)
            if (sub != null) Text(sub, color = W.secondary, fontSize = 13.sp)
        }
        if (value != null) Text(value, color = W.secondary, fontSize = 15.sp)
        trailing?.invoke()
    }
}

@Composable
private fun ToggleRow(label: String, sub: String? = null, checked: Boolean, onChange: (Boolean) -> Unit) {
    SettingRow(label, sub = sub, onClick = { onChange(!checked) }) {
        Switch(
            checked = checked, onCheckedChange = onChange,
            colors = SwitchDefaults.colors(checkedTrackColor = W.accent, checkedThumbColor = Color.White, uncheckedTrackColor = W.card2, uncheckedBorderColor = W.card2),
        )
    }
}

/** Värde med rullgardinsmeny, som menyval på iPhone */
@Composable
private fun MenuValue(options: List<Int>, selected: Int, onSelect: (Int) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        Row(Modifier.clip(RoundedCornerShape(8.dp)).clickable { open = true }.padding(horizontal = 6.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically) {
            Text("$selected s", color = W.accent, fontSize = 16.sp)
            Icon(Icons.Rounded.UnfoldMore, null, tint = W.accent, modifier = Modifier.size(18.dp))
        }
        androidx.compose.material3.DropdownMenu(expanded = open, onDismissRequest = { open = false }, containerColor = W.card2) {
            options.forEach { v ->
                androidx.compose.material3.DropdownMenuItem(
                    text = { Text("$v sekunder") },
                    trailingIcon = { if (v == selected) Icon(Icons.Rounded.Check, null, tint = W.accent) },
                    onClick = { onSelect(v); open = false },
                )
            }
        }
    }
}

/** Litet segment för hopp-sekunder, som på iPhone */
@Composable
private fun SmallSegmented(options: List<Int>, selected: Int, onSelect: (Int) -> Unit) {
    Row(Modifier.clip(RoundedCornerShape(9.dp)).background(W.card2).padding(2.dp)) {
        options.forEach { v ->
            Box(
                Modifier.width(44.dp).height(30.dp).clip(RoundedCornerShape(7.dp))
                    .background(if (v == selected) Color(0xFF3A4566) else Color.Transparent)
                    .clickable { onSelect(v) },
                contentAlignment = Alignment.Center,
            ) { Text("$v s", fontSize = 12.sp, fontWeight = if (v == selected) FontWeight.SemiBold else FontWeight.Normal) }
        }
    }
}

/** Profil och inställningar – samma upplägg som på iPhone */
/** Inställningarna öppnas från kugghjulet på Hem, i helskärm */
@Composable
fun SettingsScreen() = AppSettingsScreen(fullPage = true)

/** Inställningar: uppspelning, nedladdningar, bibliotek, admin, data och Om Athena */
@Composable
fun AppSettingsScreen(fullPage: Boolean = false) {
    val prefs = WaveApp.prefs
    var name by remember { mutableStateOf(prefs.name) }
    val lib = WaveApp.library
    val catalog = WaveApp.catalog
    var confirm by remember { mutableStateOf<String?>(null) }
    var pickRate by remember { mutableStateOf(false) }
    val ctx = androidx.compose.ui.platform.LocalContext.current
    // Grupperat: först en lista med grupper, tryck för att se gruppens inställningar
    var open by remember { mutableStateOf<String?>(null) }
    // Sidorna under Utseende går tillbaka till Utseende, de andra till listan
    val back = { open = if (open in listOf("Tema", "Accentfärg", "Menyrad", "Tidslinje", "Spelare", "Appikon")) "Utseende" else null }
    androidx.activity.compose.BackHandler(enabled = open != null) { back() }

    Column(Modifier.fillMaxSize().screenBackground().then(if (fullPage) Modifier.statusBarsPadding() else Modifier)) {
        if (fullPage) {
            Box(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp)) {
                Box(
                    Modifier.align(Alignment.CenterStart).size(40.dp).clip(CircleShape).background(W.card2)
                        .clickable { prefs.updateName(name.trim()); if (open != null) back() else Nav.pop() },
                    contentAlignment = Alignment.Center,
                ) { Icon(Icons.AutoMirrored.Rounded.ArrowBack, "Tillbaka", tint = Color.White, modifier = Modifier.size(22.dp)) }
                Text(open ?: "Inställningar", fontSize = 17.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.align(Alignment.Center))
            }
        } else if (open != null) {
            Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                SmallCircleIcon(Icons.AutoMirrored.Rounded.ArrowBack, "Tillbaka", background = Color.Black.copy(alpha = 0.35f)) { back() }
                Spacer(Modifier.width(12.dp))
                Text(open ?: "", fontWeight = FontWeight.Bold, fontSize = 17.sp)
            }
        } else {
            BackBar("Inställningar")
        }
        LazyColumn(Modifier.fillMaxSize().imePadding(), contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            if (open == null) item {
                // Profilkort som i Apple: bild, namn och statistik
                Group {
                    Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        ProfileAvatar(58.dp)
                        Spacer(Modifier.width(14.dp))
                        Column(Modifier.weight(1f)) {
                            Box {
                                if (name.isEmpty()) Text("Ditt namn", color = W.secondary, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                                androidx.compose.foundation.text.BasicTextField(
                                    value = name, onValueChange = { name = it.take(30); prefs.updateName(name.trim()) }, singleLine = true,
                                    textStyle = androidx.compose.ui.text.TextStyle(color = Color.White, fontSize = 20.sp, fontWeight = FontWeight.SemiBold),
                                    cursorBrush = androidx.compose.ui.graphics.SolidColor(W.accent),
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                            Text("Tryck på namnet för att ändra", color = W.secondary, fontSize = 13.sp)
                        }
                    }
                    Box(Modifier.padding(start = 16.dp).fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.08f)))
                    Row(Modifier.fillMaxWidth().padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                        Stat(lib.listenedLabel, "lyssnat", Modifier.weight(1f))
                        Box(Modifier.width(0.5.dp).height(30.dp).background(Color.White.copy(alpha = 0.1f)))
                        Stat("${lib.finishedCount}", "avsnitt klara", Modifier.weight(1f))
                        Box(Modifier.width(0.5.dp).height(30.dp).background(Color.White.copy(alpha = 0.1f)))
                        Stat("${lib.subscriptions.count { !it.isAudiobook }}", "poddar", Modifier.weight(1f))
                        Box(Modifier.width(0.5.dp).height(30.dp).background(Color.White.copy(alpha = 0.1f)))
                        Stat("${lib.subscriptions.count { it.isAudiobook }}", "ljudböcker", Modifier.weight(1f))
                    }
                }
            }
            if (open == null) item {
                Group {
                    GroupLink("Uppspelning", Icons.Rounded.PlayArrow, Color(0xFFFF9500)) { open = "Uppspelning" }
                    GroupLink("Nedladdningar", Icons.Rounded.Download, Color(0xFF0A84FF)) { open = "Nedladdningar" }
                    GroupLink("Språk", Icons.Rounded.Language, Color(0xFF30B0C7),
                        value = mapOf("sv" to "Svenska", "fi" to "Suomi", "en" to "English")[I18n.lang]) { open = "Språk" }
                    GroupLink("Notiser", Icons.Rounded.Notifications, Color(0xFFFF3B30)) { open = "Notiser" }
                }
            }
            if (open == null) item {
                Group {
                    GroupLink("Bibliotek", Icons.Rounded.LibraryMusic, Color(0xFF5E5CE6)) { open = "Bibliotek" }
                    GroupLink("Data", Icons.Rounded.Storage, Color(0xFF8E8E93)) { open = "Data" }
                }
            }
            if (open == null) item {
                Group {
                    GroupLink("Utseende", Icons.Rounded.Palette, W.accent) { open = "Utseende" }
                    GroupLink("Om appen", Icons.Rounded.Info, W.accent) { open = "Om appen" }
                }
            }
            if (open == "Uppspelning") item {
                Group {
                    SettingRow("Hoppa bakåt") { MenuValue(listOf(10, 15, 30), prefs.skipBack) { prefs.updateSkipBack(it) } }
                    SettingRow("Hoppa framåt") { MenuValue(listOf(15, 30, 45, 60), prefs.skipForward) { prefs.updateSkipForward(it) } }
                    SettingRow("Hastighet", value = (if (prefs.rate % 1f == 0f) prefs.rate.toInt().toString() else prefs.rate.toString()).replace('.', ',') + "×", onClick = { pickRate = true })
                    ToggleRow("Spela nästa i kön automatiskt", "När ett avsnitt tar slut", prefs.autoNext) { prefs.updateAutoNext(it) }
                    ToggleRow("Hoppa över tystnad", "Pauser i avsnittet hoppas över", prefs.skipSilence) { prefs.updateSkipSilence(it) }
                    ToggleRow("Röstförstärkning", "Tydligare röster och jämnare ljud", prefs.voiceBoost) { prefs.updateVoiceBoost(it) }
                }
            }
            if (open == "Nedladdningar") item {
                Group {
                    ToggleRow("Ladda ner nya avsnitt automatiskt", "Senaste avsnittet i poddarna du följer", prefs.autoDownload) { prefs.updateAutoDownload(it) }
                    ToggleRow("Ta bort när avsnittet är spelat", "Sparar utrymme på telefonen", prefs.deleteAfterPlay) { prefs.updateDeleteAfterPlay(it) }
                }
            }
            if (open == "Språk") item {
                Group {
                    Row(Modifier.fillMaxWidth().padding(10.dp).clip(RoundedCornerShape(12.dp)).background(W.card2).padding(3.dp)) {
                        listOf("sv" to "Svenska", "fi" to "Suomi", "en" to "English").forEach { (code, label) ->
                            val on = I18n.lang == code
                            Box(
                                Modifier.weight(1f).height(38.dp).clip(RoundedCornerShape(9.dp))
                                    .background(if (on) W.accent else Color.Transparent).clickable { I18n.set(code) },
                                contentAlignment = Alignment.Center,
                            ) { Text(label, fontWeight = FontWeight.SemiBold, color = if (on) W.bg else Color.White) }
                        }
                    }
                }
            }
            if (open == "Notiser") item {
                // Notiser om nya avsnitt (Android 13+ frågar om lov första gången)
                val askNotify = androidx.activity.compose.rememberLauncherForActivityResult(
                    androidx.activity.result.contract.ActivityResultContracts.RequestPermission(),
                ) { granted ->
                    prefs.updateNotifyNew(granted)
                    com.danielape.wave.NewEpisodes.schedule(ctx)
                    if (!granted) WaveApp.toast("Tillåt notiser för Athena i telefonens inställningar")
                }
                Group {
                    ToggleRow("Nya avsnitt", "Säger till när poddar och ljudböcker du följer får nya avsnitt", prefs.notifyNew) { on ->
                        if (on && !com.danielape.wave.NewEpisodes.canNotify(ctx) && android.os.Build.VERSION.SDK_INT >= 33) {
                            askNotify.launch(android.Manifest.permission.POST_NOTIFICATIONS)
                        } else {
                            prefs.updateNotifyNew(on)
                            com.danielape.wave.NewEpisodes.schedule(ctx)
                        }
                    }
                }
            }
            if (open == "Bibliotek") item {
                Group {
                    SettingRow("Uppdatera alla poddar", icon = Icons.Rounded.Refresh, onClick = { lib.refreshAllAsync(); WaveApp.toast("Uppdaterar…") })
                    if (lib.subscriptions.isNotEmpty()) {
                        val ctx = androidx.compose.ui.platform.LocalContext.current
                        SettingRow("Exportera mina poddar", value = "OPML", icon = Icons.Rounded.IosShare, onClick = { exportOpml(ctx) })
                    }
                }
            }
            if (open == null) item {
                Group {
                    // En knapp: inloggad → adminpanelen direkt, annars inloggningen (utloggning finns i adminpanelen)
                    GroupLink("Admin", Icons.Rounded.VerifiedUser, Color.White) { Nav.push(if (catalog.isAdmin) Route.Admin else Route.Login) }
                }
            }
            if (open == "Data") item {
                Group {
                    SettingRow("Rensa lyssningshistorik", icon = Icons.Rounded.History, onClick = { confirm = "history" })
                    SettingRow("Återställ appen", color = Color(0xFFFF6B6B), icon = Icons.Rounded.Delete, onClick = { confirm = "reset" })
                }
            }
            if (open == "Utseende") item {
                Group {
                    GroupLink("Tema", Icons.Rounded.Contrast, W.accent) { open = "Tema" }
                    GroupLink("Accentfärg", Icons.Rounded.ColorLens, W.accent) { open = "Accentfärg" }
                    GroupLink("Appikon", Icons.Rounded.Apps, W.accent) { open = "Appikon" }
                    GroupLink("Menyrad", Icons.Rounded.CallToAction, W.accent) { open = "Menyrad" }
                    GroupLink("Spelare", Icons.Rounded.PlayCircle, W.accent) { open = "Spelare" }
                    GroupLink("Tidslinje", Icons.Rounded.GraphicEq, W.accent) { open = "Tidslinje" }
                }
            }
            if (open == "Menyrad") item { DockPicker() }
            if (open == "Appikon") item {
                val ctx = androidx.compose.ui.platform.LocalContext.current
                Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                    AppTheme.icons.chunked(4).forEach { row ->
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            row.forEach { (k, label, res) ->
                                val on = AppTheme.icon == k
                                Column(Modifier.weight(1f).pressable(haptic = true) { AppTheme.chooseIcon(ctx, k) },
                                    horizontalAlignment = Alignment.CenterHorizontally) {
                                    androidx.compose.foundation.Image(androidx.compose.ui.res.painterResource(res), label,
                                        modifier = Modifier.fillMaxWidth().aspectRatio(1f).clip(RoundedCornerShape(18.dp))
                                            .border(if (on) 3.dp else 0.dp, if (on) W.accent else Color.Transparent, RoundedCornerShape(18.dp)))
                                    Text(label, fontSize = 12.sp, fontWeight = if (on) FontWeight.Bold else FontWeight.Normal,
                                        modifier = Modifier.padding(top = 6.dp), maxLines = 1)
                                }
                            }
                            repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
                        }
                    }
                    Text("Ikonen på hemskärmen byts efter en liten stund. Vissa hemskärmar flyttar den till slutet av listan.",
                        fontSize = 12.sp, color = W.secondary)
                }
            }
            if (open == "Spelare") item {
                Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                  AppTheme.players.chunked(2).forEach { row ->
                   Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    row.forEach { (k, label, sub) ->
                        val on = AppTheme.player == k
                        Column(Modifier.weight(1f).pressable(haptic = true) { AppTheme.choosePlayer(k) }) {
                            Box(Modifier.fillMaxWidth().aspectRatio(0.5f).clip(RoundedCornerShape(14.dp))
                                .border(if (on) 3.dp else 1.dp, if (on) W.accent else Color.White.copy(alpha = 0.12f), RoundedCornerShape(14.dp))) {
                                PlayerPreview(k)
                            }
                            Row(Modifier.padding(top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                                if (on) { Icon(Icons.Rounded.CheckCircle, null, tint = W.accent, modifier = Modifier.size(14.dp)); Spacer(Modifier.width(4.dp)) }
                                Text(label, fontSize = 12.sp, fontWeight = if (on) FontWeight.Bold else FontWeight.Normal, maxLines = 1)
                            }
                            Text(sub, fontSize = 11.sp, color = W.secondary, maxLines = 3)
                        }
                    }
                    repeat(2 - row.size) { Spacer(Modifier.weight(1f)) }
                   }
                  }
                }
            }
            if (open == "Tidslinje") item {
                Group {
                    AppTheme.scrubbers.forEach { (k, label) ->
                        val on = AppTheme.scrubber == k
                        Column(Modifier.fillMaxWidth().pressable(haptic = true) { AppTheme.chooseScrubber(k) }.padding(horizontal = 16.dp, vertical = 12.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(label, modifier = Modifier.weight(1f), fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal)
                                if (on) Icon(Icons.Rounded.CheckCircle, null, tint = W.accent, modifier = Modifier.size(20.dp))
                            }
                            Spacer(Modifier.height(10.dp))
                            ScrubberTrack(k, 0.42f, false, true, 4.dp, 12.dp, Modifier.fillMaxWidth().height(24.dp))
                        }
                    }
                }
            }
            if (open == "Tema") item {
                Spacer(Modifier.height(8.dp))
                Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                  AppTheme.themes.chunked(4).forEach { row ->
                   Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    row.forEach { (k, label) ->
                        val on = AppTheme.mode == k
                        Column(Modifier.weight(1f).pressable(haptic = true) { AppTheme.set(k) }, horizontalAlignment = Alignment.CenterHorizontally) {
                            val bg = when (k) {
                                "athena" -> Brush.verticalGradient(listOf(Color(0xFF1A3375), Color(0xFF050916)))
                                "oled" -> Brush.verticalGradient(listOf(Color.Black, Color.Black))
                                "christmas" -> Brush.linearGradient(listOf(Color(0xFF8C141F), Color(0xFF1A8C4D).copy(alpha = 0.6f), Color(0xFF050E0A)))
                                "newyear" -> Brush.verticalGradient(listOf(Color(0xFF59389E), Color(0xFF090611)))
                                "goldenhour" -> Brush.verticalGradient(listOf(Color(0xFFFFA84D), Color(0xFFE65973), Color(0xFF160A0F)))
                                "aurora" -> Brush.verticalGradient(listOf(Color(0xFF33F28C).copy(alpha = 0.7f), Color(0xFF1AB3D9).copy(alpha = 0.5f), Color(0xFF030A0F)))
                                else -> Brush.linearGradient(listOf(Color(0xFF8E44AD), Color(0xFFE67E22).copy(alpha = 0.7f), Color(0xFF050916)))
                            }
                            Box(
                                Modifier.fillMaxWidth().height(96.dp).clip(RoundedCornerShape(14.dp)).background(bg)
                                    .border(if (on) 3.dp else 1.dp, if (on) W.accent else Color.White.copy(alpha = 0.12f), RoundedCornerShape(14.dp))
                                    .padding(10.dp),
                                contentAlignment = Alignment.BottomStart,
                            ) {
                                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Box(Modifier.size(28.dp, 6.dp).clip(RoundedCornerShape(3.dp)).background(W.accent))
                                    Box(Modifier.size(40.dp, 5.dp).clip(RoundedCornerShape(3.dp)).background(Color.White.copy(alpha = 0.35f)))
                                }
                            }
                            Text(label, fontSize = 12.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal,
                                modifier = Modifier.padding(top = 8.dp), maxLines = 1)
                        }
                    }
                    // Tomma platser så att sista raden får samma storlek på rutorna
                    repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
                   }
                  }
                }
            }
            if (open == "Accentfärg") item {
                Spacer(Modifier.height(10.dp))
                AppTheme.accents.chunked(5).forEach { row ->
                    Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp)) {
                        row.forEach { (k, label, color) ->
                            val on = AppTheme.accent == k
                            Column(Modifier.weight(1f).pressable(haptic = true) { AppTheme.chooseAccent(k) }, horizontalAlignment = Alignment.CenterHorizontally) {
                                Box(
                                    Modifier.size(48.dp).border(if (on) 2.5.dp else 1.dp, Color.White.copy(alpha = if (on) 0.9f else 0.12f), CircleShape)
                                        .padding(4.dp).clip(CircleShape).background(color),
                                    contentAlignment = Alignment.Center,
                                ) { if (on) Icon(Icons.Rounded.Check, null, tint = W.onAccent, modifier = Modifier.size(18.dp)) }
                                Text(label, fontSize = 11.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal,
                                    modifier = Modifier.padding(top = 6.dp), maxLines = 1)
                            }
                        }
                        repeat(5 - row.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
            }
            if (open == "Om appen") item {
                Group {
                    SettingRow("Om Athena", icon = Icons.Rounded.Info, onClick = { Nav.push(Route.About) })
                    SettingRow("Integritetspolicy", icon = Icons.Rounded.PrivacyTip, onClick = { Nav.push(Route.Info("privacy")) })
                    SettingRow("Användarvillkor", icon = Icons.Rounded.Description, onClick = { Nav.push(Route.Info("terms")) })
                    SettingRow("Kontakt och support", icon = Icons.Rounded.Email, onClick = { Nav.push(Route.Info("contact")) })
                    SettingRow("Version", value = appVersion(ctx))
                }
            }
        }
    }

    if (pickRate) {
        val rates = listOf(0.8f, 1f, 1.2f, 1.5f, 2f)
        OptionDialog("Hastighet", rates.map { (if (it % 1f == 0f) it.toInt().toString() else it.toString()).replace('.', ',') + "×" },
            rates.indexOf(prefs.rate), onPick = { WaveApp.player.setRate(rates[it]); pickRate = false }, onDismiss = { pickRate = false })
    }

    confirm?.let { what ->
        AlertDialog(
            onDismissRequest = { confirm = null },
            containerColor = W.card2,
            title = { Text(if (what == "reset") "Återställa appen?" else "Rensa lyssningshistoriken?") },
            text = {
                Text(
                    if (what == "reset") "Alla poddar, nedladdningar och inställningar tas bort. Det går inte att ångra."
                    else "Var du slutade och vad du har spelat tas bort. Det går inte att ångra.",
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    if (what == "reset") {
                        WaveApp.player.stopAndClear()
                        lib.resetAll()
                        catalog.logout()
                        prefs.updateOnboarded(false)
                        Nav.stack.clear()
                    } else {
                        lib.clearProgress()
                        lib.clearHistoryList()
                        WaveApp.toast("Historiken rensad")
                    }
                    confirm = null
                }) { Text(if (what == "reset") "Återställ" else "Rensa", color = Color(0xFFFF6B6B)) }
            },
            dismissButton = { TextButton(onClick = { confirm = null }) { Text("Avbryt", color = Color.White) } },
        )
    }
}


fun openUrl(context: android.content.Context, url: String) {
    runCatching { context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url))) }
}

fun appVersion(context: android.content.Context): String = runCatching {
    val info = context.packageManager.getPackageInfo(context.packageName, 0)
    "${info.versionName} (${if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode else @Suppress("DEPRECATION") info.versionCode.toLong()})"
}.getOrDefault("1.0")

/** Om Athena: version, hemsida, integritet, kontakt och upphovsrätt */
@Composable
fun AboutScreen() {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar("Om Athena")
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            item {
                Column(Modifier.fillMaxWidth().padding(vertical = 16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    androidx.compose.foundation.Image(androidx.compose.ui.res.painterResource(com.danielape.wave.R.drawable.mark), null, Modifier.size(72.dp))
                    Spacer(Modifier.height(10.dp))
                    Text("Athena", fontSize = 28.sp, fontWeight = FontWeight.ExtraBold)
                    Text("The home of voices", color = W.accent, fontSize = 15.sp, fontStyle = androidx.compose.ui.text.font.FontStyle.Italic)
                    Text("Version ${appVersion(ctx)}", color = W.secondary, fontSize = 13.sp, modifier = Modifier.padding(top = 4.dp))
                }
            }
            AppInfo.about.forEach { (h, b) ->
                item {
                    Group(h) { Text(b, fontSize = 15.sp, lineHeight = 21.sp, modifier = Modifier.padding(16.dp)) }
                }
            }
            item {
                Group("Mer") {
                    SettingRow("Integritetspolicy", icon = Icons.Rounded.PrivacyTip, onClick = { Nav.push(Route.Info("privacy")) })
                    SettingRow("Användarvillkor", icon = Icons.Rounded.Description, onClick = { Nav.push(Route.Info("terms")) })
                    SettingRow("Kontakt och support", icon = Icons.Rounded.Email, onClick = { Nav.push(Route.Info("contact")) })
                }
            }
            item {
                Text("© 2026 Athena", color = W.secondary, fontSize = 13.sp,
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(24.dp))
            }
        }
    }
}

@Composable
private fun Stat(value: String, label: String, modifier: Modifier) {
    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontWeight = FontWeight.Bold, fontSize = 17.sp, maxLines = 1, color = W.accent2)
        Text(label, color = W.secondary, fontSize = 12.sp, maxLines = 1)
    }
}

// MARK: Admin

@Composable
fun LoginScreen() {
    val catalog = WaveApp.catalog
    val scope = rememberCoroutineScope()
    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    fun submit() {
        if (busy || email.isBlank() || password.isEmpty()) return
        busy = true
        error = null
        scope.launch {
            val err = catalog.login(email, password)
            busy = false
            if (err == null) {
                Nav.pop()
                Nav.push(Route.Admin)
                WaveApp.toast("Inloggad som admin")
            } else {
                error = err
            }
        }
    }

    Column(Modifier.fillMaxSize().imePadding()) {
        BackBar()
        Column(Modifier.padding(horizontal = 24.dp)) {
            Box(Modifier.size(64.dp).clip(RoundedCornerShape(18.dp)).background(W.card2), contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Lock, null, tint = W.accent, modifier = Modifier.size(30.dp))
            }
            Spacer(Modifier.height(16.dp))
            Text("Admin", fontSize = 30.sp, fontWeight = FontWeight.Black)
            Text(
                "Logga in med ditt admin-konto för att lägga till och ta bort poddar.",
                color = W.secondary, fontSize = 15.sp,
            )
            Spacer(Modifier.height(24.dp))
            TextField(
                value = email, onValueChange = { email = it }, singleLine = true, colors = waveFieldColors(),
                placeholder = { Text("E-post") }, shape = RoundedCornerShape(14.dp),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email, imeAction = ImeAction.Next),
                modifier = Modifier.fillMaxWidth(),
            )
            Spacer(Modifier.height(10.dp))
            TextField(
                value = password, onValueChange = { password = it }, singleLine = true, colors = waveFieldColors(),
                placeholder = { Text("Lösenord") }, shape = RoundedCornerShape(14.dp),
                visualTransformation = PasswordVisualTransformation(),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password, imeAction = ImeAction.Go),
                keyboardActions = KeyboardActions(onGo = { submit() }),
                modifier = Modifier.fillMaxWidth(),
            )
            error?.let {
                Spacer(Modifier.height(10.dp))
                Text(it, color = W.accent, fontSize = 14.sp)
            }
            Spacer(Modifier.height(20.dp))
            AccentButton("Logga in", Modifier.fillMaxWidth(), enabled = email.isNotBlank() && password.isNotEmpty(), loading = busy) { submit() }
        }
    }
}

/** Sparar poddarna man följer som en OPML-fil och öppnar Dela-menyn */
private fun exportOpml(context: android.content.Context) {
    try {
        val dir = java.io.File(context.cacheDir, "export").apply { mkdirs() }
        val file = java.io.File(dir, "Athena-poddar.opml")
        file.writeText(com.danielape.wave.Opml.build(WaveApp.library.subscriptions.toList()))
        val uri = androidx.core.content.FileProvider.getUriForFile(context, context.packageName + ".files", file)
        val send = android.content.Intent(android.content.Intent.ACTION_SEND).apply {
            type = "text/x-opml"
            putExtra(android.content.Intent.EXTRA_STREAM, uri)
            putExtra(android.content.Intent.EXTRA_SUBJECT, "Mina poddar i Athena")
            addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(android.content.Intent.createChooser(send, "Exportera poddar"))
    } catch (e: Exception) {
        WaveApp.toast("Kunde inte exportera: ${e.message}")
    }
}

/** En sida med rubriker och text, t.ex. integritetspolicyn, inne i appen */
@Composable
fun InfoScreen(kind: String) {
    val (title, sections) = AppInfo.page(kind)
    val clipboard = androidx.compose.ui.platform.LocalClipboardManager.current
    var copied by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar(title)
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            sections.forEach { (h, b) ->
                item {
                    Group(h) { Text(b, fontSize = 15.sp, lineHeight = 21.sp, modifier = Modifier.padding(16.dp)) }
                }
            }
            if (kind == "contact") item {
                Group {
                    SettingRow(if (copied) "Kopierad" else "Kopiera adressen", icon = Icons.Rounded.ContentCopy, onClick = {
                        clipboard.setText(androidx.compose.ui.text.AnnotatedString(AppInfo.contactAddress)); copied = true
                    })
                }
            }
        }
    }
}


/** Välj menyn längst ner: fyra små ritade förhandsvisningar */
@Composable
private fun DockPicker() {
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        AppTheme.docks.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                row.forEach { (k, label, sub) ->
                    val on = AppTheme.dock == k
                    Column(Modifier.weight(1f).pressable(haptic = true) { AppTheme.chooseDock(k) }) {
                        Box(
                            Modifier.fillMaxWidth().height(150.dp).clip(RoundedCornerShape(16.dp)).background(W.bg)
                                .border(if (on) 3.dp else 1.dp, if (on) W.accent else Color.White.copy(alpha = 0.12f), RoundedCornerShape(16.dp)),
                        ) { DockPreview(k) }
                        Row(Modifier.padding(top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                            if (on) { Icon(Icons.Rounded.CheckCircle, null, tint = W.accent, modifier = Modifier.size(16.dp)); Spacer(Modifier.width(4.dp)) }
                            Text(label, fontSize = 14.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal)
                        }
                        Text(sub, fontSize = 11.sp, color = W.secondary, maxLines = 2)
                    }
                }
            }
        }
    }
}

@Composable
private fun BoxScope.DockPreview(k: String) {
    val icons = listOf(Icons.Rounded.Home, Icons.Rounded.Podcasts, Icons.Rounded.AutoStories, Icons.Rounded.LibraryBooks)
    Column(Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        listOf(110, 80, 60, 110, 90, 70).forEach { Box(Modifier.size(it.dp, 8.dp).clip(RoundedCornerShape(3.dp)).background(Color.White.copy(alpha = 0.08f))) }
    }
    @Composable fun iconRow(sel: Color, labels: Boolean) = Row(Modifier.fillMaxWidth()) {
        icons.forEachIndexed { i, ic ->
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                val c = if (i == 0) sel else Color.White.copy(alpha = 0.5f)
                Icon(ic, null, tint = c, modifier = Modifier.size(12.dp))
                if (labels) Box(Modifier.padding(top = 2.dp).size(14.dp, 2.5.dp).background(c))
            }
        }
    }
    @Composable fun mini(bg: Color, shape: androidx.compose.ui.graphics.Shape, mod: Modifier = Modifier) = Row(
        mod.fillMaxWidth().height(22.dp).clip(shape).background(bg).padding(horizontal = 6.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(14.dp).clip(RoundedCornerShape(3.dp)).background(W.accent))
        Spacer(Modifier.width(5.dp))
        Box(Modifier.size(40.dp, 4.dp).background(Color.White.copy(alpha = 0.55f)))
        Spacer(Modifier.weight(1f))
        Icon(Icons.Rounded.PlayArrow, null, tint = Color.White, modifier = Modifier.size(11.dp))
    }
    val glass = W.card2.copy(alpha = 0.92f)
    Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth()) {
        when (k) {
            "ios26" -> Column(Modifier.padding(6.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                mini(glass, CircleShape)
                Box(Modifier.fillMaxWidth().height(24.dp).clip(CircleShape).background(glass), contentAlignment = Alignment.Center) { iconRow(W.accent, false) }
            }
            "spotify" -> Column(
                Modifier.background(Brush.verticalGradient(listOf(Color.Transparent, Color.Black.copy(alpha = 0.75f), Color.Black))).padding(top = 30.dp, bottom = 4.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                mini(Color(0xFF5B3A2E), RoundedCornerShape(5.dp), Modifier.padding(horizontal = 4.dp))
                iconRow(Color.White, true)
            }
            "compact" -> Row(
                Modifier.align(Alignment.BottomCenter).padding(bottom = 8.dp).height(24.dp).clip(CircleShape).background(glass).padding(start = 10.dp, end = 3.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(9.dp),
            ) {
                icons.forEachIndexed { i, ic -> Icon(ic, null, tint = if (i == 0) W.accent else Color.White.copy(alpha = 0.55f), modifier = Modifier.size(10.dp)) }
                Box(Modifier.size(18.dp).clip(CircleShape).background(W.accent), contentAlignment = Alignment.Center) {
                    Icon(Icons.Rounded.PlayArrow, null, tint = W.onAccent, modifier = Modifier.size(10.dp))
                }
            }
            else -> Column {
                mini(W.card2, RectangleShape)
                Box(Modifier.fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.1f)))
                Box(Modifier.background(W.card).padding(vertical = 3.dp)) { iconRow(W.accent, true) }
            }
        }
    }
}


/** Liten ritad bild av en spelarstil */
@Composable
private fun BoxScope.PlayerPreview(style: String) {
    val art = Brush.linearGradient(listOf(Color(0xFFD97340), Color(0xFF73265A)))
    when (style) {
        "spotify" -> Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(Color(0xFF99404D), Color(0xFF121212)))))
        "apple", "cover" -> Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(Color(0xFFB8664A), Color(0xFF6B2E52)))))
        else -> Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(Color(0xFF59334D), Color(0xE6000000)))))
    }
    if (style == "cover") Box(Modifier.fillMaxWidth().fillMaxHeight(0.6f).background(Brush.verticalGradient(0f to Color(0xFFD97340), 0.6f to Color(0xFF8C3555), 1f to Color.Transparent)))
    Column(Modifier.matchParentSize().padding(8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        if (style == "apple") Box(Modifier.size(16.dp, 3.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.5f)))
        else Box(Modifier.size(30.dp, 3.dp).clip(RoundedCornerShape(1.dp)).background(Color.White.copy(alpha = 0.6f)))
        Spacer(Modifier.weight(1f))
        if (style != "cover") Box(Modifier.fillMaxWidth(if (style == "apple") 0.66f else 0.8f).aspectRatio(1f).clip(RoundedCornerShape(if (style == "spotify") 3.dp else 6.dp)).background(art))
        Spacer(Modifier.weight(1f))
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Box(Modifier.fillMaxWidth(0.6f).height(4.dp).background(Color.White))
            Box(Modifier.fillMaxWidth(0.4f).height(3.dp).background(Color.White.copy(alpha = 0.5f)))
            Box(Modifier.fillMaxWidth().height(2.dp).background(Color.White.copy(alpha = 0.3f))) { Box(Modifier.fillMaxWidth(0.4f).fillMaxHeight().background(Color.White)) }
        }
        Row(Modifier.padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Box(Modifier.size(7.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.8f)))
            if (style == "spotify" || style == "cover") Box(Modifier.size(18.dp).clip(CircleShape).background(Color.White), contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.PlayArrow, null, tint = Color.Black, modifier = Modifier.size(12.dp))
            } else Icon(Icons.Rounded.PlayArrow, null, tint = Color.White, modifier = Modifier.size(18.dp))
            Box(Modifier.size(7.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.8f)))
        }
    }
}
