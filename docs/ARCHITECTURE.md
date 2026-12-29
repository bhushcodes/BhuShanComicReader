# Architecture Documentation — YACReader Neo-Brutalism Edition

## 1. Overview

This project recreates **YACReader** and **YACReaderLibrary** as two native applications sharing the same domain model, reading engine semantics, YACReaderLibraryServer `/v2` protocol compatibility, and Neo-Brutalism design language:

- **macOS Desktop App** (`macos/YACReaderNeo/`): Native Swift 6 / SwiftUI + AppKit application using `PDFKit`, `CoreImage`, `ImageIO`, `SQLite3`, and `libarchive` (`/usr/bin/bsdtar`) + native random-access `zlib` ZIP reader.
- **Android App** (`android/`): Native Kotlin / Jetpack Compose + Material 3 application using `Room` (SQLite), `PdfRenderer`, `BitmapFactory`/`ImageDecoder`, `java.util.zip.ZipFile`, `Apache Commons Compress` + `XZ`, `junrar`, and `OkHttp`.

---

## 2. Layered Architecture (Both Platforms)

Both codebases strictly separate concerns into 8 layers, mirroring YACReader's modular separation (`common`, `compressed_archive`, `db`, `server`, `YACReader`, `YACReaderLibrary`):

1. **Design System (`Theme` / `NeoBrutalism`)**
   - Light & Dark palettes (`#F5F0E8` / `#121212` background, `#FFD84D` primary, `#FF6B6B` secondary, `#A8E6CF` accent, `#7AA7FF` blue, `#171717` borders, hard non-blurred offset shadows).
2. **Archive & Format Engine (`ArchiveEngine`)**
   - Unified `ComicArchive` abstraction:
     - `ZipArchiveReader`: random-access Central Directory + per-entry `inflate` stream (no full-archive memory load).
     - `ProcessArchiveReader` (macOS `bsdtar`) / `CommonsCompressReader` + `JunrarReader` (Android): on-demand entry listing & single-entry extraction for `CB7`/`7Z`, `CBT`/`TAR`, `CBR`/`RAR`.
     - `PdfComicReader`: `PDFKit` (macOS) / `PdfRenderer` (Android) page-by-page rasterization.
     - `FolderComicReader`: sorted image directory traversal (`qnaturalsorting` equivalent).
   - `ComicInfoXmlParser`: parses embedded `ComicInfo.xml` metadata during scan/import.
3. **Reading Engine (`ReaderEngine`)**
   - `PageCache` (LRU memory cache with background prefetching of adjacent pages).
   - `DoublePageLayout`: classifies pages (`Portrait` vs `Wide`), pairs portrait spreads, respects `coverIsSinglePage`, supports `offsetDoublePage` (`±1`), and `mangaMode` (RTL).
   - `ContinuousScroll` mode: lazy vertical page strip with viewport anchor preservation.
   - `FitMode`: `FullPage`, `ToWidth`, `ToHeight`, `FullRes` + `enlargeImages` + `zoom` (`0.3x–5.0x`).
   - `ImageFilterPipeline`: real-time brightness, contrast, gamma, and rotation (`0/90/180/270`).
   - `Bookmarks` (3 user slots + automatic `lastPage`).
4. **Storage & Database (`LibraryDatabase`)**
   - Local SQLite / Room schema modeled after YACReaderLibrary `10.5.3`:
     - `libraries`, `folders`, `comics`, `comic_info`, `collections` (`reading_list`), `collection_entries`, `labels`, `label_entries`.
   - Tracks `hash` (duplicate detection), `currentPage`, `numPages`, `read`, `hasBeenOpened`, `lastTimeOpened`, `isFavorite`, `rating`, `bookmark1..3`, `brightness`, `contrast`, `gamma`, and `serverSyncId`.
5. **Library Management & Scanner (`LibraryManager`)**
   - Async folder/file scanner with progress reporting and cancellation.
   - Cover thumbnail extractor & disk cache (JPEG/WebP thumbnails).
   - Search, multi-criteria sorting, filtering, duplicate detection, and safe file deletion.
6. **Networking & YACReaderLibraryServer Client (`SyncClient`)**
   - Compatible with `YACReaderLibraryServer` `/v2` REST API:
     - `GET /v2/version`
     - `GET /v2/libraries`
     - `GET /v2/library/{id}/folder/{folderId}/content`
     - `GET /v2/library/{id}/cover/{hash}`
     - `GET /v2/library/{id}/comic/{comicId}/remote` & `/page/{page}/remote`
     - `POST /v2/library/{id}/comic/{comicId}/update`
     - `POST /v2/sync`
7. **Settings (`SettingsStore`)**
   - Persists theme (Light/Dark/System), default reading mode, fit mode, manga RTL, enlarge images, book-fold shadow, page info overlay, and server connection profiles.
8. **UI Layer (`Views` / `Screens`)**
   - **macOS**: `NavigationSplitView` sidebar (8 sections: Home, Comic Library, Collections, Recently Read, Favorites, Reading History, Downloads / Imported Files, Settings), Neo-Brutalist Dashboard, Grid/List views, Inspector/Metadata Editor, Multi-window Reader, Drag & Drop, Keyboard Shortcuts.
   - **Android**: Material 3 + Neo-Brutalist Top Bar, Bottom Navigation / Tablet Navigation Rail, Continue Reading carousel, Recently Added grid, Floating Import button, Edge-to-edge Gesture Reader with pinch-to-zoom, tap zones, and hardware back support.
