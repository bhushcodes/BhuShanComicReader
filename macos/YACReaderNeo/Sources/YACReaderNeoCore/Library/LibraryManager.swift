import AppKit
import Foundation

@MainActor
public final class LibraryManager: ObservableObject {
    @Published public var libraries: [ComicLibrary] = []
    @Published public var activeLibrary: ComicLibrary?
    @Published public var comics: [Comic] = []
    @Published public var collections: [CollectionList] = []
    @Published public var isScanning: Bool = false
    @Published public var scanProgressText: String = ""
    @Published public var errorMessage: String?

    @Published public var themePreference: ThemePreference = .light {
        didSet { UserDefaults.standard.set(themePreference.rawValue, forKey: "themePreference") }
    }
    @Published public var defaultReadingMode: ReadingMode = .singlePage {
        didSet { UserDefaults.standard.set(defaultReadingMode.rawValue, forKey: "defaultReadingMode") }
    }
    @Published public var defaultFitMode: FitMode = .fullPage {
        didSet { UserDefaults.standard.set(defaultFitMode.rawValue, forKey: "defaultFitMode") }
    }
    @Published public var enlargeSmallImages: Bool = false {
        didSet { UserDefaults.standard.set(enlargeSmallImages, forKey: "enlargeSmallImages") }
    }
    @Published public var showBookFoldShadow: Bool = true {
        didSet { UserDefaults.standard.set(showBookFoldShadow, forKey: "showBookFoldShadow") }
    }
    @Published public var coverIsSinglePage: Bool = true {
        didSet { UserDefaults.standard.set(coverIsSinglePage, forKey: "coverIsSinglePage") }
    }
    @Published public var showPageInfoOverlay: Bool = true {
        didSet { UserDefaults.standard.set(showPageInfoOverlay, forKey: "showPageInfoOverlay") }
    }

    public let database: LibraryDatabase
    public let coversDirectory: URL
    public let downloadsDirectory: URL

    public init() throws {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let baseDir = appSupport.appendingPathComponent("YACReaderNeo", isDirectory: true)
        self.coversDirectory = baseDir.appendingPathComponent("Covers", isDirectory: true)
        self.downloadsDirectory = baseDir.appendingPathComponent("Downloads", isDirectory: true)
        try FileManager.default.createDirectory(at: coversDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: downloadsDirectory, withIntermediateDirectories: true)

        let dbPath = baseDir.appendingPathComponent("library.sqlite").path
        self.database = try LibraryDatabase(path: dbPath)

        if let rawTheme = UserDefaults.standard.string(forKey: "themePreference"),
           let t = ThemePreference(rawValue: rawTheme) {
            self.themePreference = t
        }
        if let rawMode = UserDefaults.standard.string(forKey: "defaultReadingMode"),
           let m = ReadingMode(rawValue: rawMode) {
            self.defaultReadingMode = m
        }
        if let rawFit = UserDefaults.standard.string(forKey: "defaultFitMode"),
           let f = FitMode(rawValue: rawFit) {
            self.defaultFitMode = f
        }
        self.enlargeSmallImages = UserDefaults.standard.bool(forKey: "enlargeSmallImages")
        if UserDefaults.standard.object(forKey: "showBookFoldShadow") != nil {
            self.showBookFoldShadow = UserDefaults.standard.bool(forKey: "showBookFoldShadow")
        }
        if UserDefaults.standard.object(forKey: "coverIsSinglePage") != nil {
            self.coverIsSinglePage = UserDefaults.standard.bool(forKey: "coverIsSinglePage")
        }
        if UserDefaults.standard.object(forKey: "showPageInfoOverlay") != nil {
            self.showPageInfoOverlay = UserDefaults.standard.bool(forKey: "showPageInfoOverlay")
        }

        try reloadAll()
    }

    public func reloadAll() throws {
        self.libraries = try database.fetchLibraries()
        if activeLibrary == nil {
            self.activeLibrary = try database.ensureDefaultLibrary()
            self.libraries = try database.fetchLibraries()
        }
        if let lib = activeLibrary {
            self.comics = try database.fetchComics(libraryId: lib.id)
            self.collections = try database.fetchCollections(libraryId: lib.id)
        }
    }

    public func selectLibrary(_ library: ComicLibrary) {
        activeLibrary = library
        try? reloadAll()
    }

    public func createNewLibrary(name: String, rootPath: String) {
        do {
            let lib = try database.createLibrary(name: name, rootPath: rootPath)
            activeLibrary = lib
            try reloadAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func importURLs(_ urls: [URL]) {
        guard let libraryId = activeLibrary?.id else { return }
        isScanning = true
        scanProgressText = "Discovering comics..."

        let coversDir = self.coversDirectory
        let db = self.database

        Task.detached(priority: .userInitiated) {
            var comicURLs: [URL] = []
            let fm = FileManager.default

            for url in urls {
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
                if isDir.boolValue {
                    // Check if the directory itself is an image folder (contains images directly) or a library tree
                    let children = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
                    let hasDirectImages = children.contains { SupportedFormats.isImageFile($0.lastPathComponent) }
                    if hasDirectImages {
                        comicURLs.append(url)
                    } else if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) {
                        for case let itemURL as URL in enumerator {
                            if SupportedFormats.allComicExtensions.contains(itemURL.pathExtension.lowercased()) &&
                                !SupportedFormats.imageExtensions.contains(itemURL.pathExtension.lowercased()) {
                                comicURLs.append(itemURL)
                            }
                        }
                    }
                } else if SupportedFormats.isSupportedComicURL(url) {
                    comicURLs.append(url)
                }
            }

            let total = comicURLs.count
            for (idx, comicURL) in comicURLs.enumerated() {
                await MainActor.run {
                    self.scanProgressText = "Importing \(idx + 1)/\(total): \(comicURL.lastPathComponent)"
                }

                do {
                    let archive = try ComicArchiveFactory.open(url: comicURL)
                    let pageCount = archive.pageCount
                    guard pageCount > 0 else { continue }

                    let hash = ComicArchiveFactory.computeContentHash(url: comicURL)
                    let attrs = try? fm.attributesOfItem(atPath: comicURL.path)
                    let fileSize = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

                    var meta = ComicMetadata()
                    var fileType: ComicFileType = .comic
                    if let parsed = archive.extractComicInfoXml() {
                        meta = parsed.metadata
                        if parsed.isManga { fileType = .manga }
                    }
                    if meta.title.isEmpty {
                        meta.title = (comicURL.lastPathComponent as NSString).deletingPathExtension
                    }

                    let coverDest = coversDir.appendingPathComponent("\(hash).jpg")
                    if !fm.fileExists(atPath: coverDest.path) {
                        if let coverImg = try? archive.pageImage(at: 0) {
                            Self.saveThumbnail(image: coverImg, to: coverDest, maxHeight: 520)
                        }
                    }

                    let comic = Comic(
                        libraryId: libraryId,
                        fileName: comicURL.lastPathComponent,
                        filePath: comicURL.path,
                        fileSize: fileSize,
                        hash: hash,
                        fileType: fileType,
                        numPages: pageCount,
                        currentPage: 1,
                        coverPath: coverDest.path,
                        metadata: meta
                    )
                    _ = try db.upsertComic(comic)
                } catch {
                    // Skip unreadable/corrupted individual files gracefully
                    continue
                }
            }

            await MainActor.run {
                self.isScanning = false
                self.scanProgressText = ""
                try? self.reloadAll()
            }
        }
    }

    nonisolated private static func saveThumbnail(image: NSImage, to url: URL, maxHeight: CGFloat) {
        let orig = image.size
        guard orig.width > 0, orig.height > 0 else { return }
        let ratio = min(1.0, maxHeight / orig.height)
        let targetSize = NSSize(width: max(1, orig.width * ratio), height: max(1, orig.height * ratio))

        let thumb = NSImage(size: targetSize)
        thumb.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(in: NSRect(origin: .zero, size: targetSize), from: NSRect(origin: .zero, size: orig), operation: .copy, fraction: 1.0)
        thumb.unlockFocus()

        if let tiff = thumb.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.82]) {
            try? jpeg.write(to: url)
        }
    }

    public func updateComic(_ comic: Comic) {
        do {
            try database.updateComic(comic)
            if let idx = comics.firstIndex(where: { $0.id == comic.id }) {
                comics[idx] = comic
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func toggleFavorite(_ comic: Comic) {
        var updated = comic
        updated.isFavorite.toggle()
        updateComic(updated)
    }

    public func toggleRead(_ comic: Comic) {
        var updated = comic
        updated.isRead.toggle()
        if updated.isRead && updated.numPages > 0 {
            updated.currentPage = updated.numPages
        }
        updateComic(updated)
    }

    public func removeFromLibrary(_ comic: Comic) {
        do {
            try database.deleteComic(id: comic.id)
            comics.removeAll { $0.id == comic.id }
            try reloadAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteComicFile(_ comic: Comic) {
        let url = URL(fileURLWithPath: comic.filePath)
        do {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            }
            try database.deleteComic(id: comic.id)
            comics.removeAll { $0.id == comic.id }
            try reloadAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func createCollection(name: String) {
        guard let libId = activeLibrary?.id, !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        do {
            _ = try database.createCollection(libraryId: libId, name: name.trimmingCharacters(in: .whitespaces))
            try reloadAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteCollection(_ collection: CollectionList) {
        try? database.deleteCollection(id: collection.id)
        try? reloadAll()
    }

    public func addComic(_ comic: Comic, to collection: CollectionList) {
        try? database.addComic(comic.id, toCollection: collection.id)
        try? reloadAll()
    }

    public func removeComic(_ comic: Comic, from collection: CollectionList) {
        try? database.removeComic(comic.id, fromCollection: collection.id)
        try? reloadAll()
    }

    public func comics(in collection: CollectionList) -> [Comic] {
        (try? database.fetchComicsInCollection(collectionId: collection.id)) ?? []
    }

    public func duplicateGroups() -> [[Comic]] {
        guard let libId = activeLibrary?.id else { return [] }
        return (try? database.findDuplicateGroups(libraryId: libId)) ?? []
    }

    public func filteredComics(search: String, filter: FilterOption, sort: SortOption) -> [Comic] {
        var list = comics
        switch filter {
        case .all: break
        case .unread: list = list.filter { !$0.hasBeenOpened && !$0.isRead }
        case .reading: list = list.filter { $0.hasBeenOpened && !$0.isRead }
        case .read: list = list.filter { $0.isRead }
        case .favorites: list = list.filter { $0.isFavorite }
        }

        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter { c in
                c.displayTitle.lowercased().contains(q)
                || c.metadata.series.lowercased().contains(q)
                || c.metadata.writer.lowercased().contains(q)
                || c.metadata.publisher.lowercased().contains(q)
                || c.metadata.tags.lowercased().contains(q)
                || c.fileName.lowercased().contains(q)
            }
        }

        switch sort {
        case .titleAsc:
            list.sort { NaturalSort.compare($0.displayTitle, $1.displayTitle) == .orderedAscending }
        case .seriesNumber:
            list.sort {
                let s1 = $0.metadata.series.isEmpty ? $0.displayTitle : $0.metadata.series
                let s2 = $1.metadata.series.isEmpty ? $1.displayTitle : $1.metadata.series
                if s1 != s2 { return NaturalSort.compare(s1, s2) == .orderedAscending }
                return NaturalSort.compare($0.metadata.number, $1.metadata.number) == .orderedAscending
            }
        case .recentlyAdded:
            list.sort { $0.addedAt > $1.addedAt }
        case .recentlyRead:
            list.sort { $0.lastOpenedAt > $1.lastOpenedAt }
        case .ratingDesc:
            list.sort { $0.rating > $1.rating }
        }
        return list
    }

    public var continueReadingComics: [Comic] {
        comics
            .filter { $0.hasBeenOpened && !$0.isRead }
            .sorted { $0.lastOpenedAt > $1.lastOpenedAt }
    }

    public var recentlyAddedComics: [Comic] {
        comics.sorted { $0.addedAt > $1.addedAt }
    }

    public var recentlyReadComics: [Comic] {
        comics
            .filter { $0.lastOpenedAt > 0 }
            .sorted { $0.lastOpenedAt > $1.lastOpenedAt }
    }

    public var favoriteComics: [Comic] {
        comics.filter { $0.isFavorite }
    }
}
