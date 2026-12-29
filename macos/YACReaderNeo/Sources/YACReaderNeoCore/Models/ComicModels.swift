import Foundation

public enum ComicFileType: Int, Codable, CaseIterable, Sendable {
    case comic = 0
    case manga = 1
    case westernManga = 2
    case webComic = 3
    case yonkoma = 4

    public var displayName: String {
        switch self {
        case .comic: return "Comic"
        case .manga: return "Manga (RTL)"
        case .westernManga: return "Manga (LTR)"
        case .webComic: return "WebComic"
        case .yonkoma: return "4-Koma"
        }
    }
}

public enum ReadingMode: String, Codable, CaseIterable, Sendable {
    case singlePage
    case doublePage
    case doubleMangaPage
    case continuousScroll

    public var displayName: String {
        switch self {
        case .singlePage: return "Single Page"
        case .doublePage: return "Double Page"
        case .doubleMangaPage: return "Manga (RTL)"
        case .continuousScroll: return "Continuous"
        }
    }
}

public enum FitMode: String, Codable, CaseIterable, Sendable {
    case fullPage
    case toWidth
    case toHeight
    case fullRes

    public var displayName: String {
        switch self {
        case .fullPage: return "Fit Page"
        case .toWidth: return "Fit Width"
        case .toHeight: return "Fit Height"
        case .fullRes: return "Original 1:1"
        }
    }
}

public enum ThemePreference: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum SortOption: String, Codable, CaseIterable, Sendable {
    case titleAsc = "Title (A-Z)"
    case seriesNumber = "Series & Issue"
    case recentlyAdded = "Recently Added"
    case recentlyRead = "Recently Read"
    case ratingDesc = "Highest Rated"
}

public enum FilterOption: String, Codable, CaseIterable, Sendable {
    case all = "All"
    case unread = "Unread"
    case reading = "In Progress"
    case read = "Completed"
    case favorites = "Favorites"
}

public enum LibrarySection: String, CaseIterable, Identifiable, Sendable {
    case home = "Home"
    case library = "Comic Library"
    case collections = "Collections"
    case recentlyRead = "Recently Read"
    case favorites = "Favorites"
    case history = "Reading History"
    case imports = "Imported & Server"
    case settings = "Settings"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .home: return "square.grid.2x2.fill"
        case .library: return "books.vertical.fill"
        case .collections: return "folder.fill"
        case .recentlyRead: return "clock.arrow.circlepath"
        case .favorites: return "heart.fill"
        case .history: return "list.bullet.rectangle.fill"
        case .imports: return "arrow.down.circle.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

public struct ComicLibrary: Identifiable, Hashable, Codable, Sendable {
    public var id: Int64
    public var name: String
    public var rootPath: String
    public var uuid: String
    public var createdAt: Int64

    public init(id: Int64 = 0, name: String, rootPath: String, uuid: String = UUID().uuidString, createdAt: Int64 = Int64(Date().timeIntervalSince1970)) {
        self.id = id
        self.name = name
        self.rootPath = rootPath
        self.uuid = uuid
        self.createdAt = createdAt
    }
}

public struct ComicMetadata: Hashable, Codable, Sendable {
    public var title: String
    public var series: String
    public var number: String
    public var volume: String
    public var publisher: String
    public var writer: String
    public var artist: String
    public var penciller: String
    public var inker: String
    public var colorist: String
    public var letterer: String
    public var coverArtist: String
    public var editor: String
    public var genre: String
    public var publicationDate: String
    public var synopsis: String
    public var storyArc: String
    public var characters: String
    public var tags: String
    public var notes: String
    public var comicVineID: String

    public init(
        title: String = "",
        series: String = "",
        number: String = "",
        volume: String = "",
        publisher: String = "",
        writer: String = "",
        artist: String = "",
        penciller: String = "",
        inker: String = "",
        colorist: String = "",
        letterer: String = "",
        coverArtist: String = "",
        editor: String = "",
        genre: String = "",
        publicationDate: String = "",
        synopsis: String = "",
        storyArc: String = "",
        characters: String = "",
        tags: String = "",
        notes: String = "",
        comicVineID: String = ""
    ) {
        self.title = title
        self.series = series
        self.number = number
        self.volume = volume
        self.publisher = publisher
        self.writer = writer
        self.artist = artist
        self.penciller = penciller
        self.inker = inker
        self.colorist = colorist
        self.letterer = letterer
        self.coverArtist = coverArtist
        self.editor = editor
        self.genre = genre
        self.publicationDate = publicationDate
        self.synopsis = synopsis
        self.storyArc = storyArc
        self.characters = characters
        self.tags = tags
        self.notes = notes
        self.comicVineID = comicVineID
    }
}

public struct Comic: Identifiable, Hashable, Codable, Sendable {
    public var id: Int64
    public var libraryId: Int64
    public var fileName: String
    public var filePath: String
    public var fileSize: Int64
    public var hash: String
    public var fileType: ComicFileType
    public var numPages: Int
    public var currentPage: Int
    public var isRead: Bool
    public var hasBeenOpened: Bool
    public var isFavorite: Bool
    public var rating: Double
    public var bookmark1: Int
    public var bookmark2: Int
    public var bookmark3: Int
    public var brightness: Double
    public var contrast: Double
    public var gamma: Double
    public var addedAt: Int64
    public var lastOpenedAt: Int64
    public var coverPath: String
    public var metadata: ComicMetadata

    public init(
        id: Int64 = 0,
        libraryId: Int64 = 1,
        fileName: String,
        filePath: String,
        fileSize: Int64 = 0,
        hash: String = "",
        fileType: ComicFileType = .comic,
        numPages: Int = 0,
        currentPage: Int = 1,
        isRead: Bool = false,
        hasBeenOpened: Bool = false,
        isFavorite: Bool = false,
        rating: Double = 0,
        bookmark1: Int = -1,
        bookmark2: Int = -1,
        bookmark3: Int = -1,
        brightness: Double = 0,
        contrast: Double = 100,
        gamma: Double = 100,
        addedAt: Int64 = Int64(Date().timeIntervalSince1970),
        lastOpenedAt: Int64 = 0,
        coverPath: String = "",
        metadata: ComicMetadata = ComicMetadata()
    ) {
        self.id = id
        self.libraryId = libraryId
        self.fileName = fileName
        self.filePath = filePath
        self.fileSize = fileSize
        self.hash = hash
        self.fileType = fileType
        self.numPages = numPages
        self.currentPage = currentPage
        self.isRead = isRead
        self.hasBeenOpened = hasBeenOpened
        self.isFavorite = isFavorite
        self.rating = rating
        self.bookmark1 = bookmark1
        self.bookmark2 = bookmark2
        self.bookmark3 = bookmark3
        self.brightness = brightness
        self.contrast = contrast
        self.gamma = gamma
        self.addedAt = addedAt
        self.lastOpenedAt = lastOpenedAt
        self.coverPath = coverPath
        self.metadata = metadata
    }

    public var displayTitle: String {
        if !metadata.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return metadata.title
        }
        if !metadata.series.isEmpty {
            if !metadata.number.isEmpty {
                return "\(metadata.series) #\(metadata.number)"
            }
            return metadata.series
        }
        return (fileName as NSString).deletingPathExtension
    }

    public var progressFraction: Double {
        guard numPages > 0 else { return 0 }
        return min(1.0, max(0.0, Double(currentPage) / Double(numPages)))
    }

    public var bookmarks: [Int] {
        [bookmark1, bookmark2, bookmark3].filter { $0 > 0 }
    }
}

public struct CollectionList: Identifiable, Hashable, Codable, Sendable {
    public var id: Int64
    public var libraryId: Int64
    public var name: String
    public var comicCount: Int

    public init(id: Int64 = 0, libraryId: Int64 = 1, name: String, comicCount: Int = 0) {
        self.id = id
        self.libraryId = libraryId
        self.name = name
        self.comicCount = comicCount
    }
}

public struct LabelTag: Identifiable, Hashable, Codable, Sendable {
    public var id: Int64
    public var libraryId: Int64
    public var name: String
    public var colorHex: String

    public init(id: Int64 = 0, libraryId: Int64 = 1, name: String, colorHex: String = "#FFD84D") {
        self.id = id
        self.libraryId = libraryId
        self.name = name
        self.colorHex = colorHex
    }
}

public struct ComicWindowPayload: Hashable, Codable, Sendable {
    public var comicId: Int64
    public var remoteServerURL: String?
    public var remoteLibraryId: String?
    public var remoteComicId: String?

    public init(comicId: Int64, remoteServerURL: String? = nil, remoteLibraryId: String? = nil, remoteComicId: String? = nil) {
        self.comicId = comicId
        self.remoteServerURL = remoteServerURL
        self.remoteLibraryId = remoteLibraryId
        self.remoteComicId = remoteComicId
    }
}
