# BhuShanComicReader — Neo-Brutalism Edition (macOS & Android)

Native **macOS** and **Android** comic and manga reader applications inspired by and functionally based on [YACReader](https://github.com/YACReader/yacreader) (GPL v3), redesigned with a high-contrast **Neo-Brutalism** UI.

<p align="center">
  <img src="https://media.giphy.com/media/JIX9t2j0ZTN9S/giphy.gif" width="180" alt="Coding Cat" />
  &nbsp;&nbsp;
  <img src="https://media.giphy.com/media/vFKqnCdLPNOKc/giphy.gif" width="180" alt="Reading Cat" />
</p>

## Links & Connect

- **Official Website**: [https://bhushcodes.github.io/bhushancomicreaderwebsite/](https://bhushcodes.github.io/bhushancomicreaderwebsite/)
- **Instagram**: [@bhushverse](https://instagram.com/bhushverse)
- **GitHub**: [@bhushcodes](https://github.com/bhushcodes) • [BhuShanComicReader Repo](https://github.com/bhushcodes/BhuShanComicReader)

<details>
<summary>🐱 Click for a bonus comic-reading cat GIF!</summary>
<p align="center">
  <img src="https://media.giphy.com/media/3oriO0OEd9QIDdllqo/giphy.gif" width="240" alt="Happy Cat" />
</p>
</details>

## Projects

- **macOS Desktop App**: [`macos/YACReaderNeo`](file:///Users/bhushanpawar/Desktop/BhuShanComicReader/macos/YACReaderNeo/README.md) — Swift 6, SwiftUI, AppKit, PDFKit, CoreImage, SQLite3, `zlib`, `bsdtar` (`libarchive`).
  - Release `.app`: `macos/YACReaderNeo/dist/YACReaderNeo.app`
  - DMG Installer: `macos/YACReaderNeo/dist/YACReaderNeo.dmg`
- **Android App**: [`android`](file:///Users/bhushanpawar/Desktop/BhuShanComicReader/android/README.md) — Kotlin, Jetpack Compose, Material 3, Room SQLite, `PdfRenderer`, `ZipFile`, Apache Commons Compress, `junrar`, OkHttp.
  - Debug APK: `android/app/build/outputs/apk/debug/app-debug.apk`
  - Release APK: `android/app/build/outputs/apk/release/app-release.apk`

## Documentation

- [Architecture Documentation](file:///Users/bhushanpawar/Desktop/BhuShanComicReader/docs/ARCHITECTURE.md)
- [Feature Parity Checklist](file:///Users/bhushanpawar/Desktop/BhuShanComicReader/docs/FEATURE_PARITY.md)
- [macOS README](file:///Users/bhushanpawar/Desktop/BhuShanComicReader/macos/YACReaderNeo/README.md)
- [Android README](file:///Users/bhushanpawar/Desktop/BhuShanComicReader/android/README.md)

## Supported File Formats

| Format | macOS | Android |
|---|---|---|
| `CBZ` / `ZIP` | Random-access `zlib` | Random-access `java.util.zip.ZipFile` |
| `CBR` / `RAR` | `/usr/bin/bsdtar` (`libarchive`) | `junrar` (RAR4) |
| `CB7` / `7Z` | `/usr/bin/bsdtar` (`libarchive`) | Apache Commons Compress + `xz` |
| `CBT` / `TAR` | `/usr/bin/bsdtar` (`libarchive`) | Apache Commons Compress |
| `PDF` | `PDFKit` | `android.graphics.pdf.PdfRenderer` |
| `EPUB` (comic images) | `ZipArchiveReader` | `ZipFile` |
| Image Folders & `JPG`/`PNG`/`WebP`/`GIF`/`BMP` | Native `ImageIO` / `NSImage` | Native `BitmapFactory` |

## Known Limitations

1. **Android RAR5**: `com.github.junrar:junrar` supports RAR4 and earlier archives; RAR5 `.cbr` files are not supported on Android without native `unrar` JNI bindings. On macOS, `/usr/bin/bsdtar` (`libarchive 3.7.4`) handles both.
2. **ComicVine Online Scraping**: Not included because ComicVine requires a user-provided API key; local `ComicInfo.xml` parsing and manual metadata editing are fully supported.
3. **YACReader Translator / TTS**: Deferred; macOS system dictionary lookup remains available.

## Installation & Build

### macOS
Open `macos/YACReaderNeo/dist/YACReaderNeo.dmg` and drag **YACReader Neo** to **Applications**, or build from source:
```bash
cd macos/YACReaderNeo
swift test
./scripts/package_dmg.sh
```

### Android
Install `android/app/build/outputs/apk/debug/app-debug.apk` (or `release/app-release.apk`) via `adb install`, or build from source:
```bash
cd android
JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home gradle testDebugUnitTest assembleDebug assembleRelease
```

## License & Attribution

Based on the functional design and `/v2` server protocol of **YACReader** by Luis Ángel San Martín Rodríguez under the GNU General Public License v3.0 ([COPYING.txt](file:///Users/bhushanpawar/Desktop/BhuShanComicReader/COPYING.txt)).
