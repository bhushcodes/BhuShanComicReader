package com.yacreader.neo.library

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import android.provider.OpenableColumns
import androidx.documentfile.provider.DocumentFile
import com.yacreader.neo.archive.ComicArchiveFactory
import com.yacreader.neo.archive.SupportedFormats
import com.yacreader.neo.model.CollectionEntity
import com.yacreader.neo.model.CollectionComicCrossRef
import com.yacreader.neo.model.ComicEntity
import com.yacreader.neo.model.ComicFileType
import com.yacreader.neo.model.ComicLibraryEntity
import com.yacreader.neo.model.ComicMetadata
import com.yacreader.neo.storage.LibraryDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.util.UUID

class LibraryRepository(private val context: Context) {
    private val db = LibraryDatabase.getInstance(context)
    private val libraryDao = db.libraryDao()
    private val comicDao = db.comicDao()
    private val collectionDao = db.collectionDao()

    val importsDir = File(context.filesDir, "comics").apply { mkdirs() }
    val coversDir = File(context.filesDir, "covers").apply { mkdirs() }

    suspend fun ensureDefaultLibrary(): ComicLibraryEntity {
        val existing = libraryDao.getLibraries()
        if (existing.isNotEmpty()) return existing.first()
        val lib = ComicLibraryEntity(
            name = "Main Library",
            rootPath = importsDir.absolutePath,
            uuid = UUID.randomUUID().toString()
        )
        val id = libraryDao.insertLibrary(lib)
        return lib.copy(id = id)
    }

    fun observeLibraries(): Flow<List<ComicLibraryEntity>> = libraryDao.observeLibraries()
    fun observeComics(libraryId: Long): Flow<List<ComicEntity>> = comicDao.observeComics(libraryId)
    fun observeCollections(libraryId: Long): Flow<List<CollectionEntity>> = collectionDao.observeCollections(libraryId)

    suspend fun createLibrary(name: String): ComicLibraryEntity {
        val lib = ComicLibraryEntity(name = name, rootPath = importsDir.absolutePath, uuid = UUID.randomUUID().toString())
        val id = libraryDao.insertLibrary(lib)
        return lib.copy(id = id)
    }

    suspend fun importUris(libraryId: Long, uris: List<Uri>, onProgress: (String) -> Unit) = withContext(Dispatchers.IO) {
        for ((idx, uri) in uris.withIndex()) {
            val name = queryDisplayName(uri) ?: "comic_${System.currentTimeMillis()}.cbz"
            onProgress("Importing ${idx + 1}/${uris.size}: $name")
            val dest = File(importsDir, name)
            context.contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(dest).use { out -> input.copyTo(out) }
            }
            importLocalFile(libraryId, dest)
        }
    }

    suspend fun importTreeUri(libraryId: Long, treeUri: Uri, onProgress: (String) -> Unit) = withContext(Dispatchers.IO) {
        val docTree = DocumentFile.fromTreeUri(context, treeUri) ?: return@withContext
        val queue = ArrayDeque<DocumentFile>()
        queue.add(docTree)
        val files = mutableListOf<DocumentFile>()
        while (queue.isNotEmpty()) {
            val dir = queue.removeFirst()
            for (child in dir.listFiles()) {
                if (child.isDirectory) {
                    queue.add(child)
                } else if (child.isFile) {
                    val ext = child.name?.substringAfterLast('.', "")?.lowercase() ?: ""
                    if (ext in SupportedFormats.allExtensions && ext !in SupportedFormats.imageExtensions) {
                        files.add(child)
                    }
                }
            }
        }
        for ((idx, doc) in files.withIndex()) {
            val name = doc.name ?: "comic_${idx}.cbz"
            onProgress("Scanning ${idx + 1}/${files.size}: $name")
            val dest = File(importsDir, name)
            context.contentResolver.openInputStream(doc.uri)?.use { input ->
                FileOutputStream(dest).use { out -> input.copyTo(out) }
            }
            importLocalFile(libraryId, dest)
        }
    }

    suspend fun importLocalFile(libraryId: Long, file: File) = withContext(Dispatchers.IO) {
        runCatching {
            ComicArchiveFactory.open(file).use { archive ->
                val pageCount = archive.pageCount
                if (pageCount <= 0) return@use
                val hash = ComicArchiveFactory.computeHash(file)
                val parsed = archive.extractComicInfoXml()
                val baseMeta = parsed?.metadata ?: ComicMetadata()
                val finalMeta = if (baseMeta.title.isBlank()) {
                    baseMeta.copy(title = file.nameWithoutExtension)
                } else baseMeta

                val coverFile = File(coversDir, "$hash.jpg")
                if (!coverFile.exists()) {
                    archive.pageBitmap(0, maxDim = 600)?.let { bmp ->
                        FileOutputStream(coverFile).use { out ->
                            bmp.compress(Bitmap.CompressFormat.JPEG, 85, out)
                        }
                    }
                }

                val existing = comicDao.getComicByPath(file.absolutePath)
                val entity = ComicEntity(
                    id = existing?.id ?: 0L,
                    libraryId = libraryId,
                    fileName = file.name,
                    filePath = file.absolutePath,
                    fileSize = file.length(),
                    hash = hash,
                    fileTypeRaw = if (parsed?.isManga == true) ComicFileType.MANGA.raw else ComicFileType.COMIC.raw,
                    numPages = pageCount,
                    currentPage = existing?.currentPage ?: 1,
                    isRead = existing?.isRead ?: false,
                    hasBeenOpened = existing?.hasBeenOpened ?: false,
                    isFavorite = existing?.isFavorite ?: false,
                    rating = existing?.rating ?: 0f,
                    bookmark1 = existing?.bookmark1 ?: -1,
                    bookmark2 = existing?.bookmark2 ?: -1,
                    bookmark3 = existing?.bookmark3 ?: -1,
                    brightness = existing?.brightness ?: 0f,
                    contrast = existing?.contrast ?: 100f,
                    gamma = existing?.gamma ?: 100f,
                    addedAt = existing?.addedAt ?: (System.currentTimeMillis() / 1000L),
                    lastOpenedAt = existing?.lastOpenedAt ?: 0L,
                    coverPath = coverFile.absolutePath,
                    metadata = finalMeta
                )
                comicDao.insertComic(entity)
            }
        }
    }

    suspend fun updateComic(comic: ComicEntity) = comicDao.updateComic(comic)

    suspend fun removeFromLibrary(comic: ComicEntity) = comicDao.deleteComic(comic.id)

    suspend fun deleteComicFile(comic: ComicEntity) = withContext(Dispatchers.IO) {
        runCatching { File(comic.filePath).delete() }
        comicDao.deleteComic(comic.id)
    }

    suspend fun createCollection(libraryId: Long, name: String) {
        collectionDao.insertCollection(CollectionEntity(libraryId = libraryId, name = name.trim()))
    }

    suspend fun deleteCollection(id: Long) = collectionDao.deleteCollection(id)

    suspend fun addComicToCollection(comicId: Long, collectionId: Long) {
        collectionDao.addComicToCollection(CollectionComicCrossRef(collectionId, comicId))
    }

    suspend fun getComicsInCollection(collectionId: Long): List<ComicEntity> =
        collectionDao.getComicsInCollection(collectionId)

    suspend fun findDuplicates(libraryId: Long): List<List<ComicEntity>> {
        return comicDao.getComics(libraryId)
            .filter { it.hash.isNotBlank() }
            .groupBy { it.hash }
            .values
            .filter { it.size > 1 }
    }

    private fun queryDisplayName(uri: Uri): String? {
        context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) return cursor.getString(idx)
            }
        }
        return uri.lastPathSegment
    }
}
