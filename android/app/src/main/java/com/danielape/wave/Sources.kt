package com.danielape.wave

import androidx.compose.runtime.mutableStateListOf
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.URLEncoder
import java.text.Normalizer

// Egna källor (som tillägg i Cinder och Pageturner): JSON-filer som beskriver hur Athena ska fråga ett API.
// Metadatakällor ger bokinfo och sektioner till Utforska, nedladdningskällor letar upp ljudfiler eller RSS-flöden.
// Samma format som Cinder Reader, så deras filer går att importera. Två tillägg: ett fält i "mapping" kan vara
// en mall med {fält}, och ett RSS-flöde öppnas som en ljudbok med kapitel.

data class SourceItem(
    val id: String,
    val kind: String, // "metadata" eller "download"
    val raw: String,
    val enabled: Boolean = true,
    val builtIn: Boolean = false,
    val originUrl: String? = null,
) {
    val json: JSONObject get() = runCatching { JSONObject(raw) }.getOrDefault(JSONObject())
    val name: String get() = json.optString("name", id)
    val version: String get() = json.optString("version", "")
    val summary: String get() = json.optString("description", "")
    val isDebrid: Boolean get() = json.optString("type") == "debrid"
    val auth: JSONObject? get() = json.optJSONObject("auth")
    val needsKey: Boolean get() = auth?.optBoolean("userProvided") == true && (auth?.optString("type", "none") ?: "none") != "none"
    val hasDiscover: Boolean get() = kind == "metadata" && json.optJSONObject("capabilities")?.optBoolean("discover") == true

    fun toJson() = JSONObject().put("id", id).put("kind", kind).put("raw", raw).put("enabled", enabled)
        .put("builtIn", builtIn).put("originUrl", originUrl ?: JSONObject.NULL)
}

data class SourceBook(
    val title: String,
    val author: String,
    val cover: String? = null,
    val description: String? = null,
    val year: String? = null,
    val genres: List<String> = emptyList(),
    val seriesName: String? = null,
    val sourceName: String = "",
)

data class SourceSection(val id: String, val title: String, val books: List<SourceBook>)

data class SourceFile(
    val title: String,
    val url: String,
    val format: String?,
    val quality: String?,
    val size: Double?,
    val sourceId: String,
    val sourceName: String,
    val isDebrid: Boolean,
    val needsResolve: Boolean,
) {
    /** "feed" (RSS-flöde), "audio", "debrid" eller "other" */
    val kind: String get() {
        if (isDebrid) return "debrid"
        val f = (format ?: "").lowercase()
        val u = url.lowercase().substringBefore("?")
        if (f in listOf("rss", "xml", "feed", "podcast") || "/rss" in u || u.endsWith(".xml") || u.endsWith(".rss")) return "feed"
        val audio = listOf("mp3", "m4a", "m4b", "aac", "ogg", "opus", "flac", "wav")
        if (f in audio || audio.any { u.endsWith(".$it") } || needsResolve) return "audio"
        return "other"
    }
}

class SourceException(message: String) : Exception(message)

object Sources {
    val items = mutableStateListOf<SourceItem>()
    private val file get() = File(WaveApp.instance.filesDir, "sources.json")
    private val keys get() = WaveApp.instance.getSharedPreferences("source_keys", android.content.Context.MODE_PRIVATE)
    private var loaded = false

    fun load() {
        if (loaded) return
        loaded = true
        val saved = runCatching {
            val a = JSONArray(file.readText())
            (0 until a.length()).map { i ->
                val o = a.getJSONObject(i)
                SourceItem(o.getString("id"), o.getString("kind"), o.getString("raw"), o.optBoolean("enabled", true),
                    o.optBoolean("builtIn"), o.optString("originUrl").takeIf { it.isNotEmpty() && it != "null" })
            }
        }.getOrDefault(emptyList())
        items.clear()
        items.addAll(saved)
        // Torrent- och debrid-sökningar stöds inte längre
        items.removeAll { it.kind == "download" && it.json.optString("type").lowercase() in listOf("torrent", "debrid", "magnet") }
        // De inbyggda finns alltid (kan stängas av men inte tas bort)
        builtIns.reversed().forEach { b ->
            val i = items.indexOfFirst { it.id == b.id }
            if (i < 0) items.add(0, b) else items[i] = items[i].copy(raw = b.raw, builtIn = true)
        }
    }

    private fun save() = runCatching { file.writeText(JSONArray(items.map { it.toJson() }).toString()) }

    fun list(kind: String): List<SourceItem> { load(); return items.filter { it.kind == kind } }
    fun enabled(kind: String) = list(kind).filter { it.enabled }

    fun setEnabled(s: SourceItem, on: Boolean) {
        val i = items.indexOfFirst { it.id == s.id }
        if (i >= 0) { items[i] = items[i].copy(enabled = on); save() }
    }

    fun remove(s: SourceItem) {
        if (s.builtIn) return
        items.removeAll { it.id == s.id }
        keys.edit().remove(s.id).apply()
        save()
    }

    fun key(s: SourceItem): String? = keys.getString(s.id, null)
    fun setKey(s: SourceItem, k: String?) {
        keys.edit().apply { if (k.isNullOrBlank()) remove(s.id) else putString(s.id, k) }.apply()
    }

    /** Lägger till eller ersätter källor från JSON (en källa, en lista eller {"sources": [...]}) */
    fun importJson(text: String, kind: String, origin: String? = null): List<SourceItem> {
        load()
        val configs = mutableListOf<JSONObject>()
        val t = text.trim()
        when {
            t.startsWith("[") -> JSONArray(t).let { a -> (0 until a.length()).forEach { configs += a.getJSONObject(it) } }
            t.startsWith("{") -> {
                val o = JSONObject(t)
                val list = o.optJSONArray("sources") ?: o.optJSONArray("addons") ?: o.optJSONArray("providers")
                if (list != null) (0 until list.length()).forEach { configs += list.getJSONObject(it) } else configs += o
            }
            else -> throw SourceException("Det är inte JSON")
        }
        val added = mutableListOf<SourceItem>()
        for (c in configs) {
            validate(c, kind)
            val item = SourceItem(c.getString("id"), kind, c.toString(2), originUrl = origin)
            val i = items.indexOfFirst { it.id == item.id }
            if (i >= 0) { if (items[i].builtIn) continue; items[i] = item } else items.add(item)
            added += item
        }
        if (added.isEmpty()) throw SourceException("Ingen källa hittades i filen")
        save()
        return added
    }

    suspend fun importUrl(url: String, kind: String): List<SourceItem> {
        val u = url.trim()
        if (!u.startsWith("http")) throw SourceException("Ogiltig adress")
        return importJson(String(Net.request(u)), kind, u)
    }

    private fun validate(c: JSONObject, kind: String) {
        if (!c.has("id") || !c.has("name")) throw SourceException("id och name saknas")
        if (kind == "metadata") {
            if (!c.has("search") && !c.has("discover")) throw SourceException("Det här är ingen metadatakälla")
            val caps = c.optJSONObject("capabilities")
            if (caps?.optBoolean("search") == true && !c.has("search")) throw SourceException("search")
            if (caps?.optBoolean("discover") == true && !c.has("discover")) throw SourceException("discover")
        } else if (c.optJSONObject("request") == null || c.optJSONObject("response") == null) {
            throw SourceException("Det här är ingen nedladdningskälla")
        } else if (c.optString("type").lowercase() in listOf("torrent", "debrid", "magnet")) {
            // Torrentsökningar tas inte emot (egna torrenter läggs till under Mina TorBox-filer)
            throw SourceException("Torrent- och debrid-sökningar stöds inte. Egna torrenter lägger du till under Mina TorBox-filer.")
        }
    }

    // ---------- Sökning ----------

    suspend fun searchBooks(query: String): List<SourceBook> = enabled("metadata").flatMap { s ->
        val search = s.json.optJSONObject("search") ?: return@flatMap emptyList()
        runCatching { fetchBooks(s, search, null, mapOf("QUERY" to query, "PAGE" to "1")) }.getOrDefault(emptyList())
    }

    suspend fun discoverSections(): List<SourceSection> {
        val out = mutableListOf<SourceSection>()
        for (s in enabled("metadata").filter { it.hasDiscover }) {
            val json = s.json
            val sections = json.optJSONObject("discover")?.optJSONArray("sections") ?: continue
            val searchResponse = json.optJSONObject("search")?.optJSONObject("response")
            for (i in 0 until sections.length()) {
                val sec = sections.getJSONObject(i)
                val r = runCatching { fetchBooks(s, sec, searchResponse, mapOf("PAGE" to "1")) }.getOrDefault(emptyList())
                if (r.isNotEmpty()) out += SourceSection(s.id + "." + sec.optString("id", "$i"), sec.optString("title", s.name), r)
            }
        }
        return out
    }

    suspend fun findFiles(book: SourceBook): List<SourceFile> = findFilesWithReport(book).first

    /** Letar i alla nedladdningskällor och berättar hur det gick i var och en (visas när inget hittas) */
    suspend fun findFilesWithReport(book: SourceBook): Pair<List<SourceFile>, List<String>> {
        val all = mutableListOf<SourceFile>()
        val report = mutableListOf<String>()
        for (s in enabled("download")) {
            runCatching { fetchFiles(s, book) }
                .onSuccess { all += it; report += s.name + ": " + com.danielape.wave.ui.tr("# träffar").replace("#", "${it.size}") }
                .onFailure { report += s.name + ": " + com.danielape.wave.ui.tr(it.message ?: "Fel") }
        }
        return all to report
    }

    /** Provsökning (knappen Testa): antal träffar eller ett fel */
    suspend fun test(s: SourceItem): Result<Int> = runCatching {
        if (s.kind == "metadata") {
            val search = s.json.optJSONObject("search")
            if (search != null) fetchBooks(s, search, null, mapOf("QUERY" to "harry potter", "PAGE" to "1")).size
            else {
                val sec = s.json.optJSONObject("discover")?.optJSONArray("sections")?.optJSONObject(0) ?: JSONObject()
                fetchBooks(s, sec, null, mapOf("PAGE" to "1")).size
            }
        } else fetchFiles(s, SourceBook("Pride and Prejudice", "Jane Austen"), applyMatching = false).size
    }

    // ---------- Motorn ----------

    private suspend fun fetchBooks(s: SourceItem, block: JSONObject, fallbackResponse: JSONObject?, vars: Map<String, String>): List<SourceBook> {
        val req = block.optJSONObject("request") ?: throw SourceException("request")
        val response = block.optJSONObject("response") ?: fallbackResponse ?: s.json.optJSONObject("discover")?.optJSONObject("response")
            ?: throw SourceException("response")
        val root = send(req, s, vars)
        val m = response.optJSONObject("mapping") ?: JSONObject()
        return results(root, response.optString("resultsPath", "")).mapNotNull { r ->
            val title = str(r, m.opt("title"))?.takeIf { it.isNotEmpty() } ?: return@mapNotNull null
            SourceBook(
                title = title,
                author = str(r, m.opt("author")) ?: strs(r, m.opt("authors")).firstOrNull() ?: "",
                cover = str(r, m.opt("cover")), description = str(r, m.opt("description")),
                year = str(r, m.opt("publishedYear")), genres = strs(r, m.opt("genres")).take(5),
                seriesName = str(r, m.opt("seriesName")), sourceName = s.name,
            )
        }
    }

    private suspend fun fetchFiles(s: SourceItem, book: SourceBook, applyMatching: Boolean = true): List<SourceFile> {
        val json = s.json
        val req = json.optJSONObject("request") ?: throw SourceException("request")
        val response = json.optJSONObject("response") ?: throw SourceException("response")
        val m = response.optJSONObject("mapping") ?: JSONObject()
        val pag = json.optJSONObject("pagination")
        val start = pag?.optInt("startAt", 1) ?: 1
        val maxPages = minOf(pag?.optInt("maxPages", 1) ?: 1, 5)
        val files = mutableListOf<SourceFile>()
        for (page in start until start + maxPages) {
            val vars = baseVars(book) + ("PAGE" to "$page")
            val root = send(req, s, vars)
            val rows = results(root, response.optString("resultsPath", ""))
            if (rows.isEmpty()) break
            for (r in rows) {
                val title = str(r, m.opt("title")) ?: continue
                val url = str(r, m.opt("url"))?.takeIf { it.isNotEmpty() } ?: continue
                val link = if (s.isDebrid && json.has("debridLinkTemplate")) fill(json.getString("debridLinkTemplate"), r) ?: url else url
                files += SourceFile(title, link, str(r, m.opt("format")), str(r, m.opt("quality")), num(r, m.opt("size")),
                    s.id, s.name, s.isDebrid, json.has("downloadResolve"))
            }
            val more = pag?.optString("hasMorePath")
            if (!more.isNullOrEmpty() && value(root, more) == false) break
        }
        if (!applyMatching) return files
        var matched = match(files, json, book)
        // Reservsökning (Athenas tillägg): t.ex. på författarens efternamn när titeln inte gav något
        val fb = json.optJSONObject("fallbackRequest")
        if (matched.isEmpty() && fb != null) {
            val root = runCatching { send(fb, s, baseVars(book) + ("PAGE" to "1")) }.getOrNull() ?: JSONObject()
            val more = results(root, response.optString("resultsPath", "")).mapNotNull { r ->
                val title = str(r, m.opt("title")) ?: return@mapNotNull null
                val url = str(r, m.opt("url"))?.takeIf { it.isNotEmpty() } ?: return@mapNotNull null
                SourceFile(title, url, str(r, m.opt("format")), str(r, m.opt("quality")), num(r, m.opt("size")),
                    s.id, s.name, s.isDebrid, json.has("downloadResolve"))
            }
            matched = match(more, json, book)
        }
        return matched
    }

    /** Variablerna till en boksökning; SHORT_TITLE är titeln utan undertitel och utan "The/A/An" först */
    private fun baseVars(book: SourceBook): Map<String, String> {
        val short = book.title.split(Regex("[:;(–\\[]")).first().replace(Regex("^(?i)(the|a|an)\\s+"), "").trim()
        val last = book.author.split(" ").lastOrNull { it.isNotEmpty() } ?: book.author
        return mapOf("TITLE" to book.title, "SHORT_TITLE" to short, "AUTHOR" to book.author, "AUTHOR_LAST" to last,
            "YEAR" to (book.year ?: ""), "SERIES" to (book.seriesName ?: ""), "QUERY" to "${book.title} ${book.author}")
    }

    private fun match(files: List<SourceFile>, json: JSONObject, book: SourceBook): List<SourceFile> {
        val match = json.optJSONObject("matching")
        val field = match?.optString("field", "title") ?: "title"
        val threshold = match?.optDouble("threshold", 0.5) ?: 0.5
        val algorithm = match?.optString("algorithm", "fuzzy") ?: "fuzzy"
        val target = if (field == "author") book.author else (baseVars(book)["SHORT_TITLE"] ?: book.title)
        return files.filter { matches(target, it.title, algorithm, threshold) }
    }

    /** Andra steget (downloadResolve): byter ett id mot den riktiga filadressen */
    suspend fun resolve(f: SourceFile): String {
        if (!f.needsResolve) return f.url
        val s = items.firstOrNull { it.id == f.sourceId } ?: return f.url
        val res = s.json.optJSONObject("downloadResolve") ?: return f.url
        val req = res.optJSONObject("request") ?: return f.url
        val root = send(req, s, mapOf("DOWNLOAD_ID" to f.url))
        if (root is String) return root
        val response = res.optJSONObject("response")
        val mapping = response?.optJSONObject("mapping")
        val row = results(root, response?.optString("resultsPath", "") ?: "").firstOrNull() ?: (root as? JSONObject ?: JSONObject())
        str(row, mapping?.opt("url") ?: "url")?.let { return it }
        for (k in listOf("url", "download", "downloadUrl", "link")) str(row, k)?.let { return it }
        throw SourceException("Källan svarade inte som väntat")
    }

    private suspend fun send(req: JSONObject, s: SourceItem, vars0: Map<String, String>): Any {
        val raw = req.optString("url").takeIf { it.isNotEmpty() } ?: throw SourceException("url")
        val auth = s.auth
        val authType = auth?.optString("type", "none") ?: "none"
        val key = when {
            authType == "none" -> null
            auth?.optBoolean("userProvided") == true -> key(s) ?: throw SourceException("Källan behöver en API-nyckel")
            else -> auth?.optString("key")?.takeIf { it.isNotEmpty() } ?: auth?.optString("value")
        }
        val vars = vars0 + ("USER_API_KEY" to (key ?: ""))
        val url = template(raw, vars, encode = true)
        if (authType != "none" && !url.startsWith("https://")) throw SourceException("Källor med nyckel måste använda https")
        val headers = mutableMapOf("Accept" to "application/json")
        req.optJSONObject("headers")?.let { h -> h.keys().forEach { k -> headers[k] = template(h.getString(k), vars, encode = false) } }
        if (key != null) when (authType) {
            "apiKey" -> headers[auth?.optString("headerName", "X-API-Key") ?: "X-API-Key"] = key
            "bearer" -> headers["Authorization"] = "Bearer $key"
            "basic" -> headers["Authorization"] = "Basic " + android.util.Base64.encodeToString(key.toByteArray(), android.util.Base64.NO_WRAP)
        }
        val body = req.opt("body")?.let { b ->
            headers["Content-Type"] = "application/json"
            template(if (b is String) b else b.toString(), vars.mapValues { JSONObject.quote(it.value).trim('"') }, encode = false)
        }
        // 404 betyder oftast "inga träffar" (som hos LibriVox), inte ett fel
        val bytes = try {
            Net.request(url, req.optString("method", "GET").uppercase(), headers, body, req.optInt("timeout", 30000))
        } catch (e: HttpException) {
            if (e.status == 404) return JSONObject() else throw e
        }
        val text = String(bytes).trim()
        return when {
            text.startsWith("{") -> JSONObject(text)
            text.startsWith("[") -> JSONArray(text)
            else -> text
        }
    }

    private fun template(s: String, vars: Map<String, String>, encode: Boolean): String {
        var out = s
        vars.forEach { (k, v) -> out = out.replace("{$k}", if (encode) URLEncoder.encode(v, "UTF-8").replace("+", "%20") else v) }
        return out.replace(Regex("\\{[A-Z_]+\\}"), "")
    }

    private fun results(root: Any, path: String): List<JSONObject> {
        val node = if (path.isEmpty() || path == ".") root else value(root, path)
        return when (node) {
            is JSONArray -> (0 until node.length()).mapNotNull { node.optJSONObject(it) }
            is JSONObject -> listOf(node)
            else -> emptyList()
        }
    }

    /** Punktnotation: "author_name.0", "volumeInfo.imageLinks.thumbnail" */
    private fun value(root: Any?, path: String): Any? {
        if (path.isEmpty() || path == ".") return root
        if (root is JSONObject && root.has(path)) return root.opt(path)
        var cur: Any? = root
        for (part in path.split(".")) {
            cur = when (cur) {
                is JSONObject -> cur.opt(part)
                is JSONArray -> { val a: JSONArray = cur; part.toIntOrNull()?.let { a.opt(it) } }
                else -> null
            }
            if (cur == null || cur == JSONObject.NULL) return null
        }
        return cur
    }

    /** Mall som "https://covers.openlibrary.org/b/id/{cover_i}-L.jpg"; saknas ett fält blir värdet tomt */
    private fun fill(tpl: String, row: JSONObject): String? {
        var ok = true
        val out = Regex("\\{([^{}]+)\\}").replace(tpl) { m ->
            text(value(row, m.groupValues[1]))?.takeIf { it.isNotEmpty() } ?: run { ok = false; "" }
        }
        return if (ok) out else null
    }

    private fun str(row: JSONObject, spec: Any?): String? {
        val p = spec as? String ?: return null
        if (p.isEmpty()) return null
        return if ("{" in p) fill(p, row) else text(value(row, p))
    }

    private fun strs(row: JSONObject, spec: Any?): List<String> {
        val v = value(row, spec as? String ?: return emptyList()) ?: return emptyList()
        return if (v is JSONArray) (0 until v.length()).mapNotNull { text(v.opt(it)) } else listOfNotNull(text(v))
    }

    private fun num(row: JSONObject, spec: Any?): Double? = when (val v = value(row, spec as? String ?: return null)) {
        is Number -> v.toDouble()
        is String -> v.toDoubleOrNull()
        else -> null
    }

    private fun text(v: Any?): String? = when (v) {
        is String -> v.trim()
        is Number, is Boolean -> v.toString()
        is JSONArray -> (0 until v.length()).firstNotNullOfOrNull { text(v.opt(it)) }
        is JSONObject -> text(v.opt("name") ?: v.opt("value") ?: v.opt("text"))
        else -> null
    }

    private fun fold(s: String) = Normalizer.normalize(s.lowercase(), Normalizer.Form.NFD).replace(Regex("\\p{M}"), "")

    private fun matches(target: String, cand: String, algorithm: String, threshold: Double): Boolean {
        val a = fold(target); val b = fold(cand)
        return when (algorithm) {
            "exact" -> a == b
            "contains" -> a in b || b in a
            else -> {
                fun words(s: String) = s.split(Regex("[^\\p{L}\\p{N}]+")).filter { it.length > 1 }.toSet()
                val wa = words(a); val wb = words(b)
                wa.isEmpty() || wa.intersect(wb).size.toDouble() / wa.size >= threshold
            }
        }
    }

    // ---------- Inbyggda källor ----------

    val builtIns = listOf(
        SourceItem("open-library", "metadata", """
        {"id":"open-library","name":"Open Library","version":"1.0.0","description":"Böcker, omslag och författare från Open Library",
         "capabilities":{"search":true,"discover":true},
         "search":{"request":{"method":"GET","url":"https://openlibrary.org/search.json?q={QUERY}&limit=30&fields=title,author_name,cover_i,first_publish_year,subject"},
           "response":{"type":"json","resultsPath":"docs","mapping":{"title":"title","author":"author_name.0","authors":"author_name",
             "cover":"https://covers.openlibrary.org/b/id/{cover_i}-L.jpg","publishedYear":"first_publish_year","genres":"subject"}}},
         "discover":{"sections":[
           {"id":"classics","title":"Klassiker","request":{"method":"GET","url":"https://openlibrary.org/subjects/classic_literature.json?limit=20"}},
           {"id":"fantasy","title":"Fantasy","request":{"method":"GET","url":"https://openlibrary.org/subjects/fantasy.json?limit=20"}},
           {"id":"mystery","title":"Deckare","request":{"method":"GET","url":"https://openlibrary.org/subjects/mystery_and_detective_stories.json?limit=20"}},
           {"id":"scifi","title":"Science fiction","request":{"method":"GET","url":"https://openlibrary.org/subjects/science_fiction.json?limit=20"}}],
           "response":{"type":"json","resultsPath":"works","mapping":{"title":"title","author":"authors.0.name",
             "cover":"https://covers.openlibrary.org/b/id/{cover_id}-L.jpg","publishedYear":"first_publish_year"}}}}
        """.trimIndent(), builtIn = true),
        SourceItem("librivox", "download", """
        {"id":"librivox","name":"LibriVox","version":"1.0.0","type":"directDownload",
         "description":"Gratis ljudböcker vars upphovsrätt har gått ut, inlästa av frivilliga",
         "request":{"method":"GET","url":"https://librivox.org/api/feed/audiobooks/?title=%5E{SHORT_TITLE}&format=json&limit=20"},
         "fallbackRequest":{"method":"GET","url":"https://librivox.org/api/feed/audiobooks/?author=%5E{AUTHOR_LAST}&format=json&limit=200"},
         "response":{"type":"json","resultsPath":"books","mapping":{"title":"title","url":"url_rss","date":"copyright_year","quality":"totaltime"}},
         "matching":{"field":"title","threshold":0.5,"algorithm":"fuzzy"}}
        """.trimIndent(), builtIn = true),
    )
}

/** TorBox (debrid): skickar magnetlänkar och torrenter dit och ger fasta länkar till ljudfilerna */
object TorBox {
    const val BASE = "https://api.torbox.app/v1/api"
    private val prefs get() = WaveApp.instance.getSharedPreferences("source_keys", android.content.Context.MODE_PRIVATE)
    val key: String? get() = prefs.getString("torbox", null)?.takeIf { it.isNotBlank() }
    fun setKey(k: String?) { prefs.edit().apply { if (k.isNullOrBlank()) remove("torbox") else putString("torbox", k.trim()) }.apply() }

    data class TbFile(val id: Int, val name: String, val size: Double) {
        val shortName get() = name.substringAfterLast("/")
    }

    private val audio = listOf("mp3", "m4a", "m4b", "aac", "ogg", "opus", "flac", "wav")

    fun streamUrl(torrent: Int, file: Int) = "$BASE/torrents/requestdl?token=${key ?: ""}&torrent_id=$torrent&file_id=$file&redirect=true"

    private fun headers() = mapOf("Authorization" to "Bearer ${key ?: ""}")

    private suspend fun get(path: String): JSONObject {
        if (key == null) throw SourceException("Lägg till din TorBox-nyckel under Inställningar → Källor → TorBox")
        val o = JSONObject(String(Net.request(BASE + path, headers = headers())))
        if (!o.optBoolean("success", true)) throw SourceException("TorBox: " + o.optString("detail", o.optString("error")))
        return o
    }

    suspend fun account(): String {
        val d = get("/user/me?settings=false").optJSONObject("data") ?: JSONObject()
        val plans = listOf("Gratis", "Essential", "Pro", "Standard")
        val plan = if (d.has("plan")) plans[d.optInt("plan").coerceIn(0, 3)] else ""
        return listOf(d.optString("email"), plan).filter { it.isNotEmpty() }.joinToString(" · ")
    }

    fun infoHash(link: String): String? {
        val l = link.trim()
        if (Regex("^[A-Fa-f0-9]{40}$").matches(l)) return l.lowercase()
        return Regex("btih:([A-Za-z0-9]{32,40})").find(l)?.groupValues?.get(1)?.lowercase()
    }

    data class Item(val id: Int, val name: String, val size: Double, val ready: Boolean, val progress: Double)

    /** Det som finns i ditt TorBox-konto */
    suspend fun myList(): List<Item> {
        val a = get("/torrents/mylist?bypass_cache=true").optJSONArray("data") ?: JSONArray()
        return (0 until a.length()).mapNotNull { i ->
            val t = a.optJSONObject(i) ?: return@mapNotNull null
            Item(t.optInt("id"), t.optString("name", "#" + t.optInt("id")), t.optDouble("size", 0.0),
                t.optBoolean("download_present") || t.optBoolean("download_finished"), t.optDouble("progress", 0.0))
        }
    }

    /** Lägger till en egen magnetlänk eller hash (finns den redan används den som finns) */
    suspend fun add(link: String, name: String = ""): Int {
        if (key == null) throw SourceException("Lägg till din TorBox-nyckel under Inställningar → Källor → TorBox")
        val hash = infoHash(link)
        if (hash != null) runCatching {
            val list = get("/torrents/mylist?bypass_cache=true").optJSONArray("data")
            if (list != null) for (i in 0 until list.length()) {
                val t = list.getJSONObject(i)
                if (t.optString("hash").lowercase() == hash) return t.getInt("id")
            }
        }
        val l = link.trim()
        return when {
            l.lowercase().startsWith("magnet:") -> create(l, null, name)
            hash != null -> create("magnet:?xt=urn:btih:$hash", null, name)
            else -> throw SourceException("Okänd länktyp")
        }
    }

    /** Lägger till en egen torrentfil */
    suspend fun add(torrentFile: ByteArray, name: String): Int {
        if (key == null) throw SourceException("Lägg till din TorBox-nyckel under Inställningar → Källor → TorBox")
        return create(null, torrentFile, name)
    }

    /** Ljudfilerna i en torrent i kontot (eller en egen länk som läggs till först), när de är klara */
    suspend fun audioFiles(torrentId: Int?, link: String?, name: String): Pair<Int, List<TbFile>> {
        if (key == null) throw SourceException("Lägg till din TorBox-nyckel under Inställningar → Källor → TorBox")
        val tid = torrentId ?: link?.let { add(it, name) } ?: throw SourceException("Okänd länktyp")
        repeat(10) { attempt ->
            val t = get("/torrents/mylist?id=$tid&bypass_cache=true").optJSONObject("data") ?: JSONObject()
            if (t.optBoolean("download_present") || t.optBoolean("download_finished")) {
                val arr = t.optJSONArray("files") ?: JSONArray()
                val files = (0 until arr.length()).mapNotNull { i ->
                    val f = arr.getJSONObject(i)
                    val n = f.optString("name").ifEmpty { f.optString("short_name") }
                    if (n.substringAfterLast(".").lowercase() !in audio) null else TbFile(f.getInt("id"), n, f.optDouble("size", 0.0))
                }.sortedWith(compareBy(java.text.Collator.getInstance()) { it.name })
                if (files.isEmpty()) throw SourceException("Det finns inga ljudfiler i den här torrenten")
                return tid to files
            }
            if (attempt == 9) throw SourceException("TorBox hämtar boken (${(t.optDouble("progress", 0.0) * 100).toInt()} %). Försök igen om en stund.")
            kotlinx.coroutines.delay(3000)
        }
        throw SourceException("TorBox hämtar boken (0 %). Försök igen om en stund.")
    }

    private suspend fun create(magnet: String?, torrentFile: ByteArray?, name: String): Int {
        val boundary = "athena-" + java.util.UUID.randomUUID()
        val out = java.io.ByteArrayOutputStream()
        fun field(k: String, v: String) = out.write("--$boundary\r\nContent-Disposition: form-data; name=\"$k\"\r\n\r\n$v\r\n".toByteArray())
        if (magnet != null) field("magnet", magnet)
        if (torrentFile != null) {
            out.write("--$boundary\r\nContent-Disposition: form-data; name=\"file\"; filename=\"book.torrent\"\r\nContent-Type: application/x-bittorrent\r\n\r\n".toByteArray())
            out.write(torrentFile); out.write("\r\n".toByteArray())
        }
        if (name.isNotEmpty()) field("name", name)
        field("seed", "3"); field("allow_zip", "false")
        out.write("--$boundary--\r\n".toByteArray())
        val o = JSONObject(String(Net.request("$BASE/torrents/createtorrent", "POST",
            headers() + ("Content-Type" to "multipart/form-data; boundary=$boundary"), bodyBytes = out.toByteArray())))
        return o.optJSONObject("data")?.optInt("torrent_id", -1)?.takeIf { it >= 0 }
            ?: throw SourceException("TorBox: " + o.optString("detail", "Kunde inte lägga till länken"))
    }
}
