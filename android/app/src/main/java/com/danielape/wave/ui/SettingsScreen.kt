package com.danielape.wave.ui

import androidx.compose.foundation.background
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
    Column(Modifier.padding(horizontal = 20.dp, vertical = 8.dp)) {
        if (title != null) {
            Text(title.uppercase(), fontSize = 12.sp, fontWeight = FontWeight.Bold, color = W.secondary, letterSpacing = 1.sp, modifier = Modifier.padding(start = 4.dp, bottom = 8.dp))
        }
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(W.card), content = content)
    }
}

@Composable
private fun SettingRow(label: String, value: String? = null, sub: String? = null, color: Color = Color.White, onClick: (() -> Unit)? = null, trailing: (@Composable () -> Unit)? = null) {
    Row(
        Modifier
            .fillMaxWidth()
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(label, color = color, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            if (sub != null) Text(sub, color = W.secondary, fontSize = 12.sp)
        }
        if (value != null) Text(value, color = W.secondary, fontSize = 14.sp)
        trailing?.invoke()
        if (onClick != null && trailing == null) Icon(Icons.Rounded.ChevronRight, null, tint = W.secondary)
    }
}

@Composable
private fun ToggleRow(label: String, sub: String? = null, checked: Boolean, onChange: (Boolean) -> Unit) {
    SettingRow(label, sub = sub, onClick = { onChange(!checked) }) {
        Switch(
            checked = checked, onCheckedChange = onChange,
            colors = SwitchDefaults.colors(checkedTrackColor = W.accent, checkedThumbColor = Color.White, uncheckedTrackColor = W.card2),
        )
    }
}

@Composable
fun SettingsScreen() {
    val prefs = WaveApp.prefs
    val lib = WaveApp.library
    val catalog = WaveApp.catalog
    var editName by remember { mutableStateOf(false) }
    var pick by remember { mutableStateOf<String?>(null) }
    var confirm by remember { mutableStateOf<String?>(null) }

    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 40.dp)) {
        item { BackBar("Inställningar") }
        item {
            Row(
                Modifier.fillMaxWidth().padding(20.dp).clip(RoundedCornerShape(18.dp)).background(W.card).clickable { editName = true }.padding(16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                ProfileAvatar(56.dp)
                Spacer(Modifier.width(14.dp))
                Column(Modifier.weight(1f)) {
                    Text(prefs.name.ifBlank { "Lägg till ditt namn" }, fontSize = 18.sp, fontWeight = FontWeight.ExtraBold)
                    Text("Tryck för att ändra", color = W.secondary, fontSize = 13.sp)
                }
            }
        }
        item {
            Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Stat(lib.listenedLabel, "Lyssnat", Modifier.weight(1f))
                Stat("${lib.finishedCount}", "Avsnitt klara", Modifier.weight(1f))
                Stat("${lib.subscriptions.size}", "Följer", Modifier.weight(1f))
            }
        }
        item {
            Group("Uppspelning") {
                SettingRow("Hoppa bakåt", value = "${prefs.skipBack} s", onClick = { pick = "back" })
                SettingRow("Hoppa framåt", value = "${prefs.skipForward} s", onClick = { pick = "fwd" })
                ToggleRow("Spela nästa i kön automatiskt", "När ett avsnitt tar slut", prefs.autoNext) { prefs.updateAutoNext(it) }
            }
        }
        item {
            Group("Nedladdningar") {
                ToggleRow("Ladda ner nya avsnitt automatiskt", "Senaste avsnittet i poddarna du följer", prefs.autoDownload) { prefs.updateAutoDownload(it) }
                ToggleRow("Ta bort när avsnittet är spelat", "Sparar utrymme på telefonen", prefs.deleteAfterPlay) { prefs.updateDeleteAfterPlay(it) }
                val mb = lib.downloadedBytes / (1024 * 1024)
                SettingRow("Nedladdat", value = "${lib.downloads.size} st · $mb MB")
            }
        }
        item {
            Group("Data") {
                SettingRow("Rensa historik", onClick = { confirm = "history" })
                SettingRow("Nollställ allt", color = W.accent, onClick = { confirm = "reset" })
            }
        }
        item {
            Group("Admin") {
                if (catalog.isAdmin) {
                    SettingRow("Hantera poddar", sub = catalog.adminEmail, onClick = { Nav.push(Route.Admin) })
                    SettingRow("Logga ut", color = W.accent, onClick = { catalog.logout(); WaveApp.toast("Utloggad") })
                } else {
                    SettingRow("Logga in som admin", sub = "Bara för den som sköter poddarna i Audiva", onClick = { Nav.push(Route.Login) })
                }
            }
        }
        item {
            Text(
                "Audiva för Android\nDet du följer och lyssnar på sparas bara på den här telefonen.",
                color = W.secondary, fontSize = 12.sp, modifier = Modifier.fillMaxWidth().padding(24.dp),
                textAlign = androidx.compose.ui.text.style.TextAlign.Center,
            )
        }
    }

    if (editName) {
        var value by remember { mutableStateOf(prefs.name) }
        AlertDialog(
            onDismissRequest = { editName = false },
            containerColor = W.card2,
            title = { Text("Vad heter du?") },
            text = {
                TextField(value = value, onValueChange = { value = it.take(30) }, singleLine = true, colors = waveFieldColors(), placeholder = { Text("Ditt namn") })
            },
            confirmButton = { TextButton(onClick = { prefs.updateName(value.trim()); editName = false }) { Text("Spara", color = W.accent) } },
            dismissButton = { TextButton(onClick = { editName = false }) { Text("Avbryt", color = Color.White) } },
        )
    }

    pick?.let { which ->
        val opts = listOf(5, 10, 15, 30, 45, 60)
        OptionDialog(
            title = if (which == "back") "Hoppa bakåt" else "Hoppa framåt",
            options = opts.map { "$it sekunder" },
            selected = opts.indexOf(if (which == "back") prefs.skipBack else prefs.skipForward),
            onPick = { i -> if (which == "back") prefs.updateSkipBack(opts[i]) else prefs.updateSkipForward(opts[i]); pick = null },
            onDismiss = { pick = null },
        )
    }

    confirm?.let { what ->
        AlertDialog(
            onDismissRequest = { confirm = null },
            containerColor = W.card2,
            title = { Text(if (what == "reset") "Nollställ allt?" else "Rensa historik?") },
            text = {
                Text(
                    if (what == "reset") "Alla poddar du följer, nedladdningar och statistik tas bort. Det går inte att ångra."
                    else "Var du slutade och vad du har spelat tas bort. Det går inte att ångra.",
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    if (what == "reset") {
                        WaveApp.player.stopAndClear()
                        lib.resetAll()
                    } else {
                        lib.clearProgress()
                        lib.clearHistoryList()
                    }
                    confirm = null
                    WaveApp.toast("Klart")
                }) { Text(if (what == "reset") "Nollställ" else "Rensa", color = W.accent) }
            },
            dismissButton = { TextButton(onClick = { confirm = null }) { Text("Avbryt", color = Color.White) } },
        )
    }
}

@Composable
private fun Stat(value: String, label: String, modifier: Modifier) {
    Column(
        modifier.clip(RoundedCornerShape(16.dp)).background(W.card).padding(vertical = 14.dp, horizontal = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(value, fontWeight = FontWeight.Black, fontSize = 18.sp, maxLines = 1)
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

    if (!catalog.isAdmin) {
        Column(Modifier.fillMaxSize()) {
            BackBar("Admin")
            EmptyState(Icons.Rounded.Lock, "Inte inloggad", "Logga in som admin för att hantera poddarna.") {
                AccentButton("Logga in") { Nav.pop(); Nav.push(Route.Login) }
            }
        }
        return
    }

    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 40.dp)) {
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
                    Text("poddar i Audiva · ${catalog.adminEmail}", color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
        item {
            AccentButton("Lägg till podd", Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 8.dp), icon = Icons.Rounded.Add) {
                Nav.push(Route.AdminAdd)
            }
        }
        item {
            Text("Poddar i Audiva – alla användare ser dessa", color = W.secondary, fontSize = 13.sp, modifier = Modifier.padding(start = 20.dp, top = 16.dp, bottom = 4.dp))
        }
        if (catalog.podcasts.isEmpty()) {
            item { EmptyState(Icons.Rounded.Podcasts, "Inga poddar än", "Tryck på ”Lägg till podd”.") }
        }
        items(catalog.podcasts.toList(), key = { it.feedUrl }) { p ->
            Row(
                Modifier.fillMaxWidth().clickable { Nav.push(Route.Pod(p)) }.padding(horizontal = 20.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Artwork(p.artworkUrl, 52.dp)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(p.title, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(p.author, color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                SmallCircleIcon(Icons.Rounded.Delete, "Ta bort", tint = W.accent) { remove = p }
            }
        }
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
