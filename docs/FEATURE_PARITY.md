# YACReader Neo-Brutalism Edition — Feature Parity Checklist

This checklist maps every major feature in the reference `YACReader/yacreader` repository (`YACReader` desktop viewer, `YACReaderLibrary` desktop manager, and `YACReaderLibrary/server` HTTP API) to our native **macOS** (`macos/YACReaderNeo`) and **Android** (`android/`) applications.

Status legend:
- **Implemented**: Fully functional end-to-end with real data and UI.
- **Partially implemented**: Core workflow works; specific sub-options or edge cases are scoped/noted.
- **Not implemented**: Not built in this release.
- **Not applicable**: Desktop/platform-specific behavior that does not apply to the target platform.

---

## 1. Comic Reading Engine (`YACReader`)

| Feature | Reference (`YACReader`) | macOS App | Android App | Notes |
|---|---|---|---|---|
| Single-Page Mode | `Viewer` + `Render` | Implemented | Implemented | Default reading mode |
| Double-Page Mode (wide-page & cover-SP aware) | `DoublePageLayout` + `DoublePageNavigator` | Implemented | Implemented | Pairs portrait pages; wide spreads shown alone |
| Double-Page Pairing Offset (`Shift` left/right) | `offsetDoublePageToTheLeft/Right` | Implemented | Implemented | Shifts pairing by 1 page |
| Book-Fold Seam Shadow | `ComicPageLabel::setBookFoldShadow` | Implemented | Implemented | Optional subtle center seam shadow in double-page mode |
| Manga / Right-to-Left Mode | `doubleMangaPage`, reversed nav | Implemented | Implemented | Reverses prev/next, double-page order, and GoTo flow |
| Continuous Vertical Scroll Mode | `ContinuousViewModel` + `ContinuousPageWidget` | Implemented | Implemented | Lazy-loaded vertical webtoon/comic strip |
| Fit to Page (`FullPage`) | `FitMode::FullPage` | Implemented | Implemented | Fits whole page in viewport |
| Fit to Width | `FitMode::ToWidth` | Implemented | Implemented | Scales page to viewport width |
| Fit to Height | `FitMode::ToHeight` | Implemented | Implemented | Scales page to viewport height |
| Original / Full Resolution (`1:1`) | `FitMode::FullRes` | Implemented | Implemented | 1:1 pixel viewing with pan/scroll |
| Enlarge Small Images Toggle | `ENLARGE_IMAGES` | Implemented | Implemented | Controls upscaling in Fit Width/Height |
| Zoom In / Out / Reset (`30%–500%`) | `Viewer::zoom`, `YACReaderSlider` | Implemented | Implemented | Slider, keyboard shortcuts, and reset |
| Pinch-to-Zoom & Trackpad Zoom | `Qt::PinchGesture` / `wheelEventZoom` | Implemented | Implemented | Native trackpad/pinch gestures |
| Magnifying Glass / Loupe | `MagnifyingGlass` (`Z`, size/zoom) | Implemented | Not applicable | Desktop cursor loupe; Android uses pinch-to-zoom |
| Page Rotation (`0°/90°/180°/270°`) | `rotateLeft` / `rotateRight` | Implemented | Implemented | Per-session rotation |
| Image Adjustments (Brightness, Contrast, Gamma) | `ImageFilter` subclasses + per-comic persistence | Implemented | Implemented | CoreImage (macOS) / ColorMatrix (Android), persisted per comic |
| Go To Page Dialog | `GoToDialog` (`G`) | Implemented | Implemented | Numeric jump with validation |
| Page Thumbnail Flow / Scrubber | `GoToFlowWidget` (`S`) | Implemented | Implemented | Horizontal thumbnail strip with RTL support |
| Bookmarks (up to 3 + Last Page) | `BookmarksDialog` (`M`, `Cmd/Ctrl+M`) | Implemented | Implemented | 3 user bookmarks + automatic last page |
| Resume from Last Page | `currentPage` / `BookmarksList` | Implemented | Implemented | Auto-resumes at last read page |
| Full-Screen / Edge-to-Edge Mode | `toggleFullScreen` (`F`) | Implemented | Implemented | macOS native fullscreen; Android immersive edge-to-edge |
| Page Info Overlay & Clock | `PageLabelWidget` | Implemented | Implemented | Shows current page / total + optional time |
| Mouse Navigation Modes | `Normal`, `LeftRightNavigation`, `HotAreas` | Implemented | Not applicable | Android uses tap zones + swipe gestures |
| Gesture / Tap-Zone Navigation | Touch swipe & tap zones | Not applicable | Implemented | Left/right/center tap zones + swipe |
| Dictionary / TTS Translator Overlay | `YACReaderTranslator` (`T`) | Not implemented | Not applicable | Deferred; OS lookup available on macOS |
| Extract / Save Current Page Image | `SAVE_IMAGE_ACTION_Y` | Implemented | Implemented | Export current page to PNG/JPG |

---

## 2. File Format Support (`compressed_archive`, `common/comic.cpp`, `pdf_comic.mm`)

| Format | Reference | macOS App | Android App | Implementation |
|---|---|---|---|---|
| CBZ / ZIP | `7zip` / `libarchive` | Implemented | Implemented | Native random-access ZIP reader (`zlib` / `ZipFile`) |
| CBR / RAR | `7zip` / `unarr` | Implemented | Partially implemented | macOS: `bsdtar` (`libarchive`); Android: `junrar` (RAR4; RAR5 noted in Known Limitations) |
| CB7 / 7Z | `7zip` / `libarchive` | Implemented | Implemented | macOS: `bsdtar` (`libarchive`); Android: `commons-compress` + `xz` |
| CBT / TAR | `7zip` / `libarchive` | Implemented | Implemented | macOS: `bsdtar` (`libarchive`); Android: `commons-compress` |
| PDF | `PDFKit` (macOS) | Implemented | Implemented | macOS: `PDFKit`; Android: `PdfRenderer` |
| Image Folders | `FolderComic` | Implemented | Implemented | Recursive/sorted image directory loading |
| JPG / JPEG / PNG / WebP / GIF / BMP | `QImageReader` | Implemented | Implemented | Native ImageIO / BitmapFactory + ImageDecoder |
| EPUB (comic images) | `epub_page_index` | Partially implemented | Partially implemented | Extracts image entries from EPUB ZIP container in natural order |

---

## 3. Library Management & Organization (`YACReaderLibrary`)

| Feature | Reference (`YACReaderLibrary`) | macOS App | Android App | Notes |
|---|---|---|---|---|
| Multiple Comic Libraries | `YACReaderLibraries` | Implemented | Implemented | Create, switch, rename, remove libraries |
| Import Comic Files & Folders | Add/scan folder | Implemented | Implemented | File picker, folder picker, drag-and-drop (macOS) |
| Background Library Scanning | `LibraryCreator` / `LocalLibraryScanner` | Implemented | Implemented | Async scanning with progress & cancellation |
| Cover Extraction & Caching | `cover_utils` | Implemented | Implemented | Extracts first/cover page thumbnail to local cache |
| Duplicate Detection | Hash-based (`comic_info.hash`) | Implemented | Implemented | SHA-1/content hash deduplication & detection |
| Search & Field Queries | `search_field_registry` + `query_parser` | Implemented | Implemented | Text search + field filters (series, writer, read, etc.) |
| Sorting & Filtering | `ComicModel` / `QSortFilterProxyModel` | Implemented | Implemented | Sort by title, series, number, added, last opened, rating |
| Collections / Reading Lists | `reading_list` + `reading_list_entry` | Implemented | Implemented | Create, rename, reorder, add/remove comics |
| Favorites | `default_reading_list` (`Favorites`) | Implemented | Implemented | Toggle favorite status & dedicated Favorites view |
| Recently Read & Reading History | `lastTimeOpened`, `hasBeenOpened`, `read` | Implemented | Implemented | Continue Reading, Recently Read, full history |
| Labels / Tags | `label` + `label_entry` | Implemented | Implemented | Color-coded custom labels |
| Remove from Library / Delete Files | Remove vs Trash/Delete with confirmation | Implemented | Implemented | Explicit confirmation dialog before file deletion |
| CBL Import / Export | `cbl/` XML & JSON | Partially implemented | Not implemented | XML `.cbl` import/export on macOS |
| ComicVine Online Scraper | `comic_vine/` | Not implemented | Not implemented | Requires user API key; local `ComicInfo.xml` & manual editor supported |

---

## 4. Metadata (`DescriptiveComicMetadata`, `ComicInfo.xml`)

| Feature | Reference | macOS App | Android App | Notes |
|---|---|---|---|---|
| Core Metadata (Title, Series, Number, Volume, Publisher, Writer, Artist, Genre, Date, Description/Synopsis, Cover) | `DescriptiveComicMetadata` | Implemented | Implemented | Full schema & UI support |
| Extended Credits (Penciller, Inker, Colorist, Letterer, CoverArtist, Editor, StoryArc, Characters, Tags, Rating) | `DescriptiveComicMetadata` | Implemented | Implemented | Stored in SQLite/Room and editable |
| `ComicInfo.xml` Parsing on Import | `xml_info_parser.cpp` | Implemented | Implemented | Auto-parses embedded `ComicInfo.xml` from archives |
| Metadata Editing | `PropertiesDialog` | Implemented | Implemented | Edit & persist metadata in local DB |

---

## 5. Server Connectivity & Sync (`YACReaderLibrary/server`)

| Feature | Reference (`server/controllers/v2`) | macOS App | Android App | Notes |
|---|---|---|---|---|
| Connect to YACReaderLibrary Server | `YACReaderHttpServer` (`/v2/...`) | Implemented | Implemented | Configure host/port, test `/v2/version`, browse libraries |
| Remote Library & Folder Browsing | `/v2/libraries`, `/v2/library/{id}/folder/{id}/content` | Implemented | Implemented | Browse remote folders, covers, and comic metadata |
| Remote Comic Streaming / Page Fetch | `/v2/library/{id}/comic/{id}/remote`, `/page/{n}/remote` | Implemented | Implemented | Read comics directly from YACReaderLibraryServer |
| Comic Downloading from Server | `/v2/library/{id}/comic/{id}`, `/page/{n}` or `/v3/.../file` | Implemented | Implemented | Download remote comics to local library |
| Reading Progress Sync | `/v2/sync`, `/v2/library/{id}/comic/{id}/update` | Implemented | Implemented | Bidirectional progress, read status, rating, and image filters |

---

## 6. Platform Integration & Neo-Brutalism UI

| Feature | macOS App | Android App | Notes |
|---|---|---|---|
| Neo-Brutalism Design System (Light & Dark) | Implemented | Implemented | `#F5F0E8`, `#FFD84D`, `#FF6B6B`, `#A8E6CF`, `#7AA7FF`, `#171717` hard borders & offset shadows |
| Native Navigation | Implemented | Implemented | macOS Sidebar + Top Bar + Shortcuts; Android Bottom Nav + Top Bar + Back button |
| Multi-Window Support | Implemented | Not applicable | macOS supports opening multiple reader/library windows |
| Drag-and-Drop Import | Implemented | Not applicable | macOS supports dropping files/folders onto library & viewer |
| Tablet & Phone Responsive Layouts | Not applicable | Implemented | Adaptive grid columns & rail/bottom bar on Android |
