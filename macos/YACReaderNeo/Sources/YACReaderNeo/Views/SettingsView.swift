import SwiftUI
import YACReaderNeoCore

struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    @State private var newLibraryName = ""

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("SETTINGS")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(palette.text)

                // Appearance
                VStack(alignment: .leading, spacing: 12) {
                    Text("APPEARANCE")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                    Picker("Theme", selection: $library.themePreference) {
                        ForEach(ThemePreference.allCases, id: \.self) { t in
                            Text(t.displayName).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(16)
                .neoCard()

                // Reader Defaults
                VStack(alignment: .leading, spacing: 12) {
                    Text("COMIC READING ENGINE")
                        .font(.system(size: 13, weight: .black, design: .monospaced))

                    Picker("Default Reading Mode", selection: $library.defaultReadingMode) {
                        ForEach(ReadingMode.allCases, id: \.self) { m in
                            Text(m.displayName).tag(m)
                        }
                    }

                    Picker("Default Page Fit", selection: $library.defaultFitMode) {
                        ForEach(FitMode.allCases, id: \.self) { f in
                            Text(f.displayName).tag(f)
                        }
                    }

                    Toggle("Enlarge images smaller than viewport", isOn: $library.enlargeSmallImages)
                    Toggle("Double-page book fold seam shadow", isOn: $library.showBookFoldShadow)
                    Toggle("Show cover as single page in double-page mode", isOn: $library.coverIsSinglePage)
                    Toggle("Show page info & clock overlay", isOn: $library.showPageInfoOverlay)
                }
                .padding(16)
                .neoCard()

                // Libraries Management
                VStack(alignment: .leading, spacing: 12) {
                    Text("LIBRARIES")
                        .font(.system(size: 13, weight: .black, design: .monospaced))

                    ForEach(library.libraries) { lib in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(lib.name).font(.system(size: 14, weight: .bold))
                                Text(lib.rootPath).font(.caption).foregroundStyle(palette.mutedText)
                            }
                            Spacer()
                            if library.activeLibrary?.id == lib.id {
                                Text("ACTIVE")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundStyle(Color(hex: "#171717"))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(palette.accent)
                                    .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))
                            } else {
                                Button("SWITCH") { library.selectLibrary(lib) }
                                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        TextField("New library name...", text: $newLibraryName)
                            .textFieldStyle(.plain)
                            .padding(8)
                            .background(palette.card)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 2))

                        Button("CREATE LIBRARY") {
                            guard !newLibraryName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!.path
                            library.createNewLibrary(name: newLibraryName, rootPath: (docs as NSString).appendingPathComponent(newLibraryName))
                            newLibraryName = ""
                        }
                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.blue, compact: true))
                    }
                }
                .padding(16)
                .neoCard()

                // Supported Formats & License
                VStack(alignment: .leading, spacing: 8) {
                    Text("SUPPORTED FORMATS & ATTRIBUTION")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                    Text("Formats: CBZ, ZIP, CBR, RAR, CB7, 7Z, CBT, TAR, PDF (PDFKit), EPUB (images), Image Folders, JPG/JPEG, PNG, WebP, GIF, TIFF, BMP.")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.mutedText)
                    Text("Inspired by and functionally based on YACReader (GPL v3) by Luis Ángel San Martín Rodríguez.")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.mutedText)
                }
                .padding(16)
                .neoCard()
            }
            .padding(24)
        }
        .background(palette.background)
    }
}
