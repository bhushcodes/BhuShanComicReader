# BhuShanComicReader — Neo-Brutalism Edition (macOS & Android)

<p align="center">
  <img src="https://media.giphy.com/media/JIX9t2j0ZTN9S/giphy.gif" width="180" alt="Coding Cat" />
  &nbsp;&nbsp;
  <img src="https://media.giphy.com/media/vFKqnCdLPNOKc/giphy.gif" width="180" alt="Reading Cat" />
</p>

## Links & Connect

<p align="left">
  <a href="https://bhushcodes.github.io/bhushancomicreaderwebsite/">
    <img src="https://img.shields.io/badge/Official%20Website-bhushcodes.github.io-FFD84D?style=for-the-badge&logo=googlechrome&logoColor=171717" alt="Official Website" />
  </a>
  <a href="https://instagram.com/bhushverse">
    <img src="https://img.shields.io/badge/Instagram-@bhushverse-FF49B0?style=for-the-badge&logo=instagram&logoColor=white" alt="Instagram @bhushverse" />
  </a>
  <a href="https://github.com/bhushcodes">
    <img src="https://img.shields.io/badge/GitHub-@bhushcodes-171717?style=for-the-badge&logo=github&logoColor=white" alt="GitHub @bhushcodes" />
  </a>
  <a href="https://github.com/bhushcodes/BhuShanComicReader">
    <img src="https://img.shields.io/badge/Repo-BhuShanComicReader-7AA7FF?style=for-the-badge&logo=github&logoColor=171717" alt="GitHub Repo" />
  </a>
  <a href="https://github.com/bhushcodes/BhuShanComicReader/releases/latest">
    <img src="https://img.shields.io/badge/macOS-.DMG-A8E6CF?style=for-the-badge&logo=apple&logoColor=171717" alt="Download macOS DMG" />
  </a>
  <a href="https://github.com/bhushcodes/BhuShanComicReader/releases/latest">
    <img src="https://img.shields.io/badge/Android-.APK-9EFF00?style=for-the-badge&logo=android&logoColor=171717" alt="Download Android APK" />
  </a>
</p>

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
