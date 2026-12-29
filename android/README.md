# YACReader Neo — Android App

Native Android comic and manga reader built with **Kotlin**, **Jetpack Compose**, **Material 3**, **Room (SQLite)**, **PdfRenderer**, **Apache Commons Compress**, **junrar**, and **OkHttp**, styled with a **Neo-Brutalism** design system.

## Features

- **Adaptive Navigation**: Bottom Navigation on phones and Navigation Rail on tablets (`>= 600dp`), plus Floating Import Button.
- **Neo-Brutalist UI**: Light (`#F5F0E8`) & Dark (`#141414`) themes with `#FFD84D` primary, `#FF6B6B` secondary, `#A8E6CF` accent, `#7AA7FF` blue, thick `#171717` borders, and hard offset shadows.
- **Edge-to-Edge Gesture Reader**:
  - Single Page, Double Page (wide-spread & cover-SP aware, shift spread), Manga RTL, and Continuous Vertical Scroll.
  - Fit Page, Fit Width, Fit Height, Original 1:1, Pinch-to-Zoom, Double-Tap Zoom, Tap-Zone Navigation.
  - Brightness & Contrast (`ColorMatrix`), Rotation (`90°`), 3 Bookmarks + Last Page, Go To Page, Page Thumbnail Scrubber, and Hardware Back Button support.
- **Supported Formats**: `CBZ`, `ZIP`, `CBR` (RAR4), `CB7`, `7Z`, `CBT`, `TAR`, `PDF` (`PdfRenderer`), `EPUB` (images), Image Folders, `JPG`/`JPEG`, `PNG`, `WebP`, `GIF`, `BMP`.
- **Library & Server**: SAF file/folder picker import, `ComicInfo.xml` parsing, metadata editor, collections, favorites, duplicate detection, and `YACReaderLibraryServer` `/v2` streaming & downloading.

## Build

```bash
cd android
JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home gradle testDebugUnitTest assembleDebug assembleRelease
```

APKs are output to `android/app/build/outputs/apk/debug/` and `android/app/build/outputs/apk/release/`.
