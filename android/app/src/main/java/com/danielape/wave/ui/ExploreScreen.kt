package com.danielape.wave.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CloudOff
import androidx.compose.material.icons.rounded.Podcasts
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.danielape.wave.Catalog
import com.danielape.wave.Categories
import com.danielape.wave.Podcast
import com.danielape.wave.WaveApp

@Composable
fun SearchField(value: String, placeholder: String, modifier: Modifier = Modifier, onChange: (String) -> Unit) {
    TextField(
        value = value,
        onValueChange = onChange,
        placeholder = { Text(placeholder, color = W.secondary) },
        leadingIcon = { Icon(Icons.Rounded.Search, null, tint = W.secondary) },
        trailingIcon = if (value.isNotEmpty()) {
            { Icon(Icons.Rounded.Close, "Rensa", tint = W.secondary, modifier = Modifier.clickable { onChange("") }) }
        } else null,
        singleLine = true,
        shape = RoundedCornerShape(14.dp),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = W.card2, unfocusedContainerColor = W.card2,
            focusedIndicatorColor = Color.Transparent, unfocusedIndicatorColor = Color.Transparent,
            cursorColor = W.accent,
        ),
        modifier = modifier.fillMaxWidth(),
    )
}

@Composable
fun FollowButton(p: Podcast, compact: Boolean = false) {
    val lib = WaveApp.library
    val following = lib.isSubscribed(p.feedUrl)
    Row(
        Modifier
            .clip(RoundedCornerShape(50))
            .background(if (following) W.card2 else W.accent)
            .pressable(haptic = true) {
                lib.toggleSubscription(p)
                if (!following) WaveApp.toast("Du följer ${p.title}")
            }
            .padding(horizontal = if (compact) 12.dp else 18.dp, vertical = if (compact) 7.dp else 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (following) Icons.Rounded.Check else Icons.Rounded.Add, null, tint = if (following) Color.White else W.onAccent, modifier = Modifier.size(16.dp))
        Spacer(Modifier.width(4.dp))
        Text(if (following) "Följer" else "Följ", fontWeight = FontWeight.Bold, fontSize = 13.sp, color = if (following) Color.White else W.onAccent)
    }
}

@Composable
fun ExploreScreen() {
    val catalog = WaveApp.catalog
    var query by rememberSaveable { mutableStateOf("") }
    var category by rememberSaveable { mutableStateOf<String?>(null) }

    val all = catalog.podcasts.toList()
    val categories = all.mapNotNull { Categories.name(it.category) }.distinct().sorted()
    val list = all.filter { p ->
        (category == null || Categories.name(p.category) == category) &&
            (query.isBlank() || p.title.contains(query.trim(), true) || p.author.contains(query.trim(), true))
    }

    LazyColumn(Modifier.fillMaxSize().statusBarsPadding(), contentPadding = PaddingValues(bottom = 24.dp)) {
        item { ScreenHeader("Utforska") { ProfileAvatar { Nav.push(Route.Settings) } } }
        item {
            SearchField(query, "Sök bland poddarna", Modifier.padding(horizontal = 20.dp, vertical = 4.dp)) { query = it }
        }
        if (categories.size > 1) {
            item {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    item { Pill("Alla", category == null) { category = null } }
                    items(categories) { c -> Pill(c, category == c) { category = if (category == c) null else c } }
                }
            }
        }
        when {
            all.isEmpty() && catalog.state == Catalog.State.LOADING -> item {
                Box(Modifier.fillMaxWidth().padding(48.dp), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(color = W.accent)
                }
            }
            all.isEmpty() && catalog.state == Catalog.State.ERROR -> item {
                EmptyState(Icons.Rounded.CloudOff, "Kunde inte hämta poddarna", "Kontrollera internetanslutningen och försök igen.") {
                    AccentButton("Försök igen") { catalog.loadAsync() }
                }
            }
            all.isEmpty() -> item {
                EmptyState(Icons.Rounded.Podcasts, "Inga poddar än", "Poddarna dyker upp här när de har lagts till.")
            }
            list.isEmpty() -> item {
                Text("Inga träffar.", color = W.secondary, modifier = Modifier.padding(20.dp))
            }
            else -> {
                item {
                    Text(
                        "${list.size} ${if (list.size == 1) "podd" else "poddar"}", color = W.secondary, fontSize = 13.sp,
                        modifier = Modifier.padding(start = 20.dp, top = 8.dp, bottom = 4.dp),
                    )
                }
                items(list, key = { it.feedUrl }) { p -> CatalogRow(p) }
            }
        }
    }
}

@Composable
fun CatalogRow(p: Podcast) {
    Row(
        Modifier
            .fillMaxWidth()
            .clickable { Nav.push(Route.Pod(p)) }
            .padding(horizontal = 20.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Artwork(p.artworkUrl, 64.dp, 12.dp)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(p.title, fontWeight = FontWeight.Bold, fontSize = 15.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            val sub = listOfNotNull(p.author.takeIf { it.isNotBlank() }, Categories.name(p.category)).joinToString(" · ")
            if (sub.isNotEmpty()) {
                Text(sub, color = W.secondary, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        Spacer(Modifier.width(8.dp))
        FollowButton(p, compact = true)
    }
}

@Composable
fun SmallCircleIcon(icon: androidx.compose.ui.graphics.vector.ImageVector, desc: String, tint: Color = Color.White, onClick: () -> Unit) {
    Box(
        Modifier.size(40.dp).clip(CircleShape).background(W.card2).pressable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, desc, tint = tint, modifier = Modifier.size(22.dp))
    }
}

@Composable
fun BackBar(title: String = "", actions: @Composable () -> Unit = {}) {
    Row(
        Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        SmallCircleIcon(Icons.AutoMirrored.Rounded.ArrowBack, "Tillbaka") { Nav.pop() }
        Spacer(Modifier.width(12.dp))
        Text(title, fontWeight = FontWeight.ExtraBold, fontSize = 18.sp, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
        actions()
    }
}
