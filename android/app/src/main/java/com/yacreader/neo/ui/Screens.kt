package com.yacreader.neo.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Folder
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yacreader.neo.model.CollectionEntity
import com.yacreader.neo.model.ComicEntity
import com.yacreader.neo.model.FilterOption
import com.yacreader.neo.model.FitMode
import com.yacreader.neo.model.ReadingMode
import com.yacreader.neo.model.SortOption
import com.yacreader.neo.model.ThemePreference
import com.yacreader.neo.theme.LocalNeoPalette
import com.yacreader.neo.theme.NeoBadge
import com.yacreader.neo.theme.NeoBrutalButton
import com.yacreader.neo.theme.NeoBrutalCard

@Composable
fun HomeDashboardScreen(
    vm: MainViewModel,
    onOpenComic: (ComicEntity) -> Unit,
    onImportFiles: () -> Unit,
    onImportFolder: () -> Unit,
    onEditMetadata: (ComicEntity) -> Unit,
    onRequestDeleteFile: (ComicEntity) -> Unit
) {
    val palette = LocalNeoPalette.current
    val comics by vm.comics.collectAsState()
    val collections by vm.collections.collectAsState()
    val continueReading = remember(comics) {
        comics.filter { it.hasBeenOpened && !it.isRead }.sortedByDescending { it.lastOpenedAt }
    }
    val recentlyAdded = remember(comics) { comics.sortedByDescending { it.addedAt } }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(palette.background),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp)
    ) {
        item {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                StatTile("TOTAL", "${comics.size}", palette.primary, Modifier.weight(1f))
                StatTile("READING", "${continueReading.size}", palette.blue, Modifier.weight(1f))
                StatTile("READ", "${comics.count { it.isRead }}", palette.accent, Modifier.weight(1f))
                StatTile("FAVS", "${comics.count { it.isFavorite }}", palette.secondary, Modifier.weight(1f))
            }
        }

        if (comics.isEmpty()) {
            item {
                NeoBrutalCard(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier.padding(24.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text("NO COMICS YET", fontWeight = FontWeight.Black, fontSize = 18.sp, color = palette.text)
                        Text(
                            "Import CBZ, CBR, CB7, CBT, PDF, or scan a comic folder to get started.",
                            color = palette.mutedText,
                            fontSize = 13.sp
                        )
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            NeoBrutalButton("IMPORT FILES", onClick = onImportFiles, fill = palette.primary)
                            NeoBrutalButton("SCAN FOLDER", onClick = onImportFolder, fill = palette.blue)
                        }
                    }
                }
            }
        }

        if (continueReading.isNotEmpty()) {
            item {
                Text("CONTINUE READING", fontWeight = FontWeight.Black, fontSize = 16.sp, color = palette.text)
            }
            item {
                LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    items(continueReading.take(10), key = { it.id }) { comic ->
                        ComicGridCard(
                            comic = comic,
                            collections = collections,
                            onOpen = { onOpenComic(comic) },
                            onToggleFavorite = { vm.toggleFavorite(comic) },
                            onToggleRead = { vm.toggleRead(comic) },
                            onAddToCollection = { vm.addToCollection(comic.id, it) },
                            onEditMetadata = { onEditMetadata(comic) },
                            onRemove = { vm.removeComic(comic) },
                            onDeleteFile = { onRequestDeleteFile(comic) },
                            modifier = Modifier.width(165.dp)
                        )
                    }
                }
            }
        }

        if (recentlyAdded.isNotEmpty()) {
            item {
                Text("RECENTLY ADDED", fontWeight = FontWeight.Black, fontSize = 16.sp, color = palette.text)
            }
            items(recentlyAdded.chunked(2)) { rowItems ->
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    rowItems.forEach { comic ->
                        ComicGridCard(
                            comic = comic,
                            collections = collections,
                            onOpen = { onOpenComic(comic) },
                            onToggleFavorite = { vm.toggleFavorite(comic) },
                            onToggleRead = { vm.toggleRead(comic) },
                            onAddToCollection = { vm.addToCollection(comic.id, it) },
                            onEditMetadata = { onEditMetadata(comic) },
                            onRemove = { vm.removeComic(comic) },
                            onDeleteFile = { onRequestDeleteFile(comic) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                    if (rowItems.size == 1) Spacer(Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
private fun StatTile(label: String, value: String, color: Color, modifier: Modifier = Modifier) {
    NeoBrutalCard(modifier = modifier, fill = color, shadowOffset = 3.dp) {
        Column(modifier = Modifier.padding(10.dp)) {
            Text(label, fontSize = 9.sp, fontWeight = FontWeight.Black, color = Color(0xFF171717))
            Text(value, fontSize = 20.sp, fontWeight = FontWeight.Black, color = Color(0xFF171717))
        }
    }
}

@Composable
fun LibraryScreen(
    vm: MainViewModel,
    onOpenComic: (ComicEntity) -> Unit,
    onEditMetadata: (ComicEntity) -> Unit,
    onRequestDeleteFile: (ComicEntity) -> Unit
) {
    val palette = LocalNeoPalette.current
    val comics by vm.filteredComics.collectAsState()
    val collections by vm.collections.collectAsState()
    val search by vm.searchQuery.collectAsState()
    val filter by vm.filterOption.collectAsState()
    val sort by vm.sortOption.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(palette.background)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(palette.surfaceAlt)
                .border(2.dp, palette.border)
                .padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            OutlinedTextField(
                value = search,
                onValueChange = { vm.searchQuery.value = it },
                placeholder = { Text("Search title, series, writer...") },
                leadingIcon = { Icon(Icons.Default.Search, contentDescription = null) },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                FilterOption.entries.forEach { opt ->
                    FilterChip(
                        selected = filter == opt,
                        onClick = { vm.filterOption.value = opt },
                        label = { Text(opt.displayName, fontWeight = FontWeight.Bold) }
                    )
                }
            }
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                SortOption.entries.forEach { opt ->
                    FilterChip(
                        selected = sort == opt,
                        onClick = { vm.sortOption.value = opt },
                        label = { Text(opt.displayName, fontSize = 11.sp) }
                    )
                }
            }
        }

        LazyVerticalGrid(
            columns = GridCells.Adaptive(minSize = 155.dp),
            contentPadding = PaddingValues(14.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier.fillMaxSize()
        ) {
            items(comics, key = { it.id }) { comic ->
                ComicGridCard(
                    comic = comic,
                    collections = collections,
                    onOpen = { onOpenComic(comic) },
                    onToggleFavorite = { vm.toggleFavorite(comic) },
                    onToggleRead = { vm.toggleRead(comic) },
                    onAddToCollection = { vm.addToCollection(comic.id, it) },
                    onEditMetadata = { onEditMetadata(comic) },
                    onRemove = { vm.removeComic(comic) },
                    onDeleteFile = { onRequestDeleteFile(comic) }
                )
            }
        }
    }
}

@Composable
fun CollectionsScreen(
    vm: MainViewModel,
    onOpenComic: (ComicEntity) -> Unit
) {
    val palette = LocalNeoPalette.current
    val collections by vm.collections.collectAsState()
    var newName by remember { mutableStateOf("") }
    var selectedCollection by remember { mutableStateOf<CollectionEntity?>(null) }
    var collectionComics by remember { mutableStateOf<List<ComicEntity>>(emptyList()) }

    LaunchedEffect(selectedCollection) {
        collectionComics = selectedCollection?.let { vm.getComicsInCollection(it.id) } ?: emptyList()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(palette.background)
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(
                value = newName,
                onValueChange = { newName = it },
                placeholder = { Text("New collection name") },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            NeoBrutalButton("CREATE", onClick = {
                vm.createCollection(newName)
                newName = ""
            })
        }

        if (selectedCollection == null) {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                items(collections, key = { it.id }) { col ->
                    NeoBrutalCard(modifier = Modifier.fillMaxWidth().clickable { selectedCollection = col }) {
                        Row(
                            modifier = Modifier.padding(14.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Default.Folder, contentDescription = null, tint = palette.text)
                            Spacer(Modifier.width(10.dp))
                            Text(col.name, fontWeight = FontWeight.Black, color = palette.text, modifier = Modifier.weight(1f))
                            IconButton(onClick = { vm.deleteCollection(col.id) }) {
                                Icon(Icons.Default.Delete, contentDescription = "Delete", tint = palette.secondary)
                            }
                        }
                    }
                }
            }
        } else {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                NeoBrutalButton("BACK", fill = palette.card, onClick = { selectedCollection = null }, compact = true)
                Text(selectedCollection?.name.orEmpty(), fontWeight = FontWeight.Black, fontSize = 18.sp, color = palette.text)
            }
            LazyVerticalGrid(
                columns = GridCells.Adaptive(minSize = 155.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                items(collectionComics, key = { it.id }) { comic ->
                    ComicGridCard(
                        comic = comic,
                        collections = collections,
                        onOpen = { onOpenComic(comic) },
                        onToggleFavorite = { vm.toggleFavorite(comic) },
                        onToggleRead = { vm.toggleRead(comic) },
                        onAddToCollection = { vm.addToCollection(comic.id, it) },
                        onEditMetadata = {},
                        onRemove = { vm.removeComic(comic) },
                        onDeleteFile = { vm.deleteComicFile(comic) }
                    )
                }
            }
        }
    }
}

@Composable
fun ServerScreen(
    vm: MainViewModel,
    onStreamRemoteComic: (String, String, String) -> Unit
) {
    val palette = LocalNeoPalette.current
    val url by vm.serverUrl.collectAsState()
    val status by vm.serverStatus.collectAsState()
    val libs by vm.remoteLibraries.collectAsState()
    val selectedLib by vm.selectedRemoteLibrary.collectAsState()
    val items by vm.remoteItems.collectAsState()
    val stack by vm.remoteFolderStack.collectAsState()
    var inputUrl by remember(url) { mutableStateOf(url) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(palette.background)
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Text("YACREADERLIBRARY SERVER", fontWeight = FontWeight.Black, fontSize = 18.sp, color = palette.text)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(
                value = inputUrl,
                onValueChange = { inputUrl = it },
                placeholder = { Text("http://192.168.1.10:8080") },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            NeoBrutalButton("CONNECT", onClick = { vm.connectServer(inputUrl) })
        }
        if (status.isNotBlank()) {
            NeoBadge(status, palette.accent)
        }
        if (stack.size > 1) {
            NeoBrutalButton("BACK FOLDER", fill = palette.card, onClick = { vm.navigateRemoteBack() }, compact = true)
        }
        LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            items(items, key = { "${it.isFolder}_${it.id}" }) { item ->
                NeoBrutalCard(modifier = Modifier.fillMaxWidth()) {
                    Row(
                        modifier = Modifier.padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(item.name, fontWeight = FontWeight.Bold, color = palette.text)
                            if (!item.isFolder) {
                                Text("${item.numPages} pages", fontSize = 11.sp, color = palette.mutedText)
                            }
                        }
                        if (item.isFolder) {
                            NeoBrutalButton("OPEN", fill = palette.accent, onClick = { vm.openRemoteFolder(item.id) }, compact = true)
                        } else if (selectedLib != null) {
                            NeoBrutalButton("STREAM", fill = palette.primary, onClick = {
                                onStreamRemoteComic(url, selectedLib!!.id, item.id)
                            }, compact = true)
                            NeoBrutalButton("SAVE", fill = palette.blue, onClick = { vm.downloadRemoteComic(item) }, compact = true)
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun SettingsScreen(vm: MainViewModel) {
    val palette = LocalNeoPalette.current
    val theme by vm.themePreference.collectAsState()
    val readingMode by vm.defaultReadingMode.collectAsState()
    val fitMode by vm.defaultFitMode.collectAsState()
    val enlarge by vm.enlargeSmallImages.collectAsState()
    val foldShadow by vm.showBookFoldShadow.collectAsState()
    val coverSP by vm.coverIsSinglePage.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(palette.background)
            .verticalScroll(rememberScrollState())
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Text("SETTINGS", fontWeight = FontWeight.Black, fontSize = 22.sp, color = palette.text)

        NeoBrutalCard(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("THEME", fontWeight = FontWeight.Black, color = palette.text)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ThemePreference.entries.forEach { t ->
                        FilterChip(selected = theme == t, onClick = { vm.setTheme(t) }, label = { Text(t.displayName) })
                    }
                }
            }
        }

        NeoBrutalCard(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("READING ENGINE", fontWeight = FontWeight.Black, color = palette.text)
                Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    ReadingMode.entries.forEach { m ->
                        FilterChip(selected = readingMode == m, onClick = { vm.setDefaultReadingMode(m) }, label = { Text(m.displayName) })
                    }
                }
                Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    FitMode.entries.forEach { f ->
                        FilterChip(selected = fitMode == f, onClick = { vm.setDefaultFitMode(f) }, label = { Text(f.displayName) })
                    }
                }
                SettingToggle("Enlarge small images", enlarge) { vm.setEnlarge(it) }
                SettingToggle("Book fold shadow in double-page mode", foldShadow) { vm.setFoldShadow(it) }
                SettingToggle("Cover as single page in double-page", coverSP) { vm.setCoverSP(it) }
            }
        }

        NeoBrutalCard(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("FORMATS & ATTRIBUTION", fontWeight = FontWeight.Black, color = palette.text)
                Text(
                    "Supported: CBZ, ZIP, CBR (RAR4), CB7, 7Z, CBT, TAR, PDF, EPUB (images), Image Folders, JPG/JPEG, PNG, WebP, GIF, BMP.",
                    fontSize = 12.sp,
                    color = palette.mutedText
                )
                Text(
                    "Inspired by and functionally based on YACReader (GPL v3) by Luis Ángel San Martín Rodríguez.",
                    fontSize = 12.sp,
                    color = palette.mutedText
                )
            }
        }
    }
}

@Composable
private fun SettingToggle(label: String, checked: Boolean, onCheckedChange: (Boolean) -> Unit) {
    val palette = LocalNeoPalette.current
    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, color = palette.text, modifier = Modifier.weight(1f), fontSize = 13.sp)
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}
