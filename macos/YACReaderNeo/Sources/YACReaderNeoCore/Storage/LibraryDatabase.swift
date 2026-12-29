import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum DatabaseError: Error, LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let m), .prepareFailed(let m), .stepFailed(let m): return m
        }
    }
}

/// SQLite persistence layer modeled after YACReaderLibrary 10.5.3 schema.
public final class LibraryDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.yacreaderneo.db")

    public init(path: String) throws {
        let dir = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        if sqlite3_open(path, &db) != SQLITE_OK {
            let msg = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
            throw DatabaseError.openFailed(msg)
        }
        try exec("PRAGMA foreign_keys = ON;")
        try exec("PRAGMA journal_mode = WAL;")
        try createSchema()
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    private func exec(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? "SQL exec failed"
            sqlite3_free(errMsg)
            throw DatabaseError.stepFailed(msg)
        }
    }

    private func createSchema() throws {
        try exec("""
        CREATE TABLE IF NOT EXISTS libraries (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            root_path TEXT NOT NULL,
            uuid TEXT NOT NULL,
            created_at INTEGER NOT NULL
        );

        CREATE TABLE IF NOT EXISTS comics (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
            file_name TEXT NOT NULL,
            file_path TEXT NOT NULL UNIQUE,
            file_size INTEGER NOT NULL DEFAULT 0,
            hash TEXT NOT NULL,
            file_type INTEGER NOT NULL DEFAULT 0,
            num_pages INTEGER NOT NULL DEFAULT 0,
            current_page INTEGER NOT NULL DEFAULT 1,
            is_read INTEGER NOT NULL DEFAULT 0,
            has_been_opened INTEGER NOT NULL DEFAULT 0,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            rating REAL NOT NULL DEFAULT 0,
            bookmark1 INTEGER NOT NULL DEFAULT -1,
            bookmark2 INTEGER NOT NULL DEFAULT -1,
            bookmark3 INTEGER NOT NULL DEFAULT -1,
            brightness REAL NOT NULL DEFAULT 0,
            contrast REAL NOT NULL DEFAULT 100,
            gamma REAL NOT NULL DEFAULT 100,
            added_at INTEGER NOT NULL DEFAULT 0,
            last_opened_at INTEGER NOT NULL DEFAULT 0,
            cover_path TEXT NOT NULL DEFAULT '',
            title TEXT NOT NULL DEFAULT '',
            series TEXT NOT NULL DEFAULT '',
            number TEXT NOT NULL DEFAULT '',
            volume TEXT NOT NULL DEFAULT '',
            publisher TEXT NOT NULL DEFAULT '',
            writer TEXT NOT NULL DEFAULT '',
            artist TEXT NOT NULL DEFAULT '',
            penciller TEXT NOT NULL DEFAULT '',
            inker TEXT NOT NULL DEFAULT '',
            colorist TEXT NOT NULL DEFAULT '',
            letterer TEXT NOT NULL DEFAULT '',
            cover_artist TEXT NOT NULL DEFAULT '',
            editor TEXT NOT NULL DEFAULT '',
            genre TEXT NOT NULL DEFAULT '',
            publication_date TEXT NOT NULL DEFAULT '',
            synopsis TEXT NOT NULL DEFAULT '',
            story_arc TEXT NOT NULL DEFAULT '',
            characters TEXT NOT NULL DEFAULT '',
            tags TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            comic_vine_id TEXT NOT NULL DEFAULT ''
        );

        CREATE INDEX IF NOT EXISTS idx_comics_library ON comics(library_id);
        CREATE INDEX IF NOT EXISTS idx_comics_hash ON comics(hash);
        CREATE INDEX IF NOT EXISTS idx_comics_last_opened ON comics(last_opened_at);

        CREATE TABLE IF NOT EXISTS collections (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
            name TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS collection_entries (
            collection_id INTEGER NOT NULL REFERENCES collections(id) ON DELETE CASCADE,
            comic_id INTEGER NOT NULL REFERENCES comics(id) ON DELETE CASCADE,
            ordering INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (collection_id, comic_id)
        );

        CREATE TABLE IF NOT EXISTS labels (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
            name TEXT NOT NULL,
            color_hex TEXT NOT NULL DEFAULT '#FFD84D'
        );

        CREATE TABLE IF NOT EXISTS label_entries (
            label_id INTEGER NOT NULL REFERENCES labels(id) ON DELETE CASCADE,
            comic_id INTEGER NOT NULL REFERENCES comics(id) ON DELETE CASCADE,
            PRIMARY KEY (label_id, comic_id)
        );
        """)
    }

    // MARK: - Libraries

    public func ensureDefaultLibrary() throws -> ComicLibrary {
        let libs = try fetchLibraries()
        if let first = libs.first { return first }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.path ?? NSHomeDirectory()
        return try createLibrary(name: "Main Library", rootPath: (docs as NSString).appendingPathComponent("YACReaderNeo"))
    }

    public func fetchLibraries() throws -> [ComicLibrary] {
        try queue.sync {
            let sql = "SELECT id, name, root_path, uuid, created_at FROM libraries ORDER BY id ASC;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed("fetchLibraries failed")
            }
            defer { sqlite3_finalize(stmt) }
            var result: [ComicLibrary] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                result.append(ComicLibrary(
                    id: sqlite3_column_int64(stmt, 0),
                    name: String(cString: sqlite3_column_text(stmt, 1)),
                    rootPath: String(cString: sqlite3_column_text(stmt, 2)),
                    uuid: String(cString: sqlite3_column_text(stmt, 3)),
                    createdAt: sqlite3_column_int64(stmt, 4)
                ))
            }
            return result
        }
    }

    public func createLibrary(name: String, rootPath: String) throws -> ComicLibrary {
        try queue.sync {
            let uuid = UUID().uuidString
            let now = Int64(Date().timeIntervalSince1970)
            let sql = "INSERT INTO libraries (name, root_path, uuid, created_at) VALUES (?, ?, ?, ?);"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed("createLibrary failed")
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_text(stmt, 1, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, rootPath, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, uuid, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 4, now)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.stepFailed("createLibrary insert failed")
            }
            let id = sqlite3_last_insert_rowid(db)
            return ComicLibrary(id: id, name: name, rootPath: rootPath, uuid: uuid, createdAt: now)
        }
    }

    // MARK: - Comics

    public func upsertComic(_ comic: Comic) throws -> Comic {
        try queue.sync {
            let existingId = try findComicIdByPath(comic.filePath)
            if let existingId {
                var updated = comic
                updated.id = existingId
                try updateComicUnlocked(updated)
                return updated
            }
            let sql = """
            INSERT INTO comics (
                library_id, file_name, file_path, file_size, hash, file_type,
                num_pages, current_page, is_read, has_been_opened, is_favorite, rating,
                bookmark1, bookmark2, bookmark3, brightness, contrast, gamma,
                added_at, last_opened_at, cover_path,
                title, series, number, volume, publisher, writer, artist,
                penciller, inker, colorist, letterer, cover_artist, editor,
                genre, publication_date, synopsis, story_arc, characters, tags, notes, comic_vine_id
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            bindComicColumns(stmt: stmt, comic: comic, includeIdAtEnd: false)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.stepFailed(String(cString: sqlite3_errmsg(db)))
            }
            var inserted = comic
            inserted.id = sqlite3_last_insert_rowid(db)
            return inserted
        }
    }

    public func updateComic(_ comic: Comic) throws {
        try queue.sync {
            try updateComicUnlocked(comic)
        }
    }

    private func updateComicUnlocked(_ comic: Comic) throws {
        let sql = """
        UPDATE comics SET
            library_id=?, file_name=?, file_path=?, file_size=?, hash=?, file_type=?,
            num_pages=?, current_page=?, is_read=?, has_been_opened=?, is_favorite=?, rating=?,
            bookmark1=?, bookmark2=?, bookmark3=?, brightness=?, contrast=?, gamma=?,
            added_at=?, last_opened_at=?, cover_path=?,
            title=?, series=?, number=?, volume=?, publisher=?, writer=?, artist=?,
            penciller=?, inker=?, colorist=?, letterer=?, cover_artist=?, editor=?,
            genre=?, publication_date=?, synopsis=?, story_arc=?, characters=?, tags=?, notes=?, comic_vine_id=?
        WHERE id=?;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }
        bindComicColumns(stmt: stmt, comic: comic, includeIdAtEnd: true)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw DatabaseError.stepFailed(String(cString: sqlite3_errmsg(db)))
        }
    }

    private func findComicIdByPath(_ path: String) throws -> Int64? {
        let sql = "SELECT id FROM comics WHERE file_path = ? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, path, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return sqlite3_column_int64(stmt, 0)
        }
        return nil
    }

    public func fetchComics(libraryId: Int64? = nil) throws -> [Comic] {
        try queue.sync {
            let sql = libraryId == nil
                ? "SELECT * FROM comics ORDER BY added_at DESC;"
                : "SELECT * FROM comics WHERE library_id = ? ORDER BY added_at DESC;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            if let libraryId { sqlite3_bind_int64(stmt, 1, libraryId) }
            var list: [Comic] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(readComic(stmt: stmt))
            }
            return list
        }
    }

    public func fetchComic(id: Int64) throws -> Comic? {
        try queue.sync {
            let sql = "SELECT * FROM comics WHERE id = ? LIMIT 1;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, id)
            guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
            return readComic(stmt: stmt)
        }
    }

    public func deleteComic(id: Int64) throws {
        try queue.sync {
            let sql = "DELETE FROM comics WHERE id = ?;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed("deleteComic failed")
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, id)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.stepFailed("deleteComic step failed")
            }
        }
    }

    public func findDuplicateGroups(libraryId: Int64) throws -> [[Comic]] {
        let all = try fetchComics(libraryId: libraryId)
        let grouped = Dictionary(grouping: all.filter { !$0.hash.isEmpty }, by: \.hash)
        return grouped.values.filter { $0.count > 1 }
    }

    // MARK: - Collections

    public func fetchCollections(libraryId: Int64) throws -> [CollectionList] {
        try queue.sync {
            let sql = """
            SELECT c.id, c.library_id, c.name, COUNT(e.comic_id)
            FROM collections c
            LEFT JOIN collection_entries e ON c.id = e.collection_id
            WHERE c.library_id = ?
            GROUP BY c.id
            ORDER BY c.name COLLATE NOCASE ASC;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed("fetchCollections failed")
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, libraryId)
            var result: [CollectionList] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                result.append(CollectionList(
                    id: sqlite3_column_int64(stmt, 0),
                    libraryId: sqlite3_column_int64(stmt, 1),
                    name: String(cString: sqlite3_column_text(stmt, 2)),
                    comicCount: Int(sqlite3_column_int(stmt, 3))
                ))
            }
            return result
        }
    }

    public func createCollection(libraryId: Int64, name: String) throws -> CollectionList {
        try queue.sync {
            let sql = "INSERT INTO collections (library_id, name) VALUES (?, ?);"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed("createCollection failed")
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, libraryId)
            sqlite3_bind_text(stmt, 2, name, -1, SQLITE_TRANSIENT)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.stepFailed("createCollection step failed")
            }
            return CollectionList(id: sqlite3_last_insert_rowid(db), libraryId: libraryId, name: name, comicCount: 0)
        }
    }

    public func deleteCollection(id: Int64) throws {
        try queue.sync {
            let sql = "DELETE FROM collections WHERE id = ?;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, id)
            sqlite3_step(stmt)
        }
    }

    public func addComic(_ comicId: Int64, toCollection collectionId: Int64) throws {
        try queue.sync {
            let sql = "INSERT OR IGNORE INTO collection_entries (collection_id, comic_id, ordering) VALUES (?, ?, 0);"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, collectionId)
            sqlite3_bind_int64(stmt, 2, comicId)
            sqlite3_step(stmt)
        }
    }

    public func removeComic(_ comicId: Int64, fromCollection collectionId: Int64) throws {
        try queue.sync {
            let sql = "DELETE FROM collection_entries WHERE collection_id = ? AND comic_id = ?;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, collectionId)
            sqlite3_bind_int64(stmt, 2, comicId)
            sqlite3_step(stmt)
        }
    }

    public func fetchComicsInCollection(collectionId: Int64) throws -> [Comic] {
        try queue.sync {
            let sql = """
            SELECT c.* FROM comics c
            INNER JOIN collection_entries e ON c.id = e.comic_id
            WHERE e.collection_id = ?
            ORDER BY e.ordering ASC, c.title COLLATE NOCASE ASC;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, collectionId)
            var list: [Comic] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                list.append(readComic(stmt: stmt))
            }
            return list
        }
    }

    // MARK: - Helpers

    private func bindComicColumns(stmt: OpaquePointer?, comic: Comic, includeIdAtEnd: Bool) {
        sqlite3_bind_int64(stmt, 1, comic.libraryId)
        sqlite3_bind_text(stmt, 2, comic.fileName, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 3, comic.filePath, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int64(stmt, 4, comic.fileSize)
        sqlite3_bind_text(stmt, 5, comic.hash, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int(stmt, 6, Int32(comic.fileType.rawValue))
        sqlite3_bind_int(stmt, 7, Int32(comic.numPages))
        sqlite3_bind_int(stmt, 8, Int32(comic.currentPage))
        sqlite3_bind_int(stmt, 9, comic.isRead ? 1 : 0)
        sqlite3_bind_int(stmt, 10, comic.hasBeenOpened ? 1 : 0)
        sqlite3_bind_int(stmt, 11, comic.isFavorite ? 1 : 0)
        sqlite3_bind_double(stmt, 12, comic.rating)
        sqlite3_bind_int(stmt, 13, Int32(comic.bookmark1))
        sqlite3_bind_int(stmt, 14, Int32(comic.bookmark2))
        sqlite3_bind_int(stmt, 15, Int32(comic.bookmark3))
        sqlite3_bind_double(stmt, 16, comic.brightness)
        sqlite3_bind_double(stmt, 17, comic.contrast)
        sqlite3_bind_double(stmt, 18, comic.gamma)
        sqlite3_bind_int64(stmt, 19, comic.addedAt)
        sqlite3_bind_int64(stmt, 20, comic.lastOpenedAt)
        sqlite3_bind_text(stmt, 21, comic.coverPath, -1, SQLITE_TRANSIENT)
        let m = comic.metadata
        sqlite3_bind_text(stmt, 22, m.title, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 23, m.series, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 24, m.number, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 25, m.volume, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 26, m.publisher, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 27, m.writer, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 28, m.artist, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 29, m.penciller, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 30, m.inker, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 31, m.colorist, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 32, m.letterer, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 33, m.coverArtist, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 34, m.editor, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 35, m.genre, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 36, m.publicationDate, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 37, m.synopsis, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 38, m.storyArc, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 39, m.characters, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 40, m.tags, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 41, m.notes, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 42, m.comicVineID, -1, SQLITE_TRANSIENT)
        if includeIdAtEnd {
            sqlite3_bind_int64(stmt, 43, comic.id)
        }
    }

    private func textCol(_ stmt: OpaquePointer?, _ idx: Int32) -> String {
        guard let ptr = sqlite3_column_text(stmt, idx) else { return "" }
        return String(cString: ptr)
    }

    private func readComic(stmt: OpaquePointer?) -> Comic {
        let meta = ComicMetadata(
            title: textCol(stmt, 22),
            series: textCol(stmt, 23),
            number: textCol(stmt, 24),
            volume: textCol(stmt, 25),
            publisher: textCol(stmt, 26),
            writer: textCol(stmt, 27),
            artist: textCol(stmt, 28),
            penciller: textCol(stmt, 29),
            inker: textCol(stmt, 30),
            colorist: textCol(stmt, 31),
            letterer: textCol(stmt, 32),
            coverArtist: textCol(stmt, 33),
            editor: textCol(stmt, 34),
            genre: textCol(stmt, 35),
            publicationDate: textCol(stmt, 36),
            synopsis: textCol(stmt, 37),
            storyArc: textCol(stmt, 38),
            characters: textCol(stmt, 39),
            tags: textCol(stmt, 40),
            notes: textCol(stmt, 41),
            comicVineID: textCol(stmt, 42)
        )
        return Comic(
            id: sqlite3_column_int64(stmt, 0),
            libraryId: sqlite3_column_int64(stmt, 1),
            fileName: textCol(stmt, 2),
            filePath: textCol(stmt, 3),
            fileSize: sqlite3_column_int64(stmt, 4),
            hash: textCol(stmt, 5),
            fileType: ComicFileType(rawValue: Int(sqlite3_column_int(stmt, 6))) ?? .comic,
            numPages: Int(sqlite3_column_int(stmt, 7)),
            currentPage: Int(sqlite3_column_int(stmt, 8)),
            isRead: sqlite3_column_int(stmt, 9) != 0,
            hasBeenOpened: sqlite3_column_int(stmt, 10) != 0,
            isFavorite: sqlite3_column_int(stmt, 11) != 0,
            rating: sqlite3_column_double(stmt, 12),
            bookmark1: Int(sqlite3_column_int(stmt, 13)),
            bookmark2: Int(sqlite3_column_int(stmt, 14)),
            bookmark3: Int(sqlite3_column_int(stmt, 15)),
            brightness: sqlite3_column_double(stmt, 16),
            contrast: sqlite3_column_double(stmt, 17),
            gamma: sqlite3_column_double(stmt, 18),
            addedAt: sqlite3_column_int64(stmt, 19),
            lastOpenedAt: sqlite3_column_int64(stmt, 20),
            coverPath: textCol(stmt, 21),
            metadata: meta
        )
    }
}
