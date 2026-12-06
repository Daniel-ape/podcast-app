package com.danielape.wave

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import org.xmlpull.v1.XmlPullParser
import org.xmlpull.v1.XmlPullParserFactory
import java.io.ByteArrayInputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Locale

class HttpException(val status: Int, message: String) : Exception(message)

object Net {
    suspend fun request(
        url: String,
        method: String = "GET",
        headers: Map<String, String> = emptyMap(),
        body: String? = null,
        timeoutMs: Int = 20000,
    ): ByteArray = withContext(Dispatchers.IO) {
        var target = url
        var redirects = 0
        while (true) {
            val conn = URL(target).openConnection() as HttpURLConnection
            try {
                conn.requestMethod = method
                conn.connectTimeout = timeoutMs
                conn.readTimeout = timeoutMs
                conn.instanceFollowRedirects = true
                conn.setRequestProperty("User-Agent", "Athena/1.0 (Android; podcast app)")
                headers.forEach { (k, v) -> conn.setRequestProperty(k, v) }
                if (body != null) {
                    conn.doOutput = true
                    conn.outputStream.use { it.write(body.toByteArray()) }
                }
                val status = conn.responseCode
                // HttpURLConnection följer inte http -> https av sig själv
                if (status in 301..308 && redirects < 5) {
                    val loc = conn.getHeaderField("Location")
                    if (loc != null) {
                        target = URL(URL(target), loc).toString()
                        redirects++
                        continue
                    }
                }
                if (status !in 200..299) {
                    val err = conn.errorStream?.use { it.readBytes() }?.toString(Charsets.UTF_8) ?: ""
                    var msg = "HTTP $status"
                    runCatching {
                        val o = JSONObject(err)
                        msg = listOf("error_description", "msg", "message", "error")
                            .firstNotNullOfOrNull { o.optStr(it) } ?: msg
                    }
                    throw HttpException(status, msg)
                }
                return@withContext conn.inputStream.use { it.readBytes() }
            } finally {
                conn.disconnect()
            }
        }
        @Suppress("UNREACHABLE_CODE")
        ByteArray(0)
    }

    suspend fun download(url: String, dest: File) = withContext(Dispatchers.IO) {
        var target = url
        var redirects = 0
        while (true) {
            val conn = URL(target).openConnection() as HttpURLConnection
            try {
                conn.connectTimeout = 30000
                conn.readTimeout = 60000
                conn.setRequestProperty("User-Agent", "Athena/1.0 (Android; podcast app)")
                val status = conn.responseCode
                if (status in 301..308 && redirects < 8) {
                    val loc = conn.getHeaderField("Location")
                    if (loc != null) {
                        target = URL(URL(target), loc).toString()
                        redirects++
                        continue
                    }
                }
                if (status !in 200..299) throw HttpException(status, "HTTP $status")
                val tmp = File(dest.parentFile, dest.name + ".part")
                conn.inputStream.use { input -> tmp.outputStream().use { input.copyTo(it) } }
                if (!tmp.renameTo(dest)) throw Exception("Kunde inte spara filen")
                return@withContext
            } finally {
                conn.disconnect()
            }
        }
    }
}

object FeedParser {
    data class Result(val podcast: Podcast, val episodes: List<Episode>)

    fun normalize(input: String): String {
        var s = input.trim()
        val lower = s.lowercase()
        if (lower.startsWith("feed://")) s = "https://" + s.drop(7)
        else if (lower.startsWith("itpc://") || lower.startsWith("pcast://")) s = "https://" + s.substringAfter("://")
        if (!s.lowercase().startsWith("http")) s = "https://$s"
        return s
    }

    suspend fun fetch(feedUrl: String): Result {
        val data = Net.request(feedUrl, timeoutMs = 30000)
        return withContext(Dispatchers.Default) { parse(feedUrl, data) }
    }

    fun parse(feedUrl: String, data: ByteArray): Result {
        val factory = XmlPullParserFactory.newInstance()
        factory.isNamespaceAware = false
        val p = factory.newPullParser()
        runCatching { p.setFeature("http://xmlpull.org/v1/doc/features.html#relaxed", true) }
        p.setInput(ByteArrayInputStream(data), null)

        var channelTitle = ""
        var channelAuthor = ""
        var channelImage: String? = null
        var channelSummary = ""
        var channelCategory: String? = null
        val episodes = mutableListOf<Episode>()

        var inItem = false
        var inImage = false
        var item = mutableMapOf<String, String>()
        var itemImage: String? = null
        var itemEnclosure: String? = null
        val text = StringBuilder()

        try {
            var ev = p.eventType
            while (ev != XmlPullParser.END_DOCUMENT) {
                when (ev) {
                    XmlPullParser.START_TAG -> {
                        text.setLength(0)
                        val name = p.name
                        when (name) {
                            "item", "entry" -> {
                                inItem = true; item = mutableMapOf(); itemImage = null; itemEnclosure = null
                            }
                            "enclosure" -> if (inItem) {
                                val u = p.getAttributeValue(null, "url")
                                val type = p.getAttributeValue(null, "type") ?: ""
                                if (u != null && (itemEnclosure == null || type.startsWith("audio"))) itemEnclosure = u
                            }
                            "itunes:image" -> p.getAttributeValue(null, "href")?.let {
                                if (inItem) itemImage = it else channelImage = it
                            }
                            "image" -> if (!inItem) inImage = true
                            "itunes:category" -> if (!inItem && channelCategory == null) {
                                channelCategory = p.getAttributeValue(null, "text")
                            }
                        }
                    }
                    XmlPullParser.TEXT, XmlPullParser.CDSECT -> text.append(p.text)
                    XmlPullParser.END_TAG -> {
                        val name = p.name
                        val value = text.toString().trim()
                        if (inItem) {
                            if (name == "item" || name == "entry") {
                                inItem = false
                                val audio = itemEnclosure
                                if (audio != null) {
                                    val guid = item["guid"]?.takeIf { it.isNotEmpty() } ?: audio
                                    val summary = item["description"] ?: item["itunes:summary"] ?: item["content:encoded"]
                                    episodes += Episode(
                                        id = "$feedUrl#$guid",
                                        podcastFeed = feedUrl,
                                        podcastTitle = channelTitle,
                                        title = item["title"] ?: "Avsnitt",
                                        summary = stripHtml(summary),
                                        audioUrl = audio,
                                        pubDate = parseDate(item["pubDate"] ?: item["published"]),
                                        duration = parseDuration(item["itunes:duration"]),
                                        artworkUrl = itemImage,
                                    )
                                }
                            } else if (value.isNotEmpty() && !item.containsKey(name)) {
                                item[name] = value
                            }
                        } else {
                            when (name) {
                                "title" -> if (channelTitle.isEmpty() && !inImage) channelTitle = value
                                "itunes:author" -> if (channelAuthor.isEmpty()) channelAuthor = value
                                "description", "itunes:summary" -> if (channelSummary.isEmpty() && !inImage) channelSummary = value
                                "url" -> if (inImage && channelImage == null && value.isNotEmpty()) channelImage = value
                                "image" -> inImage = false
                            }
                        }
                        text.setLength(0)
                    }
                }
                ev = p.next()
            }
        } catch (e: Exception) {
            if (episodes.isEmpty()) throw e
        }
        if (channelTitle.isEmpty() && episodes.isEmpty()) throw Exception("Inget podcastflöde hittades")

        val title = channelTitle.ifEmpty { "Podcast" }
        val podcast = Podcast(
            feedUrl = feedUrl, title = title, author = channelAuthor, artworkUrl = channelImage,
            summary = stripHtml(channelSummary), category = channelCategory,
        )
        val eps = episodes
            .map { it.copy(podcastTitle = title, artworkUrl = it.artworkUrl ?: channelImage) }
            .distinctBy { it.id }
            .sortedByDescending { it.pubDate ?: 0L }
        return Result(podcast, eps)
    }

    private val formats = listOf(
        "EEE, dd MMM yyyy HH:mm:ss Z", "EEE, d MMM yyyy HH:mm:ss Z",
        "EEE, dd MMM yyyy HH:mm:ss zzz", "EEE, d MMM yyyy HH:mm:ss zzz",
        "EEE, dd MMM yyyy HH:mm Z", "dd MMM yyyy HH:mm:ss Z",
        "yyyy-MM-dd'T'HH:mm:ssXXX", "yyyy-MM-dd'T'HH:mm:ss.SSSXXX",
    )

    fun parseDate(s: String?): Long? {
        val v = s?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        for (f in formats) {
            try {
                val fmt = SimpleDateFormat(f, Locale.US)
                fmt.isLenient = true
                return fmt.parse(v)?.time ?: continue
            } catch (_: Exception) {
            }
        }
        return null
    }

    fun parseDuration(s: String?): Double? {
        val v = s?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        val parts = v.split(":").mapNotNull { it.toDoubleOrNull() }
        if (parts.isEmpty()) return null
        val total = parts.fold(0.0) { acc, x -> acc * 60 + x }
        return if (total > 0) total else null
    }
}

/** Sökning i Apples poddkatalog (bara för admin när poddar läggs till). */
object PodcastApi {
    data class Hit(val title: String, val author: String, val feedUrl: String, val artworkUrl: String?, val genre: String?)

    suspend fun search(term: String): List<Hit> {
        val q = URLEncoder.encode(term, "UTF-8")
        val data = Net.request("https://itunes.apple.com/search?media=podcast&entity=podcast&limit=25&country=se&term=$q")
        val results = JSONObject(String(data)).optJSONArray("results") ?: JSONArray()
        return results.objects().mapNotNull { o ->
            val feed = o.optStr("feedUrl") ?: return@mapNotNull null
            Hit(
                title = o.optStr("collectionName") ?: o.optStr("trackName") ?: "Podcast",
                author = o.optStr("artistName") ?: "",
                feedUrl = feed,
                artworkUrl = o.optStr("artworkUrl600") ?: o.optStr("artworkUrl100"),
                genre = o.optStr("primaryGenreName"),
            )
        }.distinctBy { it.feedUrl }
    }
}
