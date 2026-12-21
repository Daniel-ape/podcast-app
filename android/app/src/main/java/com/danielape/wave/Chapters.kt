package com.danielape.wave

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.URL

/** Ett kapitel inne i ett avsnitt: var det börjar (sekunder) och vad det heter */
data class Chapter(val start: Double, val title: String)

/**
 * Hittar kapitlen i ett avsnitt:
 * 1. från flödets podcast:chapters (en JSON-fil med kapitel, Podcasting 2.0)
 * 2. annars från tidsstämplar i beskrivningen, t.ex. "00:00 Intro 12:34 Nyheterna"
 */
object Chapters {
    private val cache = HashMap<String, List<Chapter>>()

    suspend fun load(e: Episode): List<Chapter> {
        cache[e.id]?.let { return it }
        var list = emptyList<Chapter>()
        e.chaptersUrl?.let { u -> list = withContext(Dispatchers.IO) { runCatching { fromJson(URL(u).readText()) }.getOrDefault(emptyList()) } }
        if (list.size < 2) list = fromDescription(e.summary, e.duration)
        cache[e.id] = list
        return list
    }

    private fun fromJson(text: String): List<Chapter> {
        val arr = JSONObject(text).optJSONArray("chapters") ?: return emptyList()
        return (0 until arr.length()).mapNotNull { i ->
            val c = arr.optJSONObject(i) ?: return@mapNotNull null
            // Kapitel som bara är bilder eller länkar (toc: false) visas inte
            if (c.has("toc") && !c.optBoolean("toc", true)) return@mapNotNull null
            if (!c.has("startTime")) return@mapNotNull null
            Chapter(c.optDouble("startTime", 0.0), c.optString("title", "").trim().ifEmpty { "Kapitel" })
        }.sortedBy { it.start }
    }

    /** Tidsstämplar i beskrivningen. Minst tre i stigande ordning krävs, annars är det troligen inga kapitel. */
    fun fromDescription(text: String?, duration: Double?): List<Chapter> {
        if (text.isNullOrBlank()) return emptyList()
        val re = Regex("""(?<![\d:])\(?\[?((?:\d{1,2}:)?\d{1,2}:\d{2})\]?\)?""")
        val ms = re.findAll(text).toList()
        if (ms.size < 3) return emptyList()
        val out = mutableListOf<Chapter>()
        ms.forEachIndexed { i, m ->
            val secs = m.groupValues[1].split(":").mapNotNull { it.toDoubleOrNull() }.fold(0.0) { a, b -> a * 60 + b }
            val from = m.range.last + 1
            val to = if (i + 1 < ms.size) ms[i + 1].range.first else text.length
            if (to <= from) return@forEachIndexed
            var title = text.substring(from, to).lineSequence().firstOrNull() ?: ""
            title = title.trim(' ', '-', '–', '—', ':', '|', '•', '·', ')', ']', '\t')
            if (title.length > 80) title = title.take(78) + "…"
            if (duration != null && duration > 0 && secs > duration) return@forEachIndexed
            if (out.isNotEmpty() && secs <= out.last().start) return@forEachIndexed
            out += Chapter(secs, title.ifEmpty { "Kapitel ${out.size + 1}" })
        }
        return if (out.size >= 3) out else emptyList()
    }

    /** Kapitlet som spelas vid tiden t */
    fun current(list: List<Chapter>, t: Double): Int? = list.indexOfLast { it.start <= t + 0.5 }.takeIf { it >= 0 }
}

/** Delningslänkar med tidsstämpel: en sida på Athenas webbplats som spelar från rätt ställe och kan öppna appen */
object ShareLinks {
    private const val BASE = "https://daniel-ape.github.io/podcast-app/listen.html"

    fun url(e: Episode, t: Double): String {
        val q = listOfNotNull(
            "f" to e.podcastFeed, "e" to e.id, "t" to maxOf(0, t.toInt()).toString(), "u" to e.audioUrl,
            "ti" to e.title, "p" to e.podcastTitle, e.artworkUrl?.let { "a" to it },
        ).joinToString("&") { (k, v) -> k + "=" + java.net.URLEncoder.encode(v, "UTF-8") }
        return "$BASE?$q"
    }
}
