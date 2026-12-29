# YACReader Neo — macOS Desktop App

Native macOS comic and manga reader built with **Swift 6**, **SwiftUI**, **AppKit**, **PDFKit**, **CoreImage**, and **SQLite3**, styled with a **Neo-Brutalism** design system.

## Features

- **8-Section Sidebar**: Home Dashboard, Comic Library, Collections, Recently Read, Favorites, Reading History, Imported & Server, and Settings.
- **Neo-Brutalist UI**: Light (`#F5F0E8`) & Dark (`#141414`) themes with `#FFD84D` primary, `#FF6B6B` secondary, `#A8E6CF` accent, `#7AA7FF` blue, thick `#171717` borders, and hard offset shadows.
- **Reading Engine**:
  - Single Page, Double Page (wide-spread & cover-SP aware, shift offset, book-fold shadow), Manga RTL, and Continuous Vertical Scroll.
  - Fit Page, Fit Width, Fit Height, Original 1:1, Enlarge Small Images toggle, and `30%–500%` Zoom (keyboard, slider, trackpad pinch).
  - Magnifying Glass loupe (`Z`), Brightness/Contrast/Gamma & Rotation (`L`/`R`), 3 Bookmarks + Last Page (`Cmd+M` / `M`), Go To Page (`G`), Thumbnail Strip (`S`), and Fullscreen (`F`).
- **Supported Formats**: `CBZ`, `ZIP`, `CBR`, `RAR`, `CB7`, `7Z`, `CBT`, `TAR`, `PDF`, `EPUB` (images), Image Folders, `JPG`/`JPEG`, `PNG`, `WebP`, `GIF`, `TIFF`, `BMP`.
- **Library & Server**: Drag-and-drop import, native file/folder pickers, `ComicInfo.xml` parsing, metadata editor, duplicate detection, and `YACReaderLibraryServer` `/v2` browsing, streaming, and downloading.

## Build & Package

```bash
cd macos/YACReaderNeo
swift test
swift build -c release
./scripts/package_dmg.sh
```

The release `.app` bundle and `.dmg` are output to `macos/YACReaderNeo/dist/`.
