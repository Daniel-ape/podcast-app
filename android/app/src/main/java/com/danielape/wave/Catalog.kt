package com.danielape.wave

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.URLEncoder

/** Poddkatalogen som admin sköter, plus admin-inloggningen. */
class Catalog(context: Context, private val prefs: Prefs, private val library: Library) {
    enum class State { LOADING, OK, ERROR }

    private val ctx = context.applicationContext
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val cacheFile = File(context.filesDir, "catalog.json")
    private val base = Config.SUPABASE_URL.trim().trimEnd('/')

    val podcasts = mutableStateListOf<Podcast>()
    var state by mutableStateOf(State.LOADING)
        private set
    var isAdmin by mutableStateOf(false)
        private set
    var adminEmail by mutableStateOf("")
        private set

    private data class Session(val access: String, val refresh: String, val expiresAt: Double, val email: String)

    private var session: Session? = null

    init {
        runCatching {
            if (cacheFile.exists()) {
                JSONArray(cacheFile.readText()).objects().forEach { podcasts += Podcast.fromJson(it) }
            }
        }
        state = if (podcasts.isEmpty()) State.LOADING else State.OK
        session = loadSession()
        adminEmail = session?.email ?: ""
    }

    fun contains(feed: String) = podcasts.any { it.feedUrl == feed }

    // MARK: Nätverk

    private suspend fun request(
        path: String, method: String = "GET", body: String? = null,
        token: String? = null, prefer: String? = null,
    ): String {
        val headers = mutableMapOf("apikey" to Config.SUPABASE_KEY, "Content-Type" to "application/json")
        // Nya nycklar (sb_publishable_) skickas bara som apikey; Authorization bara för inloggad admin
        val bearer = token ?: Config.SUPABASE_KEY.takeIf { it.startsWith("eyJ") }
        if (bearer != null) headers["Authorization"] = "Bearer $bearer"
        if (prefer != null) headers["Prefer"] = prefer
        return String(Net.request(base + path, method, headers, body, 15000))
    }

    private fun toPodcast(o: JSONObject) = Podcast(
        feedUrl = o.getString("feed_url"),
        title = o.optString("title", "Podcast"),
        author = o.optStr("author") ?: "",
        artworkUrl = o.optStr("artwork_url"),
        summary = o.optStr("summary"),
        category = o.optStr("category"),
        catalogId = o.optStr("id"),
    )

    // MARK: Katalog

    fun loadAsync() { scope.launch { load() } }

    suspend fun load() {
        try {
            val json = request("/rest/v1/podcasts?select=*&order=sort_order.asc,created_at.desc")
            val list = JSONArray(json).objects().map(::toPodcast)
            podcasts.clear()
            podcasts.addAll(list)
            // Hämta de små omslagen i förväg så listorna visas direkt
            val loader = coil.Coil.imageLoader(ctx)
            list.take(60).mapNotNull { it.artworkUrl }.forEach { u ->
                loader.enqueue(coil.request.ImageRequest.Builder(ctx).data(com.danielape.wave.ui.smallArtworkUrl(u, 220)).size(220).memoryCacheKey("$u#220").build())
            }
            state = State.OK
            saveCache()
            library.syncWithCatalog(list)
        } catch (_: Exception) {
            state = if (podcasts.isEmpty()) State.ERROR else State.OK
        }
    }

    private fun saveCache() {
        val a = JSONArray()
        podcasts.forEach { a.put(it.toJson()) }
        runCatching { cacheFile.writeText(a.toString()) }
    }

    // MARK: Admin

    private fun loadSession(): Session? {
        val raw = prefs.getString("adminSession") ?: return null
        return runCatching {
            val o = JSONObject(raw)
            Session(o.getString("access"), o.getString("refresh"), o.getDouble("expiresAt"), o.optString("email"))
        }.getOrNull()
    }

    private fun storeSession(s: Session?) {
        session = s
        prefs.putString(
            "adminSession",
            s?.let {
                JSONObject().put("access", it.access).put("refresh", it.refresh)
                    .put("expiresAt", it.expiresAt).put("email", it.email).toString()
            },
        )
    }

    private fun parseSession(json: String, email: String): Session {
        val o = JSONObject(json)
        val expiresIn = o.optDouble("expires_in", 3600.0)
        val now = System.currentTimeMillis() / 1000.0
        val expiresAt = if (o.has("expires_at")) o.optDouble("expires_at", now + expiresIn) else now + expiresIn
        val mail = o.optJSONObject("user")?.optStr("email") ?: email
        return Session(o.getString("access_token"), o.getString("refresh_token"), expiresAt, mail)
    }

    private suspend fun validToken(): String? {
        var s = session ?: return null
        if (System.currentTimeMillis() / 1000.0 > s.expiresAt - 60) {
            try {
                val body = JSONObject().put("refresh_token", s.refresh).toString()
                s = parseSession(request("/auth/v1/token?grant_type=refresh_token", "POST", body), s.email)
                storeSession(s)
            } catch (e: HttpException) {
                logout()
                return null
            } catch (e: Exception) {
                return null
            }
        }
        return s.access
    }

    fun checkAdminAsync() { scope.launch { checkAdmin() } }

    suspend fun checkAdmin(): Boolean {
        val token = validToken()
        if (token == null) { isAdmin = false; return false }
        isAdmin = try {
            JSONArray(request("/rest/v1/admins?select=user_id", token = token)).length() > 0
        } catch (e: HttpException) {
            false
        } catch (e: Exception) {
            isAdmin // nätverksfel: behåll läget
        }
        return isAdmin
    }

    /** Returnerar ett felmeddelande, eller null om inloggningen lyckades. */
    suspend fun login(email: String, password: String): String? {
        val body = JSONObject().put("email", email.trim()).put("password", password).toString()
        try {
            val s = parseSession(request("/auth/v1/token?grant_type=password", "POST", body), email.trim())
            storeSession(s)
            adminEmail = s.email
        } catch (e: HttpException) {
            return if (e.status == 400 || e.status == 401) "Fel e-post eller lösenord." else "Kunde inte logga in (${e.message})."
        } catch (e: Exception) {
            return "Kunde inte logga in. Kontrollera internetanslutningen."
        }
        if (!checkAdmin()) {
            logout()
            return "Kontot har inte admin-behörighet."
        }
        return null
    }

    fun logout() {
        val token = session?.access
        if (token != null) scope.launch { runCatching { request("/auth/v1/logout", "POST", token = token) } }
        storeSession(null)
        isAdmin = false
        adminEmail = ""
    }

    suspend fun add(p: Podcast) {
        val token = validToken() ?: throw Exception("Du är inte inloggad som admin.")
        val row = JSONObject()
            .put("feed_url", p.feedUrl).put("title", p.title).put("author", p.author)
            .put("artwork_url", p.artworkUrl ?: JSONObject.NULL)
            .put("category", p.category ?: JSONObject.NULL)
            .put("summary", (p.summary ?: "").take(2000))
        val json = request("/rest/v1/podcasts", "POST", row.toString(), token, "return=representation")
        JSONArray(json).objects().firstOrNull()?.let {
            val np = toPodcast(it)
            podcasts.removeAll { x -> x.feedUrl == np.feedUrl }
            podcasts.add(0, np)
            saveCache()
        }
    }

    data class OpmlResult(val total: Int, val added: Int, val existed: Int, val failed: List<String>)

    /** Admin: lägger till alla poddar i en OPML-fil i katalogen. Hämtar fyra flöden åt gången. */
    suspend fun importOpml(data: ByteArray, progress: (Int, Int) -> Unit): OpmlResult {
        validToken() ?: throw Exception("Du är inte inloggad som admin.")
        val seen = HashSet<String>()
        val found = Opml.parse(data)
            .map { it.first to FeedParser.normalize(it.second) }
            .filter { seen.add(it.second.lowercase()) }
        val todo = found.filter { !contains(it.second) }
        var existed = found.size - todo.size
        var added = 0
        val failed = mutableListOf<String>()
        var done = 0
        progress(0, todo.size)
        for (chunk in todo.chunked(4)) {
            val fetched = kotlinx.coroutines.coroutineScope {
                chunk.map { (title, feed) ->
                    async { title to runCatching { FeedParser.fetch(feed).podcast }.getOrNull() }
                }.map { it.await() }
            }
            for ((title, pod) in fetched) {
                if (pod == null) {
                    failed += title
                } else {
                    try {
                        if (!contains(pod.feedUrl)) add(pod)
                        added++
                    } catch (e: Exception) {
                        if ((e.message ?: "").contains("duplicate")) existed++ else failed += title
                    }
                }
                done++
                progress(done, todo.size)
            }
        }
        return OpmlResult(found.size, added, existed, failed)
    }

    suspend fun remove(p: Podcast) {
        val token = validToken() ?: throw Exception("Du är inte inloggad som admin.")
        val id = p.catalogId ?: podcasts.firstOrNull { it.feedUrl == p.feedUrl }?.catalogId
            ?: throw Exception("Podden finns inte i katalogen.")
        request("/rest/v1/podcasts?id=eq." + URLEncoder.encode(id, "UTF-8"), "DELETE", token = token)
        podcasts.removeAll { it.feedUrl == p.feedUrl }
        saveCache()
        library.syncWithCatalog(podcasts.toList())
    }

    /** Admin: tar bort många poddar på en gång (50 per anrop till servern) */
    suspend fun removeMany(ps: List<Podcast>) {
        val token = validToken() ?: throw Exception("Du är inte inloggad som admin.")
        val ids = ps.mapNotNull { p -> p.catalogId ?: podcasts.firstOrNull { it.feedUrl == p.feedUrl }?.catalogId }
        for (chunk in ids.chunked(50)) {
            val list = chunk.joinToString(",") { "\"$it\"" }
            request("/rest/v1/podcasts?id=in." + URLEncoder.encode("($list)", "UTF-8"), "DELETE", token = token)
            val gone = chunk.toSet()
            podcasts.removeAll { it.catalogId in gone }
        }
        val feeds = ps.map { it.feedUrl }.toSet()
        podcasts.removeAll { it.feedUrl in feeds }
        saveCache()
        library.syncWithCatalog(podcasts.toList())
    }
}
