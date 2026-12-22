package com.danielape.wave.ui

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.danielape.wave.Episode
import com.danielape.wave.Podcast
import com.danielape.wave.SourceBook
import com.danielape.wave.SourceFile
import com.danielape.wave.SourceItem
import com.danielape.wave.Sources
import com.danielape.wave.TorBox
import com.danielape.wave.WaveApp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

// Inställningar → Källor, och Ljudböcker → Källor (sök och bläddra i egna JSON-källor)

@Composable
private fun Card(content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp).fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(W.card), content = content)
}

@Composable
private fun Badge(text: String) {
    Text(text, fontSize = 10.sp, fontWeight = FontWeight.Bold, color = W.accent,
        modifier = Modifier.clip(CircleShape).background(W.accent.copy(alpha = 0.18f)).padding(horizontal = 6.dp, vertical = 2.dp))
}

/** Listan med metadatakällor eller nedladdningskällor */
@Composable
fun SourceListScreen(kind: String) {
    var adding by remember { mutableStateOf(false) }
    val list = Sources.list(kind)
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar(if (kind == "metadata") "Metadatakällor" else "Nedladdningskällor") {
            SmallCircleIcon(Icons.Rounded.Add, "Lägg till källa") { adding = true }
        }
        LazyColumn(contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            item {
                Card {
                    list.forEachIndexed { i, s ->
                        if (i > 0) Box(Modifier.fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.06f)))
                        Row(
                            Modifier.fillMaxWidth().clickable { Nav.push(Route.SourceDetail(s.id)) }.padding(horizontal = 14.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(if (kind == "metadata") Icons.Rounded.AutoStories else if (s.isDebrid) Icons.Rounded.Link else Icons.Rounded.Download,
                                null, tint = if (s.enabled) W.accent else W.secondary, modifier = Modifier.size(22.dp))
                            Spacer(Modifier.width(12.dp))
                            Column(Modifier.weight(1f)) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Text(s.name, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    if (s.builtIn) Badge("Inbyggd")
                                    if (s.isDebrid) Badge("Debrid")
                                }
                                if (s.summary.isNotEmpty()) Text(s.summary, fontSize = 12.sp, color = W.secondary, maxLines = 2)
                            }
                            Switch(checked = s.enabled, onCheckedChange = { Sources.setEnabled(s, it) },
                                colors = SwitchDefaults.colors(checkedTrackColor = W.accent, checkedThumbColor = W.onAccent))
                        }
                    }
                }
            }
            item {
                Text(
                    if (kind == "metadata") "Metadatakällor ger titlar, författare och omslag, och fyller Utforska under Källor i Ljudböcker."
                    else "Nedladdningskällor letar upp ljudfiler och ljudboksflöden till en bok. Samma JSON-format som i Cinder och Pageturner fungerar.",
                    fontSize = 13.sp, color = W.secondary, modifier = Modifier.padding(horizontal = 32.dp, vertical = 4.dp),
                )
            }
        }
    }
    if (adding) SourceAddDialog(kind) { adding = false }
}

/** Lägg till en källa: länk, inklistrad JSON eller fil */
@Composable
private fun SourceAddDialog(kind: String, onClose: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var mode by remember { mutableIntStateOf(0) }
    var link by remember { mutableStateOf("") }
    var pasted by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        runCatching {
            val text = ctx.contentResolver.openInputStream(uri)!!.use { String(it.readBytes()) }
            Sources.importJson(text, kind)
        }.onSuccess { onClose() }.onFailure { error = tr(it.message ?: "Fel") }
    }
    AlertDialog(
        onDismissRequest = onClose,
        containerColor = W.card,
        title = { Text("Lägg till källa", fontWeight = FontWeight.Bold) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(Modifier.fillMaxWidth().clip(CircleShape).background(W.card2).padding(3.dp)) {
                    listOf("Länk", "Klistra in", "Fil").forEachIndexed { i, l ->
                        Box(
                            Modifier.weight(1f).height(34.dp).clip(CircleShape).background(if (mode == i) W.accent else Color.Transparent)
                                .clickable { mode = i; error = null },
                            contentAlignment = Alignment.Center,
                        ) { Text(l, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = if (mode == i) W.onAccent else Color.White) }
                    }
                }
                when (mode) {
                    0 -> {
                        OutlinedTextField(link, { link = it }, placeholder = { Text("https://…/source.json") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                        Text("Adressen till en JSON-fil med en eller flera källor.", fontSize = 12.sp, color = W.secondary)
                    }
                    1 -> OutlinedTextField(pasted, { pasted = it }, modifier = Modifier.fillMaxWidth().heightIn(min = 180.dp, max = 300.dp),
                        textStyle = LocalTextStyle.current.copy(fontFamily = FontFamily.Monospace, fontSize = 12.sp))
                    else -> AccentButton("Välj en JSON-fil", icon = Icons.Rounded.UploadFile) {
                        picker.launch(arrayOf("application/json", "text/plain", "application/octet-stream", "*/*"))
                    }
                }
                error?.let { Text(it, color = Color(0xFFFF6B6B), fontSize = 13.sp) }
            }
        },
        confirmButton = {
            if (mode != 2) TextButton(enabled = !busy && (if (mode == 0) link.isNotBlank() else pasted.isNotBlank()), onClick = {
                error = null
                if (mode == 1) {
                    runCatching { Sources.importJson(pasted, kind) }.onSuccess { onClose() }.onFailure { error = tr(it.message ?: "Fel") }
                } else {
                    busy = true
                    scope.launch {
                        runCatching { Sources.importUrl(link, kind) }.onSuccess { onClose() }.onFailure { error = tr(it.message ?: "Fel") }
                        busy = false
                    }
                }
            }) { Text(if (busy) "…" else "Lägg till", color = W.accent, fontWeight = FontWeight.SemiBold) }
        },
        dismissButton = { TextButton(onClick = onClose) { Text("Avbryt", color = W.secondary) } },
    )
}

/** En källa: info, nyckel, test, JSON och ta bort */
@Composable
fun SourceDetailScreen(id: String) {
    val s = Sources.list("metadata").plus(Sources.list("download")).firstOrNull { it.id == id }
    val scope = rememberCoroutineScope()
    var key by remember { mutableStateOf(s?.let { Sources.key(it) } ?: "") }
    var testing by remember { mutableStateOf(false) }
    var result by remember { mutableStateOf<String?>(null) }
    var showJson by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar(s?.name ?: "")
        if (s == null) return@Column
        LazyColumn(contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            item {
                Card {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(s.name, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                            if (s.version.isNotEmpty()) Text("v" + s.version, fontSize = 12.sp, color = W.secondary)
                            if (s.builtIn) Badge("Inbyggd")
                        }
                        if (s.summary.isNotEmpty()) Text(s.summary, fontSize = 14.sp, color = W.secondary)
                    }
                    Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("Påslagen", modifier = Modifier.weight(1f))
                        Switch(checked = s.enabled, onCheckedChange = { Sources.setEnabled(s, it) },
                            colors = SwitchDefaults.colors(checkedTrackColor = W.accent, checkedThumbColor = W.onAccent))
                    }
                }
            }
            if (s.isDebrid) item {
                Card {
                    Text("Den här källan ger länkar till en debrid-tjänst. Athena kan inte spela sådana länkar än, så källan visar bara vad den hittar.",
                        fontSize = 13.sp, color = W.secondary, modifier = Modifier.padding(16.dp))
                }
            }
            if (s.needsKey) item {
                Card {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("Nyckel", fontWeight = FontWeight.SemiBold)
                        OutlinedTextField(key, { key = it }, placeholder = { Text("API-nyckel") }, singleLine = true,
                            visualTransformation = PasswordVisualTransformation(), modifier = Modifier.fillMaxWidth())
                        AccentButton("Spara nyckeln") { Sources.setKey(s, key); result = tr("Nyckeln är sparad") }
                        Text("Nyckeln sparas bara i appen på den här enheten och skickas bara till den här källan.", fontSize = 12.sp, color = W.secondary)
                    }
                }
            }
            item {
                Card {
                    Row(
                        Modifier.fillMaxWidth().clickable(enabled = !testing) {
                            testing = true; result = null
                            scope.launch {
                                Sources.test(s).onSuccess { n -> result = tr("Fungerar") + " · " + tr("# träffar").replace("#", "$n") }
                                    .onFailure { result = tr(it.message ?: "Fel") }
                                testing = false
                            }
                        }.padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.Bolt, null, tint = W.accent)
                        Spacer(Modifier.width(12.dp))
                        Text("Testa källan", modifier = Modifier.weight(1f))
                        if (testing) CircularProgressIndicator(Modifier.size(20.dp), color = W.accent, strokeWidth = 2.dp)
                    }
                    result?.let { Text(it, fontSize = 13.sp, color = W.secondary, modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 12.dp)) }
                    s.originUrl?.let { origin ->
                        Row(
                            Modifier.fillMaxWidth().clickable {
                                scope.launch {
                                    runCatching { Sources.importUrl(origin, s.kind) }
                                        .onSuccess { result = tr("Källan är uppdaterad") }.onFailure { result = tr(it.message ?: "Fel") }
                                }
                            }.padding(16.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(Icons.Rounded.Refresh, null, tint = W.accent)
                            Spacer(Modifier.width(12.dp))
                            Text("Hämta senaste versionen")
                        }
                    }
                    Row(Modifier.fillMaxWidth().clickable { showJson = !showJson }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.DataObject, null, tint = W.accent)
                        Spacer(Modifier.width(12.dp))
                        Text(if (showJson) "Dölj JSON" else "Visa JSON")
                    }
                    if (showJson) SelectionContainer {
                        androidx.compose.material3.Text(s.raw, fontFamily = FontFamily.Monospace, fontSize = 11.sp, color = W.secondary,
                            modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 16.dp))
                    }
                }
            }
            if (!s.builtIn) item {
                Card {
                    Row(Modifier.fillMaxWidth().clickable { Sources.remove(s); Nav.pop() }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Delete, null, tint = Color(0xFFFF6B6B))
                        Spacer(Modifier.width(12.dp))
                        Text("Ta bort källan", color = Color(0xFFFF6B6B))
                    }
                }
            }
        }
    }
}

/** Bokomslag i stående format (2:3) */
@Composable
private fun BookCover(url: String?, title: String, modifier: Modifier = Modifier) {
    Box(
        modifier.aspectRatio(2f / 3f).clip(RoundedCornerShape(8.dp)).background(Brush.verticalGradient(listOf(W.card2, W.card))),
        contentAlignment = Alignment.Center,
    ) {
        androidx.compose.material3.Text(title, fontSize = 11.sp, color = W.secondary, textAlign = TextAlign.Center, modifier = Modifier.padding(8.dp), maxLines = 4)
        if (url != null) AsyncImage(url, null, contentScale = ContentScale.Crop, modifier = Modifier.matchParentSize())
    }
}

@Composable
private fun BookCell(b: SourceBook, modifier: Modifier = Modifier) {
    Column(modifier.pressable { Nav.push(Route.SourceBookPage(b)) }) {
        BookCover(b.cover, b.title, Modifier.fillMaxWidth())
        Spacer(Modifier.height(6.dp))
        androidx.compose.material3.Text(b.title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
        if (b.author.isNotEmpty()) androidx.compose.material3.Text(b.author, fontSize = 12.sp, color = W.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** Ljudböcker → Källor: sök och bläddra bland böcker i källorna */
@Composable
fun SourceBrowseScreen() {
    var query by rememberSaveable { mutableStateOf("") }
    var results by remember { mutableStateOf<List<SourceBook>>(emptyList()) }
    var searching by remember { mutableStateOf(false) }
    var sections by remember { mutableStateOf<List<com.danielape.wave.SourceSection>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var menu by remember { mutableStateOf(false) }
    val hasMeta = Sources.enabled("metadata").isNotEmpty()
    LaunchedEffect(Unit) { sections = Sources.discoverSections(); loading = false }
    LaunchedEffect(query) {
        val q = query.trim()
        if (q.length < 2) { results = emptyList(); return@LaunchedEffect }
        delay(450)
        searching = true
        results = Sources.searchBooks(q)
        searching = false
    }
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar("Källor") {
            Box {
                SmallCircleIcon(Icons.Rounded.Tune, "Hantera källor") { menu = true }
                DropdownMenu(menu, { menu = false }) {
                    DropdownMenuItem({ Text("Metadatakällor") }, { menu = false; Nav.push(Route.Sources("metadata")) })
                    DropdownMenuItem({ Text("Nedladdningskällor") }, { menu = false; Nav.push(Route.Sources("download")) })
                    DropdownMenuItem({ Text("Mina TorBox-filer") }, { menu = false; Nav.push(Route.MyTorBox) })
                }
            }
        }
        SearchField(query, "Sök titel eller författare", Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) { query = it }
        when {
            !hasMeta -> EmptyState(Icons.Rounded.Extension, "Inga metadatakällor är påslagna", "Slå på eller lägg till en under Inställningar → Källor.")
            query.trim().length >= 2 -> when {
                searching && results.isEmpty() -> Box(Modifier.fillMaxWidth().padding(48.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = W.accent) }
                results.isEmpty() -> EmptyState(Icons.Rounded.SearchOff, "Inga träffar", "Prova en annan titel eller en annan källa.")
                else -> LazyColumn(contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 40.dp + LocalDockHeight.current)) {
                    items(results.chunked(3)) { row ->
                        Row(Modifier.padding(vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            row.forEach { BookCell(it, Modifier.weight(1f)) }
                            repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
                        }
                    }
                }
            }
            loading && sections.isEmpty() -> Box(Modifier.fillMaxWidth().padding(48.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = W.accent) }
            else -> LazyColumn(contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
                items(sections, key = { it.id }) { sec ->
                    Text(sec.title, fontSize = 20.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(start = 16.dp, top = 18.dp, bottom = 10.dp))
                    LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        items(sec.books) { BookCell(it, Modifier.width(120.dp)) }
                    }
                }
            }
        }
    }
}

/** En bok från en källa: info och ljudfilerna som nedladdningskällorna hittar */
@Composable
fun SourceBookScreen(book: SourceBook) {
    val scope = rememberCoroutineScope()
    var files by remember { mutableStateOf<List<SourceFile>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var working by remember { mutableStateOf<SourceFile?>(null) }
    var message by remember { mutableStateOf<String?>(null) }
    val hasDownload = Sources.enabled("download").isNotEmpty()
    var report by remember { mutableStateOf<List<String>>(emptyList()) }
    LaunchedEffect(book) { val r = Sources.findFilesWithReport(book); files = r.first; report = r.second; loading = false }

    fun act(f: SourceFile, download: Boolean) {
        working = f; message = null
        scope.launch {
            runCatching { Sources.resolve(f) }.onSuccess { url ->
                val e = Episode(id = url, podcastFeed = "source:" + f.sourceId, podcastTitle = book.author.ifEmpty { book.title },
                    title = f.title, summary = book.description, audioUrl = url, artworkUrl = book.cover)
                if (download) { WaveApp.library.download(e); message = tr("Laddas ner – finns sedan under Bibliotek → Nedladdat") }
                else { WaveApp.player.play(e); Nav.nowPlaying = true }
            }.onFailure { message = tr(it.message ?: "Fel") }
            working = null
        }
    }

    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar(book.title)
        LazyColumn(contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 40.dp + LocalDockHeight.current), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    BookCover(book.cover, book.title, Modifier.width(130.dp))
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        androidx.compose.material3.Text(book.title, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                        if (book.author.isNotEmpty()) androidx.compose.material3.Text(book.author, color = W.secondary)
                        book.year?.let { androidx.compose.material3.Text(it, fontSize = 12.sp, color = W.secondary) }
                        androidx.compose.material3.Text(book.sourceName, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = W.accent)
                    }
                }
            }
            if (book.genres.isNotEmpty()) item {
                Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    book.genres.forEach { g ->
                        androidx.compose.material3.Text(g, fontSize = 12.sp, modifier = Modifier.clip(CircleShape).background(W.card2).padding(horizontal = 10.dp, vertical = 5.dp))
                    }
                }
            }
            book.description?.takeIf { it.isNotEmpty() }?.let { d ->
                item { androidx.compose.material3.Text(d, fontSize = 14.sp, color = W.secondary, maxLines = 8, overflow = TextOverflow.Ellipsis) }
            }
            item { Text("Ljudfiler", fontSize = 17.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(top = 6.dp)) }
            item {
                when {
                    !hasDownload -> Text("Inga nedladdningskällor är påslagna. Lägg till en under Inställningar → Källor.", fontSize = 14.sp, color = W.secondary)
                    loading -> Row(verticalAlignment = Alignment.CenterVertically) {
                        CircularProgressIndicator(Modifier.size(20.dp), color = W.accent, strokeWidth = 2.dp)
                        Spacer(Modifier.width(10.dp)); Text("Letar i dina källor …", color = W.secondary)
                    }
                    files.isEmpty() -> Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("Ingen av dina källor hittade boken.", fontSize = 14.sp, color = W.secondary)
                        report.forEach { androidx.compose.material3.Text(it, fontSize = 12.sp, color = W.secondary) }
                    }
                    else -> Column(Modifier.clip(RoundedCornerShape(14.dp)).background(W.card)) {
                        files.forEachIndexed { i, f ->
                            if (i > 0) Box(Modifier.fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.06f)))
                            val playable = f.kind == "feed" || f.kind == "audio"
                            Row(
                                Modifier.fillMaxWidth().clickable(enabled = playable) {
                                    if (f.kind == "feed") Nav.push(Route.Pod(Podcast(feedUrl = f.url, title = book.title, author = book.author,
                                        artworkUrl = book.cover, summary = book.description, kind = "audiobook")))
                                    else act(f, false)
                                }.padding(horizontal = 14.dp, vertical = 12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(when (f.kind) { "feed" -> Icons.Rounded.ListAlt; "audio" -> Icons.Rounded.PlayCircle; "debrid" -> Icons.Rounded.Link; else -> Icons.Rounded.Description },
                                    null, tint = if (playable) W.accent else W.secondary, modifier = Modifier.size(24.dp))
                                Spacer(Modifier.width(12.dp))
                                Column(Modifier.weight(1f)) {
                                    androidx.compose.material3.Text(f.title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                    val sub = listOfNotNull(f.sourceName, f.format?.uppercase(), f.quality,
                                        f.size?.let { android.text.format.Formatter.formatShortFileSize(LocalContext.current, it.toLong()) })
                                        .filter { it.isNotEmpty() }.joinToString(" · ")
                                    androidx.compose.material3.Text(sub, fontSize = 12.sp, color = W.secondary, maxLines = 1)
                                    when (f.kind) {
                                        "debrid" -> Text("Stöds inte", fontSize = 11.sp, color = W.secondary)
                                        "other" -> Text("Inte en ljudfil", fontSize = 11.sp, color = W.secondary)
                                    }
                                }
                                if (working == f) CircularProgressIndicator(Modifier.size(20.dp), color = W.accent, strokeWidth = 2.dp)
                                else if (f.kind == "audio") SmallCircleIcon(Icons.Rounded.Download, "Ladda ner", tint = W.accent, background = Color.Transparent) { act(f, true) }
                                else if (f.kind == "feed") Icon(Icons.Rounded.ChevronRight, null, tint = W.secondary)
                            }
                        }
                    }
                }
            }
            message?.let { m -> item { androidx.compose.material3.Text(m, fontSize = 13.sp, color = W.secondary) } }
        }
    }
}


/** Inställningar → Källor → TorBox: nyckeln och ett test */
@Composable
fun TorBoxSettingsScreen() {
    val scope = rememberCoroutineScope()
    var key by remember { mutableStateOf(TorBox.key ?: "") }
    var status by remember { mutableStateOf<String?>(null) }
    var testing by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar("TorBox")
        LazyColumn(contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            item {
                Card {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        OutlinedTextField(key, { key = it }, placeholder = { Text("API-nyckel") }, singleLine = true,
                            visualTransformation = PasswordVisualTransformation(), modifier = Modifier.fillMaxWidth())
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            AccentButton("Spara") { TorBox.setKey(key); status = tr("Nyckeln är sparad") }
                            AccentButton("Testa anslutningen", enabled = key.isNotBlank(), loading = testing) {
                                TorBox.setKey(key); testing = true; status = null
                                scope.launch {
                                    runCatching { TorBox.account() }.onSuccess { status = tr("Ansluten") + " · " + it }.onFailure { status = tr(it.message ?: "Fel") }
                                    testing = false
                                }
                            }
                        }
                        status?.let { Text(it, fontSize = 13.sp, color = W.secondary) }
                        if (key.isNotBlank()) Text("Ta bort nyckeln", color = Color(0xFFFF6B6B), fontSize = 14.sp,
                            modifier = Modifier.clickable { key = ""; TorBox.setKey(null); status = null }.padding(vertical = 4.dp))
                    }
                }
            }
            item {
                Text("Athena spelar och laddar ner ljudfilerna i ditt TorBox-konto under Mina TorBox-filer. Nyckeln hittar du på torbox.app under Settings. Den sparas bara i appen på den här enheten och skickas bara till TorBox.",
                    fontSize = 13.sp, color = W.secondary, modifier = Modifier.padding(horizontal = 32.dp, vertical = 4.dp))
            }
        }
    }
}

/** Ljudfilerna i en debrid-länk via TorBox: spela eller ladda ner en eller alla */
@Composable
fun TorBoxFilesScreen(torrentId: Int?, link: String?, book: SourceBook) {
    var result by remember { mutableStateOf<Pair<Int, List<TorBox.TbFile>>?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var loading by remember { mutableStateOf(true) }
    var reload by remember { mutableIntStateOf(0) }
    var message by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(reload) {
        loading = true; error = null
        runCatching { TorBox.audioFiles(torrentId, link, book.title) }.onSuccess { result = it }.onFailure { error = tr(it.message ?: "Fel") }
        loading = false
    }
    fun episodes(): List<Episode> {
        val (tid, files) = result ?: return emptyList()
        return files.map { f ->
            Episode(id = "torbox:$tid:${f.id}", podcastFeed = "torbox:$tid", podcastTitle = book.author.ifEmpty { book.title },
                title = if (files.size == 1) book.title else f.shortName.substringBeforeLast("."), summary = book.description,
                audioUrl = TorBox.streamUrl(tid, f.id), artworkUrl = book.cover)
        }
    }
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar("TorBox")
        LazyColumn(contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            item {
                Card {
                    Row(Modifier.padding(14.dp), horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                        BookCover(book.cover, book.title, Modifier.width(64.dp))
                        Column(Modifier.weight(1f)) {
                            androidx.compose.material3.Text(book.title, fontWeight = FontWeight.Bold)
                            if (book.author.isNotEmpty()) androidx.compose.material3.Text(book.author, fontSize = 14.sp, color = W.secondary)
                        }
                    }
                }
            }
            when {
                loading -> item {
                    Row(Modifier.padding(24.dp), verticalAlignment = Alignment.CenterVertically) {
                        CircularProgressIndicator(Modifier.size(20.dp), color = W.accent, strokeWidth = 2.dp)
                        Spacer(Modifier.width(10.dp)); Text("Skickar till TorBox …", color = W.secondary)
                    }
                }
                error != null -> item {
                    Card {
                        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            androidx.compose.material3.Text(error!!, fontSize = 14.sp, color = W.secondary)
                            AccentButton("Försök igen") { reload++ }
                        }
                    }
                }
                else -> {
                    item {
                        Card {
                            Row(Modifier.fillMaxWidth().clickable {
                                val eps = episodes()
                                eps.firstOrNull()?.let { WaveApp.player.play(it); Nav.nowPlaying = true }
                                eps.drop(1).forEach { WaveApp.library.enqueue(it) }
                            }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Rounded.PlayArrow, null, tint = W.accent); Spacer(Modifier.width(12.dp)); Text("Spela alla")
                            }
                            Row(Modifier.fillMaxWidth().clickable {
                                episodes().forEach { WaveApp.library.download(it) }
                                message = tr("Laddas ner – finns sedan under Bibliotek → Nedladdat")
                            }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Rounded.Download, null, tint = W.accent); Spacer(Modifier.width(12.dp)); Text("Ladda ner alla")
                            }
                            message?.let { androidx.compose.material3.Text(it, fontSize = 13.sp, color = W.secondary, modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 12.dp)) }
                        }
                    }
                    item {
                        val files = result?.second ?: emptyList()
                        Card {
                            episodes().forEachIndexed { i, e ->
                                if (i > 0) Box(Modifier.fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.06f)))
                                Row(Modifier.fillMaxWidth().clickable { WaveApp.player.play(e); Nav.nowPlaying = true }
                                    .padding(horizontal = 14.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Icon(Icons.Rounded.PlayCircle, null, tint = W.accent, modifier = Modifier.size(26.dp))
                                    Spacer(Modifier.width(12.dp))
                                    Column(Modifier.weight(1f)) {
                                        androidx.compose.material3.Text(e.title, fontSize = 14.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                        androidx.compose.material3.Text(android.text.format.Formatter.formatShortFileSize(LocalContext.current, files.getOrNull(i)?.size?.toLong() ?: 0L),
                                            fontSize = 12.sp, color = W.secondary)
                                    }
                                    SmallCircleIcon(Icons.Rounded.Download, "Ladda ner", tint = W.accent, background = Color.Transparent) { WaveApp.library.download(e) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}


/** Mina TorBox-filer: det som finns i ditt TorBox-konto, och egna magnetlänkar eller torrentfiler */
@Composable
fun MyTorBoxScreen() {
    var items by remember { mutableStateOf<List<TorBox.Item>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var error by remember { mutableStateOf<String?>(null) }
    var adding by remember { mutableStateOf(false) }
    var reload by remember { mutableIntStateOf(0) }
    val hasKey = TorBox.key != null
    LaunchedEffect(reload) {
        if (!hasKey) { loading = false; return@LaunchedEffect }
        loading = true
        runCatching { TorBox.myList() }.onSuccess { items = it; error = null }.onFailure { error = tr(it.message ?: "Fel") }
        loading = false
    }
    Column(Modifier.fillMaxSize().screenBackground()) {
        BackBar("Mina TorBox-filer") {
            if (hasKey) SmallCircleIcon(Icons.Rounded.Add, "Lägg till") { adding = true }
        }
        LazyColumn(contentPadding = PaddingValues(bottom = 40.dp + LocalDockHeight.current)) {
            when {
                !hasKey -> item {
                    Card {
                        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text("Lägg till din TorBox-nyckel under Inställningar → Källor → TorBox", color = W.secondary)
                            AccentButton("TorBox") { Nav.push(Route.TorBoxSettings) }
                        }
                    }
                }
                loading && items.isEmpty() -> item {
                    Row(Modifier.padding(24.dp), verticalAlignment = Alignment.CenterVertically) {
                        CircularProgressIndicator(Modifier.size(20.dp), color = W.accent, strokeWidth = 2.dp)
                        Spacer(Modifier.width(10.dp)); Text("Hämtar dina filer …", color = W.secondary)
                    }
                }
                error != null -> item { Card { androidx.compose.material3.Text(error!!, color = W.secondary, modifier = Modifier.padding(16.dp)) } }
                items.isEmpty() -> item {
                    Card { Text("Ditt TorBox-konto är tomt. Lägg till en egen magnetlänk eller torrentfil med plus-knappen.", color = W.secondary, modifier = Modifier.padding(16.dp)) }
                }
                else -> item {
                    Card {
                        items.forEachIndexed { i, t ->
                            if (i > 0) Box(Modifier.fillMaxWidth().height(0.5.dp).background(Color.White.copy(alpha = 0.06f)))
                            Row(
                                Modifier.fillMaxWidth().clickable { Nav.push(Route.TorBoxFiles(t.id, null, SourceBook(t.name, "", sourceName = "TorBox"))) }
                                    .padding(horizontal = 14.dp, vertical = 12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column(Modifier.weight(1f)) {
                                    androidx.compose.material3.Text(t.name, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                    val state = if (t.ready) tr("Klar") else tr("Hämtas # %").replace("#", "${(t.progress * 100).toInt()}")
                                    androidx.compose.material3.Text(
                                        android.text.format.Formatter.formatShortFileSize(LocalContext.current, t.size.toLong()) + " · " + state,
                                        fontSize = 12.sp, color = if (t.ready) W.secondary else W.accent)
                                }
                                Icon(Icons.Rounded.ChevronRight, null, tint = W.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
    if (adding) TorBoxAddDialog { adding = false; reload++ }
}

/** Lägg till en egen magnetlänk eller torrentfil i TorBox */
@Composable
private fun TorBoxAddDialog(onClose: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var link by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    fun run(work: suspend () -> Int) {
        busy = true; error = null
        scope.launch {
            runCatching { work() }.onSuccess { onClose() }.onFailure { error = tr(it.message ?: "Fel") }
            busy = false
        }
    }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        val bytes = runCatching { ctx.contentResolver.openInputStream(uri)!!.use { it.readBytes() } }.getOrNull() ?: return@rememberLauncherForActivityResult
        run { TorBox.add(bytes, "") }
    }
    AlertDialog(
        onDismissRequest = onClose,
        containerColor = W.card,
        title = { Text("Lägg till i TorBox", fontWeight = FontWeight.Bold) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                OutlinedTextField(link, { link = it }, placeholder = { Text("magnet:?xt=urn:btih:…") }, maxLines = 4, modifier = Modifier.fillMaxWidth())
                AccentButton("Välj en torrentfil", icon = Icons.Rounded.UploadFile) { picker.launch(arrayOf("application/x-bittorrent", "*/*")) }
                Text("Bara sådant du själv äger eller har rätt att dela. Filen läggs i ditt TorBox-konto och syns sedan under Mina TorBox-filer.",
                    fontSize = 12.sp, color = W.secondary)
                error?.let { androidx.compose.material3.Text(it, color = Color(0xFFFF6B6B), fontSize = 13.sp) }
            }
        },
        confirmButton = {
            TextButton(enabled = !busy && link.isNotBlank(), onClick = { run { TorBox.add(link) } }) {
                Text(if (busy) "…" else "Lägg till", color = W.accent, fontWeight = FontWeight.SemiBold)
            }
        },
        dismissButton = { TextButton(onClick = onClose) { Text("Avbryt", color = W.secondary) } },
    )
}
