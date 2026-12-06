package com.danielape.wave.ui

import androidx.compose.material.icons.rounded.SentimentSatisfied
import androidx.compose.material.icons.rounded.Newspaper
import androidx.compose.material.icons.rounded.SportsSoccer
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.Group
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Memory
import androidx.compose.material.icons.rounded.AttachMoney
import androidx.compose.material.icons.rounded.TheaterComedy
import androidx.compose.material.icons.rounded.School
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Science
import androidx.compose.material.icons.rounded.WbSunny
import androidx.compose.material.icons.rounded.FamilyRestroom
import androidx.compose.material.icons.rounded.Movie
import androidx.compose.material.icons.rounded.MenuBook
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Catalog
import com.danielape.wave.Categories
import com.danielape.wave.Podcast
import com.danielape.wave.WaveApp

/** Sökfält som på iPhone: grå ruta med förstoringsglas */
@Composable
fun SearchField(value: String, placeholder: String, modifier: Modifier = Modifier, height: Int = 46, onChange: (String) -> Unit) {
    Row(
        modifier.fillMaxWidth().height(height.dp).clip(RoundedCornerShape(12.dp)).background(W.card2).padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Rounded.Search, null, tint = W.secondary, modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(8.dp))
        Box(Modifier.weight(1f)) {
            if (value.isEmpty()) Text(placeholder, color = W.secondary, fontSize = 16.sp)
            BasicTextField(
                value = value, onValueChange = onChange, singleLine = true,
                textStyle = TextStyle(color = Color.White, fontSize = 16.sp),
                cursorBrush = SolidColor(W.accent),
                modifier = Modifier.fillMaxWidth(),
            )
        }
        if (value.isNotEmpty()) {
            Icon(Icons.Rounded.Cancel, "Rensa", tint = W.secondary, modifier = Modifier.size(20.dp).clickable { onChange("") })
        }
    }
}

/** Följ-knapp som på poddsidan i iPhone-appen: kontur när man inte följer, vit när man följer */
@Composable
fun FollowButton(p: Podcast) {
    val lib = WaveApp.library
    val following = lib.isSubscribed(p.feedUrl)
    Row(
        Modifier.height(44.dp).clip(CircleShape)
            .then(
                if (following) Modifier.background(Color.White)
                else Modifier.border(1.5.dp, Color.White.copy(alpha = 0.5f), CircleShape),
            )
            .pressable(haptic = true) {
                lib.toggleSubscription(p)
                if (!following) WaveApp.toast("Du följer ${p.title}")
            }
            .padding(horizontal = 18.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (following) Icons.Rounded.Check else Icons.Rounded.Add, null,
            tint = if (following) W.bg else Color.White, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(6.dp))
        Text(if (following) "Följer" else "Följ", fontWeight = FontWeight.Bold, fontSize = 15.sp,
            color = if (following) W.bg else Color.White)
    }
}

@Composable
fun ExploreScreen() {
    val catalog = WaveApp.catalog
    val lib = WaveApp.library
    var query by rememberSaveable { mutableStateOf("") }
    var category by rememberSaveable { mutableStateOf<String?>(null) }

    // Hämta katalogen på nytt varje gång Utforska öppnas
    androidx.compose.runtime.LaunchedEffect(Unit) { catalog.load() }
    val all = catalog.podcasts.toList()
    val categories = all.mapNotNull { Categories.name(it.category) }.distinct()
    val q = query.trim().lowercase()

    LazyColumn(Modifier.fillMaxSize().screenBackground().statusBarsPadding(), contentPadding = PaddingValues(bottom = 24.dp)) {
        item {
            ScreenHeader("Utforska") {
                if (catalog.isAdmin) SmallCircleIcon(Icons.Rounded.VerifiedUser, "Adminpanel", size = 36) { Nav.push(Route.Admin) }
            }
        }
        item { SearchField(query, "Sök bland poddarna", Modifier.padding(start = 16.dp, end = 16.dp, top = 12.dp)) { query = it } }

        when {
            all.isEmpty() && catalog.state == Catalog.State.LOADING -> item {
                Box(Modifier.fillMaxWidth().padding(48.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = W.accent) }
            }
            all.isEmpty() && catalog.state == Catalog.State.ERROR -> item {
                EmptyState(Icons.Rounded.WifiOff, "Kunde inte hämta poddarna", "Kontrollera internetanslutningen och försök igen.") {
                    AccentButton("Försök igen") { catalog.loadAsync() }
                }
            }
            all.isEmpty() -> item {
                EmptyState(Icons.Rounded.Explore, "Inga poddar än",
                    if (catalog.isAdmin) "Lägg till den första i adminpanelen." else "Nya poddar dyker upp här snart.")
            }
            q.isNotEmpty() -> {
                val hits = all.filter {
                    it.title.lowercase().contains(q) || it.author.lowercase().contains(q) ||
                        (Categories.name(it.category) ?: "").lowercase().contains(q)
                }
                if (hits.isEmpty()) item { EmptyState(Icons.Rounded.Search, "Inga träffar", "Inga poddar matchar sökningen.") }
                item { Spacer(Modifier.height(8.dp)) }
                items(hits, key = { "s" + it.feedUrl }) { CatalogRow(it) }
            }
            else -> {
                if (categories.size > 1) {
                    item {
                        LazyRow(contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            item { Pill("Alla", category == null) { category = null } }
                            items(categories) { c -> Pill(c, category == c) { category = c } }
                        }
                    }
                }
                if (category == null) {
                    item { SectionHeader("Nytt i Athena") }
                    item {
                        LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            items(all.take(10), key = { "n" + it.feedUrl }) { p ->
                                PodcastTile(p, badge = if (lib.isSubscribed(p.feedUrl)) "Följer" else null) { Nav.push(Route.Pod(p)) }
                            }
                        }
                    }
                }
                if (category == null && categories.size > 1) {
                    item { SectionHeader("Kategorier") }
                    items(categories.chunked(2), key = { "c" + it.joinToString() }) { pair ->
                        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 5.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            pair.forEach { c ->
                                CategoryCard(c, all.filter { Categories.name(it.category) == c }, Modifier.weight(1f)) { category = c }
                            }
                            if (pair.size == 1) Spacer(Modifier.weight(1f))
                        }
                    }
                }
                val list = category?.let { c -> all.filter { Categories.name(it.category) == c } } ?: all
                item {
                    Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 24.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(category ?: "Alla poddar", fontSize = 20.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                        Text("${list.size} st", fontSize = 13.sp, color = W.secondary)
                    }
                }
                items(list, key = { it.feedUrl }) { CatalogRow(it) }
            }
        }
    }
}

@Composable
fun CatalogRow(p: Podcast) {
    val lib = WaveApp.library
    Row(
        Modifier.fillMaxWidth().clickable { Nav.push(Route.Pod(p)) }.padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Artwork(p.artworkUrl, 64.dp, 10.dp)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(p.title, fontWeight = FontWeight.Bold, fontSize = 17.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            val sub = listOfNotNull(p.author.takeIf { it.isNotBlank() }, Categories.name(p.category)).joinToString(" · ")
            if (sub.isNotEmpty()) Text(sub, color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (lib.isSubscribed(p.feedUrl)) {
            Box(Modifier.size(28.dp).clip(CircleShape).background(W.accent.copy(alpha = 0.16f)), contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Check, "Följer", tint = W.accent, modifier = Modifier.size(16.dp))
            }
        } else {
            Icon(Icons.Rounded.ChevronRight, null, tint = Color.White.copy(alpha = 0.3f))
        }
    }
}

@Composable
fun SmallCircleIcon(icon: ImageVector, desc: String, tint: Color = Color.White, size: Int = 40, background: Color = W.card2, onClick: () -> Unit) {
    Box(
        Modifier.size(size.dp).clip(CircleShape).background(background).pressable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, desc, tint = tint, modifier = Modifier.size((size * 0.52f).dp))
    }
}

@Composable
fun BackBar(title: String = "", actions: @Composable () -> Unit = {}) {
    Row(
        Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        SmallCircleIcon(Icons.AutoMirrored.Rounded.ArrowBack, "Tillbaka", background = Color.Black.copy(alpha = 0.35f)) { Nav.pop() }
        Spacer(Modifier.width(12.dp))
        Text(title, fontWeight = FontWeight.Bold, fontSize = 17.sp, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
        actions()
    }
}

/** Kategorikort i Utforska: lugn marinblå yta, guldikon och några omslag (som på iPhone) */
@Composable
fun CategoryCard(name: String, pods: List<Podcast>, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val shape = androidx.compose.foundation.shape.RoundedCornerShape(16.dp)
    Column(
        modifier.height(104.dp).clip(shape).background(W.card)
            .border(1.dp, Color.White.copy(alpha = 0.06f), shape)
            .pressable(onClick = onClick).padding(12.dp),
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
            Box(
                Modifier.size(34.dp).clip(androidx.compose.foundation.shape.RoundedCornerShape(10.dp)).background(W.accent.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center,
            ) { Icon(categoryIcon(name), null, tint = W.accent, modifier = Modifier.size(18.dp)) }
            Spacer(Modifier.weight(1f))
            Row(horizontalArrangement = Arrangement.spacedBy((-10).dp)) {
                pods.take(3).forEach { p ->
                    Box(Modifier.clip(androidx.compose.foundation.shape.RoundedCornerShape(8.dp)).background(W.card).padding(2.dp)) {
                        Artwork(p.artworkUrl, 28.dp, 6.dp)
                    }
                }
            }
        }
        Spacer(Modifier.weight(1f))
        Text(name, fontWeight = FontWeight.SemiBold, fontSize = 17.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(if (pods.size == 1) "1 podd" else "${pods.size} poddar", color = W.secondary, fontSize = 12.sp)
    }
}

private fun categoryIcon(name: String): ImageVector = when (name) {
    "True crime" -> Icons.Rounded.Search
    "Humor" -> Icons.Rounded.SentimentSatisfied
    "Nyheter" -> Icons.Rounded.Newspaper
    "Sport" -> Icons.Rounded.SportsSoccer
    "Historia", "Politik" -> Icons.Rounded.AccountBalance
    "Samhälle" -> Icons.Rounded.Group
    "Hälsa" -> Icons.Rounded.FavoriteBorder
    "Teknik" -> Icons.Rounded.Memory
    "Ekonomi" -> Icons.Rounded.AttachMoney
    "Kultur" -> Icons.Rounded.TheaterComedy
    "Lärande" -> Icons.Rounded.School
    "Musik" -> Icons.Rounded.MusicNote
    "Vetenskap" -> Icons.Rounded.Science
    "Fritid" -> Icons.Rounded.WbSunny
    "Familj" -> Icons.Rounded.FamilyRestroom
    "TV och film" -> Icons.Rounded.Movie
    "Fiktion" -> Icons.Rounded.MenuBook
    else -> Icons.Rounded.GraphicEq
}
