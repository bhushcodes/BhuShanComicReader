package com.yacreader.neo.model

import androidx.room.Embedded
import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.PrimaryKey

enum class ComicFileType(val raw: Int, val displayName: String) {
    COMIC(0, "Comic"),
    MANGA(1, "Manga (RTL)"),
    WESTERN_MANGA(2, "Manga (LTR)"),
    WEB_COMIC(3, "WebComic"),
    YONKOMA(4, "4-Koma");

    companion object {
        fun fromRaw(raw: Int): ComicFileType = entries.firstOrNull { it.raw == raw } ?: COMIC
    }
}

enum class ReadingMode(val displayName: String) {
    SINGLE_PAGE("Single Page"),
    DOUBLE_PAGE("Double Page"),
    DOUBLE_MANGA_PAGE("Manga (RTL)"),
    CONTINUOUS_SCROLL("Continuous")
}

enum class FitMode(val displayName: String) {
    FULL_PAGE("Fit Page"),
    TO_WIDTH("Fit Width"),
    TO_HEIGHT("Fit Height"),
    FULL_RES("Original 1:1")
}

enum class ThemePreference(val displayName: String) {
    SYSTEM("System"),
    LIGHT("Light"),
    DARK("Dark")
}

enum class SortOption(val displayName: String) {
    TITLE_ASC("Title (A-Z)"),
    SERIES_NUMBER("Series & Issue"),
    RECENTLY_ADDED("Recently Added"),
    RECENTLY_READ("Recently Read"),
    RATING_DESC("Highest Rated")
}

enum class FilterOption(val displayName: String) {
    ALL("All"),
    UNREAD("Unread"),
    READING("In Progress"),
    READ("Completed"),
    FAVORITES("Favorites")
}

enum class AndroidNavTab(val label: String) {
    HOME("Home"),
    LIBRARY("Library"),
    COLLECTIONS("Lists"),
    SERVER("Server"),
    SETTINGS("Settings")
}

data class ComicMetadata(
    val title: String = "",
    val series: String = "",
    val number: String = "",
    val volume: String = "",
    val publisher: String = "",
    val writer: String = "",
    val artist: String = "",
    val penciller: String = "",
    val inker: String = "",
    val colorist: String = "",
    val letterer: String = "",
    val coverArtist: String = "",
    val editor: String = "",
    val genre: String = "",
    val publicationDate: String = "",
    val synopsis: String = "",
    val storyArc: String = "",
    val characters: String = "",
    val tags: String = "",
    val notes: String = "",
    val comicVineID: String = ""
)

@Entity(tableName = "libraries")
data class ComicLibraryEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val name: String,
    val rootPath: String,
    val uuid: String,
    val createdAt: Long = System.currentTimeMillis() / 1000L
)

@Entity(
    tableName = "comics",
    indices = [Index("libraryId"), Index("hash"), Index(value = ["filePath"], unique = true)]
)
data class ComicEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val libraryId: Long = 1,
    val fileName: String,
    val filePath: String,
    val fileSize: Long = 0,
    val hash: String = "",
    val fileTypeRaw: Int = 0,
    val numPages: Int = 0,
    val currentPage: Int = 1,
    val isRead: Boolean = false,
    val hasBeenOpened: Boolean = false,
    val isFavorite: Boolean = false,
    val rating: Float = 0f,
    val bookmark1: Int = -1,
    val bookmark2: Int = -1,
    val bookmark3: Int = -1,
    val brightness: Float = 0f,
    val contrast: Float = 100f,
    val gamma: Float = 100f,
    val addedAt: Long = System.currentTimeMillis() / 1000L,
    val lastOpenedAt: Long = 0L,
    val coverPath: String = "",
    @Embedded val metadata: ComicMetadata = ComicMetadata()
) {
    val fileType: ComicFileType get() = ComicFileType.fromRaw(fileTypeRaw)

    val displayTitle: String
        get() = when {
            metadata.title.isNotBlank() -> metadata.title
            metadata.series.isNotBlank() && metadata.number.isNotBlank() -> "${metadata.series} #${metadata.number}"
            metadata.series.isNotBlank() -> metadata.series
            else -> fileName.substringBeforeLast('.')
        }

    val progressFraction: Float
        get() = if (numPages <= 0) 0f else (currentPage.toFloat() / numPages.toFloat()).coerceIn(0f, 1f)

    val bookmarks: List<Int>
        get() = listOf(bookmark1, bookmark2, bookmark3).filter { it > 0 }
}

@Entity(tableName = "collections")
data class CollectionEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val libraryId: Long = 1,
    val name: String
)

@Entity(
    tableName = "collection_entries",
    primaryKeys = ["collectionId", "comicId"],
    indices = [Index("comicId")],
    foreignKeys = [
        ForeignKey(entity = CollectionEntity::class, parentColumns = ["id"], childColumns = ["collectionId"], onDelete = ForeignKey.CASCADE),
        ForeignKey(entity = ComicEntity::class, parentColumns = ["id"], childColumns = ["comicId"], onDelete = ForeignKey.CASCADE)
    ]
)
data class CollectionComicCrossRef(
    val collectionId: Long,
    val comicId: Long,
    val ordering: Int = 0
)

data class RemoteLibraryInfo(
    val id: String,
    val name: String,
    val uuid: String? = null
)

data class RemoteFolderItem(
    val id: String,
    val name: String,
    val isFolder: Boolean,
    val hash: String? = null,
    val numPages: Int = 0,
    val currentPage: Int = 1,
    val fileSize: Long = 0L,
    val isRead: Boolean = false
)
