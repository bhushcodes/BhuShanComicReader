package com.yacreader.neo.storage

import android.content.Context
import androidx.room.Dao
import androidx.room.Database
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.Update
import com.yacreader.neo.model.CollectionComicCrossRef
import com.yacreader.neo.model.CollectionEntity
import com.yacreader.neo.model.ComicEntity
import com.yacreader.neo.model.ComicLibraryEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface LibraryDao {
    @Query("SELECT * FROM libraries ORDER BY id ASC")
    fun observeLibraries(): Flow<List<ComicLibraryEntity>>

    @Query("SELECT * FROM libraries ORDER BY id ASC")
    suspend fun getLibraries(): List<ComicLibraryEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertLibrary(library: ComicLibraryEntity): Long
}

@Dao
interface ComicDao {
    @Query("SELECT * FROM comics WHERE libraryId = :libraryId ORDER BY addedAt DESC")
    fun observeComics(libraryId: Long): Flow<List<ComicEntity>>

    @Query("SELECT * FROM comics WHERE libraryId = :libraryId ORDER BY addedAt DESC")
    suspend fun getComics(libraryId: Long): List<ComicEntity>

    @Query("SELECT * FROM comics WHERE id = :id LIMIT 1")
    suspend fun getComicById(id: Long): ComicEntity?

    @Query("SELECT * FROM comics WHERE filePath = :path LIMIT 1")
    suspend fun getComicByPath(path: String): ComicEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertComic(comic: ComicEntity): Long

    @Update
    suspend fun updateComic(comic: ComicEntity)

    @Query("DELETE FROM comics WHERE id = :id")
    suspend fun deleteComic(id: Long)
}

@Dao
interface CollectionDao {
    @Query("SELECT * FROM collections WHERE libraryId = :libraryId ORDER BY name COLLATE NOCASE ASC")
    fun observeCollections(libraryId: Long): Flow<List<CollectionEntity>>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertCollection(collection: CollectionEntity): Long

    @Query("DELETE FROM collections WHERE id = :id")
    suspend fun deleteCollection(id: Long)

    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun addComicToCollection(ref: CollectionComicCrossRef)

    @Query("DELETE FROM collection_entries WHERE collectionId = :collectionId AND comicId = :comicId")
    suspend fun removeComicFromCollection(collectionId: Long, comicId: Long)

    @Query("""
        SELECT c.* FROM comics c
        INNER JOIN collection_entries e ON c.id = e.comicId
        WHERE e.collectionId = :collectionId
        ORDER BY e.ordering ASC, c.title COLLATE NOCASE ASC
    """)
    suspend fun getComicsInCollection(collectionId: Long): List<ComicEntity>
}

@Database(
    entities = [
        ComicLibraryEntity::class,
        ComicEntity::class,
        CollectionEntity::class,
        CollectionComicCrossRef::class
    ],
    version = 1,
    exportSchema = false
)
abstract class LibraryDatabase : RoomDatabase() {
    abstract fun libraryDao(): LibraryDao
    abstract fun comicDao(): ComicDao
    abstract fun collectionDao(): CollectionDao

    companion object {
        @Volatile
        private var INSTANCE: LibraryDatabase? = null

        fun getInstance(context: Context): LibraryDatabase {
            return INSTANCE ?: synchronized(this) {
                INSTANCE ?: Room.databaseBuilder(
                    context.applicationContext,
                    LibraryDatabase::class.java,
                    "yacreader_neo.db"
                ).build().also { INSTANCE = it }
            }
        }
    }
}
