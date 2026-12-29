package com.yacreader.neo.ui

import android.app.Application
import android.content.Context
import android.net.Uri
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.yacreader.neo.archive.NaturalSort
import com.yacreader.neo.library.LibraryRepository
import com.yacreader.neo.model.CollectionEntity
import com.yacreader.neo.model.ComicEntity
import com.yacreader.neo.model.ComicLibraryEntity
import com.yacreader.neo.model.FilterOption
import com.yacreader.neo.model.FitMode
import com.yacreader.neo.model.ReadingMode
import com.yacreader.neo.model.RemoteFolderItem
import com.yacreader.neo.model.RemoteLibraryInfo
import com.yacreader.neo.model.SortOption
import com.yacreader.neo.model.ThemePreference
import com.yacreader.neo.network.YACReaderServerClient
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

@OptIn(ExperimentalCoroutinesApi::class)
class MainViewModel(app: Application) : AndroidViewModel(app) {
    val repo = LibraryRepository(app)
    val serverClient = YACReaderServerClient()
    private val prefs = app.getSharedPreferences("yacreader_neo_prefs", Context.MODE_PRIVATE)

    val themePreference = MutableStateFlow(
        ThemePreference.entries.firstOrNull { it.name == prefs.getString("theme", "LIGHT") } ?: ThemePreference.LIGHT
    )
    val defaultReadingMode = MutableStateFlow(
        ReadingMode.entries.firstOrNull { it.name == prefs.getString("readingMode", "SINGLE_PAGE") } ?: ReadingMode.SINGLE_PAGE
    )
    val defaultFitMode = MutableStateFlow(
        FitMode.entries.firstOrNull { it.name == prefs.getString("fitMode", "FULL_PAGE") } ?: FitMode.FULL_PAGE
    )
    val enlargeSmallImages = MutableStateFlow(prefs.getBoolean("enlarge", false))
    val showBookFoldShadow = MutableStateFlow(prefs.getBoolean("foldShadow", true))
    val coverIsSinglePage = MutableStateFlow(prefs.getBoolean("coverSP", true))

    val activeLibraryId = MutableStateFlow(1L)
    val libraries: StateFlow<List<ComicLibraryEntity>> = repo.observeLibraries()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val comics: StateFlow<List<ComicEntity>> = activeLibraryId
        .flatMapLatest { repo.observeComics(it) }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val collections: StateFlow<List<CollectionEntity>> = activeLibraryId
        .flatMapLatest { repo.observeCollections(it) }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val searchQuery = MutableStateFlow("")
    val filterOption = MutableStateFlow(FilterOption.ALL)
    val sortOption = MutableStateFlow(SortOption.RECENTLY_ADDED)

    val filteredComics: StateFlow<List<ComicEntity>> = combine(
        comics, searchQuery, filterOption, sortOption
    ) { list, q, filter, sort ->
        var out = when (filter) {
            FilterOption.ALL -> list
            FilterOption.UNREAD -> list.filter { !it.hasBeenOpened && !it.isRead }
            FilterOption.READING -> list.filter { it.hasBeenOpened && !it.isRead }
            FilterOption.READ -> list.filter { it.isRead }
            FilterOption.FAVORITES -> list.filter { it.isFavorite }
        }
        val query = q.trim().lowercase()
        if (query.isNotEmpty()) {
            out = out.filter { c ->
                c.displayTitle.lowercase().contains(query) ||
                    c.metadata.series.lowercase().contains(query) ||
                    c.metadata.writer.lowercase().contains(query) ||
                    c.metadata.publisher.lowercase().contains(query) ||
                    c.fileName.lowercase().contains(query)
            }
        }
        when (sort) {
            SortOption.TITLE_ASC -> out.sortedWith { a, b -> NaturalSort.compare(a.displayTitle, b.displayTitle) }
            SortOption.SERIES_NUMBER -> out.sortedWith { a, b ->
                val s1 = a.metadata.series.ifBlank { a.displayTitle }
                val s2 = b.metadata.series.ifBlank { b.displayTitle }
                val cmp = NaturalSort.compare(s1, s2)
                if (cmp != 0) cmp else NaturalSort.compare(a.metadata.number, b.metadata.number)
            }
            SortOption.RECENTLY_ADDED -> out.sortedByDescending { it.addedAt }
            SortOption.RECENTLY_READ -> out.sortedByDescending { it.lastOpenedAt }
            SortOption.RATING_DESC -> out.sortedByDescending { it.rating }
        }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val isScanning = MutableStateFlow(false)
    val scanStatus = MutableStateFlow("")

    // Server State
    val serverUrl = MutableStateFlow(prefs.getString("serverUrl", "http://192.168.1.10:8080") ?: "http://192.168.1.10:8080")
    val serverStatus = MutableStateFlow("")
    val remoteLibraries = MutableStateFlow<List<RemoteLibraryInfo>>(emptyList())
    val selectedRemoteLibrary = MutableStateFlow<RemoteLibraryInfo?>(null)
    val remoteItems = MutableStateFlow<List<RemoteFolderItem>>(emptyList())
    val remoteFolderStack = MutableStateFlow(listOf("1"))

    init {
        viewModelScope.launch {
            val def = repo.ensureDefaultLibrary()
            activeLibraryId.value = def.id
        }
    }

    fun setTheme(pref: ThemePreference) {
        themePreference.value = pref
        prefs.edit().putString("theme", pref.name).apply()
    }

    fun setDefaultReadingMode(mode: ReadingMode) {
        defaultReadingMode.value = mode
        prefs.edit().putString("readingMode", mode.name).apply()
    }

    fun setDefaultFitMode(mode: FitMode) {
        defaultFitMode.value = mode
        prefs.edit().putString("fitMode", mode.name).apply()
    }

    fun setEnlarge(value: Boolean) {
        enlargeSmallImages.value = value
        prefs.edit().putBoolean("enlarge", value).apply()
    }

    fun setFoldShadow(value: Boolean) {
        showBookFoldShadow.value = value
        prefs.edit().putBoolean("foldShadow", value).apply()
    }

    fun setCoverSP(value: Boolean) {
        coverIsSinglePage.value = value
        prefs.edit().putBoolean("coverSP", value).apply()
    }

    fun importUris(uris: List<Uri>) {
        if (uris.isEmpty()) return
        viewModelScope.launch {
            isScanning.value = true
            scanStatus.value = "Importing comics..."
            repo.importUris(activeLibraryId.value, uris) { scanStatus.value = it }
            isScanning.value = false
            scanStatus.value = ""
        }
    }

    fun importFolder(treeUri: Uri) {
        viewModelScope.launch {
            isScanning.value = true
            scanStatus.value = "Scanning folder..."
            repo.importTreeUri(activeLibraryId.value, treeUri) { scanStatus.value = it }
            isScanning.value = false
            scanStatus.value = ""
        }
    }

    fun updateComic(comic: ComicEntity) {
        viewModelScope.launch { repo.updateComic(comic) }
    }

    fun toggleFavorite(comic: ComicEntity) {
        updateComic(comic.copy(isFavorite = !comic.isFavorite))
    }

    fun toggleRead(comic: ComicEntity) {
        val next = !comic.isRead
        updateComic(comic.copy(isRead = next, currentPage = if (next && comic.numPages > 0) comic.numPages else comic.currentPage))
    }

    fun removeComic(comic: ComicEntity) {
        viewModelScope.launch { repo.removeFromLibrary(comic) }
    }

    fun deleteComicFile(comic: ComicEntity) {
        viewModelScope.launch { repo.deleteComicFile(comic) }
    }

    fun createCollection(name: String) {
        if (name.isBlank()) return
        viewModelScope.launch { repo.createCollection(activeLibraryId.value, name) }
    }

    fun deleteCollection(id: Long) {
        viewModelScope.launch { repo.deleteCollection(id) }
    }

    fun addToCollection(comicId: Long, collectionId: Long) {
        viewModelScope.launch { repo.addComicToCollection(comicId, collectionId) }
    }

    suspend fun getComicsInCollection(collectionId: Long): List<ComicEntity> =
        repo.getComicsInCollection(collectionId)

    suspend fun findDuplicates(): List<List<ComicEntity>> =
        repo.findDuplicates(activeLibraryId.value)

    fun createLibrary(name: String) {
        if (name.isBlank()) return
        viewModelScope.launch {
            val lib = repo.createLibrary(name.trim())
            activeLibraryId.value = lib.id
        }
    }

    fun connectServer(url: String) {
        serverUrl.value = url
        prefs.edit().putString("serverUrl", url).apply()
        viewModelScope.launch {
            serverStatus.value = "Connecting..."
            runCatching {
                val ver = serverClient.fetchVersion(url)
                val libs = serverClient.fetchLibraries(url)
                remoteLibraries.value = libs
                if (libs.isNotEmpty()) {
                    selectedRemoteLibrary.value = libs.first()
                    remoteFolderStack.value = listOf("1")
                    remoteItems.value = serverClient.fetchFolderContent(url, libs.first().id, "1")
                }
                serverStatus.value = "Connected v$ver (${libs.size} libraries)"
            }.onFailure {
                serverStatus.value = "Error: ${it.message}"
            }
        }
    }

    fun openRemoteFolder(folderId: String) {
        val lib = selectedRemoteLibrary.value ?: return
        viewModelScope.launch {
            runCatching {
                remoteFolderStack.value = remoteFolderStack.value + folderId
                remoteItems.value = serverClient.fetchFolderContent(serverUrl.value, lib.id, folderId)
            }.onFailure { serverStatus.value = "Error: ${it.message}" }
        }
    }

    fun navigateRemoteBack() {
        val lib = selectedRemoteLibrary.value ?: return
        if (remoteFolderStack.value.size <= 1) return
        val newStack = remoteFolderStack.value.dropLast(1)
        remoteFolderStack.value = newStack
        viewModelScope.launch {
            runCatching {
                remoteItems.value = serverClient.fetchFolderContent(serverUrl.value, lib.id, newStack.last())
            }
        }
    }

    fun downloadRemoteComic(item: RemoteFolderItem) {
        val lib = selectedRemoteLibrary.value ?: return
        viewModelScope.launch {
            serverStatus.value = "Downloading ${item.name}..."
            runCatching {
                val file = serverClient.downloadComicFile(serverUrl.value, lib.id, item.id, item.name, repo.importsDir)
                repo.importLocalFile(activeLibraryId.value, file)
                serverStatus.value = "Downloaded ${item.name}"
            }.onFailure {
                serverStatus.value = "Download error: ${it.message}"
            }
        }
    }
}
