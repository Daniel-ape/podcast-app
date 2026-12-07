package com.danielape.wave.ui

import androidx.compose.foundation.background
import androidx.compose.material.icons.automirrored.rounded.Logout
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
import androidx.compose.material3.Text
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
@Composable
fun SettingsScreen() {
    val prefs = WaveApp.prefs
    val lib = WaveApp.library
    val catalog = WaveApp.catalog
    var confirm by remember { mutableStateOf<String?>(null) }
    var pickRate by remember { mutableStateOf(false) }
    var name by remember { mutableStateOf(prefs.name) }

    Column(Modifier.fillMaxSize().screenBackground().statusBarsPadding()) {
        Box(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp)) {
            Text("Profil", fontSize = 17.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.align(Alignment.Center))
            Text(
                "Klar", fontSize = 16.sp, fontWeight = FontWeight.Bold,
                modifier = Modifier.align(Alignment.CenterEnd).clip(CircleShape).background(W.card2)
                    .clickable { prefs.updateName(name.trim()); Nav.pop() }.padding(horizontal = 16.dp, vertical = 8.dp),
            )
        }
        LazyColumn(Modifier.fillMaxSize().imePadding(), contentPadding = PaddingValues(bottom = 40.dp)) {
            item {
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
                        Stat("${lib.subscriptions.size}", "poddar", Modifier.weight(1f))
                    }
                }
            }
            item {
                Group("Uppspelning") {
                    SettingRow("Hoppa bakåt") { MenuValue(listOf(10, 15, 30), prefs.skipBack) { prefs.updateSkipBack(it) } }
                    SettingRow("Hoppa framåt") { MenuValue(listOf(15, 30, 45, 60), prefs.skipForward) { prefs.updateSkipForward(it) } }
                    SettingRow("Hastighet", value = (if (prefs.rate % 1f == 0f) prefs.rate.toInt().toString() else prefs.rate.toString()).replace('.', ',') + "×", onClick = { pickRate = true })
                    ToggleRow("Spela nästa i kön automatiskt", "När ett avsnitt tar slut", prefs.autoNext) { prefs.updateAutoNext(it) }
                }
            }
            item {
                Group("Nedladdningar") {
                    ToggleRow("Ladda ner nya avsnitt automatiskt", "Senaste avsnittet i poddarna du följer", prefs.autoDownload) { prefs.updateAutoDownload(it) }
                    ToggleRow("Ta bort när avsnittet är spelat", "Sparar utrymme på telefonen", prefs.deleteAfterPlay) { prefs.updateDeleteAfterPlay(it) }
                }
            }
            item {
                Group("Bibliotek") {
                    SettingRow("Uppdatera alla poddar", icon = Icons.Rounded.Refresh, onClick = { lib.refreshAllAsync(); WaveApp.toast("Uppdaterar…") })
                    if (lib.subscriptions.isNotEmpty()) {
                        val ctx = androidx.compose.ui.platform.LocalContext.current
                        SettingRow("Exportera mina poddar", value = "OPML", icon = Icons.Rounded.IosShare, onClick = { exportOpml(ctx) })
                    }
                }
            }
            item {
                Group("Admin") {
                    if (catalog.isAdmin) {
                        SettingRow("Hantera poddar", value = "${catalog.podcasts.size} poddar", icon = Icons.Rounded.VerifiedUser, onClick = { Nav.push(Route.Admin) })
                        SettingRow("Logga ut", sub = catalog.adminEmail, icon = Icons.AutoMirrored.Rounded.Logout, onClick = { catalog.logout(); WaveApp.toast("Utloggad") })
                    } else {
                        SettingRow("Logga in som admin", sub = "Bara för den som sköter poddarna i Athena", icon = Icons.Rounded.VerifiedUser, onClick = { Nav.push(Route.Login) })
                    }
                }
            }
            item {
                Group("Data") {
                    SettingRow("Rensa lyssningshistorik", icon = Icons.Rounded.History, onClick = { confirm = "history" })
                    SettingRow("Återställ appen", color = Color(0xFFFF6B6B), icon = Icons.Rounded.Delete, onClick = { confirm = "reset" })
                }
            }
            item {
                Text(
                    "Athena 1.0\nDet du följer och lyssnar på sparas bara på den här telefonen.",
                    color = W.secondary, fontSize = 13.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                    modifier = Modifier.fillMaxWidth().padding(24.dp),
                )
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
                        Nav.pop()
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

@Composable
fun AdminScreen() {
    val catalog = WaveApp.catalog
    val scope = rememberCoroutineScope()
    var remove by remember { mutableStateOf<com.danielape.wave.Podcast?>(null) }
    var selecting by remember { mutableStateOf(false) }
    val selected = remember { androidx.compose.runtime.mutableStateListOf<String>() }
    var confirmBulk by remember { mutableStateOf(false) }
    var removing by remember { mutableStateOf(false) }
    val context = androidx.compose.ui.platform.LocalContext.current
    var importing by remember { mutableStateOf<Pair<Int, Int>?>(null) }
    var importMessage by remember { mutableStateOf<String?>(null) }
    val picker = androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val data = try {
                kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
                    context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                }
            } catch (_: Exception) { null }
            if (data == null) { importMessage = "Kunde inte öppna filen."; return@launch }
            importing = 0 to 0
            try {
                val r = catalog.importOpml(data) { d, t -> importing = d to t }
                importMessage = if (r.total == 0) {
                    "Hittade inga poddar i filen. Kontrollera att det är en OPML-fil."
                } else buildString {
                    append("${r.added} nya poddar lades till.")
                    if (r.existed > 0) append("\n${r.existed} fanns redan i Athena.")
                    if (r.failed.isNotEmpty()) {
                        append("\n${r.failed.size} gick inte att läsa: ${r.failed.take(5).joinToString(", ")}")
                        if (r.failed.size > 5) append(" m.fl.")
                    }
                }
            } catch (e: Exception) {
                importMessage = "Importen misslyckades: ${e.message}"
            } finally {
                importing = null
            }
        }
    }

    if (!catalog.isAdmin) {
        Column(Modifier.fillMaxSize()) {
            BackBar("Admin")
            EmptyState(Icons.Rounded.Lock, "Inte inloggad", "Logga in som admin för att hantera poddarna.") {
                AccentButton("Logga in") { Nav.pop(); Nav.push(Route.Login) }
            }
        }
        return
    }

    Box(Modifier.fillMaxSize()) {
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 120.dp)) {
        item {
            BackBar("Admin") {
                SmallCircleIcon(Icons.Rounded.Logout, "Logga ut") { catalog.logout(); Nav.pop(); WaveApp.toast("Utloggad") }
            }
        }
        item {
            Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.AdminPanelSettings, null, tint = W.accent, modifier = Modifier.size(40.dp))
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text("${catalog.podcasts.size}", fontSize = 28.sp, fontWeight = FontWeight.Black)
                    Text("poddar i Athena · ${catalog.adminEmail}", color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
        item {
            AccentButton("Lägg till podd", Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 8.dp), icon = Icons.Rounded.Add) {
                Nav.push(Route.AdminAdd)
            }
        }
        item {
            val prog = importing
            Box(Modifier.padding(horizontal = 20.dp, vertical = 4.dp)) {
                if (prog != null) {
                    Column(
                        Modifier.fillMaxWidth().clip(androidx.compose.foundation.shape.RoundedCornerShape(16.dp))
                            .background(W.card2).padding(14.dp)
                    ) {
                        Text(if (prog.second == 0) "Läser filen…" else "Importerar ${prog.first} av ${prog.second}…",
                            fontWeight = FontWeight.SemiBold, fontSize = 15.sp)
                        Spacer(Modifier.height(10.dp))
                        androidx.compose.material3.LinearProgressIndicator(
                            progress = { if (prog.second == 0) 0f else prog.first.toFloat() / prog.second },
                            modifier = Modifier.fillMaxWidth(), color = W.accent, trackColor = Color.White.copy(alpha = 0.12f),
                        )
                    }
                } else {
                    Row(
                        Modifier.fillMaxWidth().height(50.dp).clip(androidx.compose.foundation.shape.CircleShape)
                            .background(W.card2).pressable { picker.launch(arrayOf("*/*")) },
                        horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.UploadFile, null, tint = W.accent2, modifier = Modifier.size(20.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("Importera OPML-fil", color = W.accent2, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                    }
                }
            }
            Text("En OPML-fil är en poddlista som kan exporteras från de flesta poddappar. Alla poddar i filen läggs till i Athena.",
                color = W.secondary, fontSize = 12.sp, lineHeight = 16.sp, modifier = Modifier.padding(horizontal = 24.dp, vertical = 4.dp))
        }
        item {
            Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 12.dp, top = 16.dp, bottom = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Poddar i Athena (${catalog.podcasts.size})", color = W.secondary, fontSize = 13.sp, modifier = Modifier.weight(1f))
                if (catalog.podcasts.isNotEmpty()) {
                    Text(if (selecting) "Avbryt" else "Välj flera", color = W.accent, fontWeight = FontWeight.SemiBold, fontSize = 14.sp,
                        modifier = Modifier.clip(androidx.compose.foundation.shape.CircleShape)
                            .clickable { selecting = !selecting; selected.clear() }.padding(horizontal = 10.dp, vertical = 6.dp))
                }
            }
        }
        if (catalog.podcasts.isEmpty()) {
            item { EmptyState(Icons.Rounded.Podcasts, "Inga poddar än", "Tryck på ”Lägg till podd”.") }
        }
        if (selecting && catalog.podcasts.isNotEmpty()) {
            item {
                val all = selected.size == catalog.podcasts.size
                Text(if (all) "Avmarkera alla" else "Välj alla ${catalog.podcasts.size}", color = W.accent, fontWeight = FontWeight.SemiBold, fontSize = 15.sp,
                    modifier = Modifier.fillMaxWidth().clickable {
                        if (all) selected.clear() else { selected.clear(); selected.addAll(catalog.podcasts.map { it.feedUrl }) }
                    }.padding(horizontal = 20.dp, vertical = 12.dp))
            }
        }
        items(catalog.podcasts.toList(), key = { it.feedUrl }) { p ->
            val isOn = p.feedUrl in selected
            Row(
                Modifier.fillMaxWidth().clickable {
                    if (selecting) { if (isOn) selected.remove(p.feedUrl) else selected.add(p.feedUrl) } else Nav.push(Route.Pod(p))
                }.padding(horizontal = 20.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (selecting) {
                    Icon(if (isOn) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked, if (isOn) "Vald" else "Inte vald",
                        tint = if (isOn) W.accent else Color.White.copy(alpha = 0.35f), modifier = Modifier.size(24.dp))
                    Spacer(Modifier.width(12.dp))
                }
                Artwork(p.artworkUrl, 52.dp)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(p.title, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(p.author, color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                if (!selecting) SmallCircleIcon(Icons.Rounded.Delete, "Ta bort", tint = W.accent) { remove = p }
            }
        }
    }

    androidx.compose.animation.AnimatedVisibility(
        visible = selecting && selected.isNotEmpty(),
        modifier = Modifier.align(Alignment.BottomCenter),
        enter = androidx.compose.animation.slideInVertically { it } + androidx.compose.animation.fadeIn(),
        exit = androidx.compose.animation.slideOutVertically { it } + androidx.compose.animation.fadeOut(),
    ) {
        Row(
            Modifier.navigationBarsPadding().padding(16.dp).fillMaxWidth().height(52.dp)
                .clip(androidx.compose.foundation.shape.RoundedCornerShape(14.dp)).background(Color(0xFFD9443B))
                .clickable(enabled = !removing) { confirmBulk = true },
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            if (removing) androidx.compose.material3.CircularProgressIndicator(color = Color.White, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
            else Icon(Icons.Rounded.Delete, null, tint = Color.White, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(8.dp))
            Text(if (removing) "Tar bort…" else "Ta bort ${selected.size} ${if (selected.size == 1) "podd" else "poddar"}",
                color = Color.White, fontWeight = FontWeight.Bold, fontSize = 16.sp)
        }
    }
    }

    if (confirmBulk) {
        AlertDialog(
            onDismissRequest = { confirmBulk = false },
            containerColor = W.card2,
            title = { Text("Ta bort ${selected.size} ${if (selected.size == 1) "podd" else "poddar"} från Athena?") },
            text = { Text("Poddarna försvinner för alla användare. Det går inte att ångra.") },
            confirmButton = {
                TextButton(onClick = {
                    confirmBulk = false
                    val pods = catalog.podcasts.filter { it.feedUrl in selected }
                    removing = true
                    scope.launch {
                        try {
                            catalog.removeMany(pods)
                            WaveApp.toast("${pods.size} poddar togs bort")
                            selected.clear(); selecting = false
                        } catch (e: Exception) {
                            WaveApp.toast(e.message ?: "Kunde inte ta bort alla")
                        } finally {
                            removing = false
                        }
                    }
                }) { Text("Ta bort", color = Color(0xFFFF6B60)) }
            },
            dismissButton = { TextButton(onClick = { confirmBulk = false }) { Text("Avbryt", color = Color.White) } },
        )
    }

    importMessage?.let { m ->
        AlertDialog(
            onDismissRequest = { importMessage = null },
            containerColor = W.card2,
            title = { Text("OPML-import") },
            text = { Text(m) },
            confirmButton = { TextButton(onClick = { importMessage = null }) { Text("OK", color = W.accent) } },
        )
    }

    remove?.let { p ->
        AlertDialog(
            onDismissRequest = { remove = null },
            containerColor = W.card2,
            title = { Text("Ta bort ${p.title}?") },
            text = { Text("Podden försvinner för alla användare. Det går inte att ångra.") },
            confirmButton = {
                TextButton(onClick = {
                    remove = null
                    scope.launch {
                        try {
                            catalog.remove(p)
                            WaveApp.toast("Podden togs bort")
                        } catch (e: Exception) {
                            WaveApp.toast(e.message ?: "Kunde inte ta bort podden")
                        }
                    }
                }) { Text("Ta bort", color = W.accent) }
            },
            dismissButton = { TextButton(onClick = { remove = null }) { Text("Avbryt", color = Color.White) } },
        )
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
