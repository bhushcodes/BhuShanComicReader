import AppKit
import SwiftUI
import UniformTypeIdentifiers
import YACReaderNeoCore

@main
struct YACReaderNeoApp: App {
    @StateObject private var libraryManager: LibraryManager

    init() {
        let manager = try! LibraryManager()
        _libraryManager = StateObject(wrappedValue: manager)
    }

    var body: some Scene {
        WindowGroup("BhuShanComicReader") {
            MainContentView()
                .environmentObject(libraryManager)
                .preferredColorScheme(preferredScheme)
        }
        .defaultSize(width: 1240, height: 820)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Import Comic Files...") {
                    NotificationCenter.default.post(name: .importFilesRequested, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Scan Comic Folder...") {
                    NotificationCenter.default.post(name: .importFolderRequested, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }
        }

        WindowGroup("Comic Reader", for: ComicWindowPayload.self) { $payload in
            if let payload {
                ReaderView(payload: payload, onClose: nil)
                    .environmentObject(libraryManager)
                    .preferredColorScheme(preferredScheme)
            }
        }
        .defaultSize(width: 1080, height: 780)
    }

    private var preferredScheme: ColorScheme? {
        switch libraryManager.themePreference {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Notification.Name {
    static let importFilesRequested = Notification.Name("YACReaderNeo.importFilesRequested")
    static let importFolderRequested = Notification.Name("YACReaderNeo.importFolderRequested")
}

struct MainContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow
    @EnvironmentObject private var library: LibraryManager

    @State private var selectedSection: LibrarySection = .home
    @State private var activeReaderPayload: ComicWindowPayload?
    @State private var editingComic: Comic?
    @State private var isDropTargeted = false

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        Group {
            if let payload = activeReaderPayload {
                ReaderView(payload: payload) {
                    activeReaderPayload = nil
                }
            } else {
                NavigationSplitView {
                    sidebar(palette: palette)
                } detail: {
                    detailContent(palette: palette)
                }
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
        .overlay {
            if isDropTargeted {
                ZStack {
                    Color.black.opacity(0.45)
                    VStack(spacing: 12) {
                        Image(systemName: "arrow.down.doc.fill")
                            .font(.system(size: 44, weight: .bold))
                        Text("DROP COMICS OR FOLDERS TO IMPORT")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(Color(hex: "#171717"))
                    .padding(32)
                    .neoCard(fill: palette.primary, cornerRadius: 8, borderWidth: 3, shadowOffset: 6)
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if library.isScanning {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(library.scanProgressText)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(hex: "#171717"))
                }
                .padding(12)
                .neoCard(fill: palette.primary, cornerRadius: 6, borderWidth: 2, shadowOffset: 4)
                .padding(18)
            }
        }
        .sheet(item: $editingComic) { comic in
            MetadataEditorView(comic: comic)
                .environmentObject(library)
        }
        .onReceive(NotificationCenter.default.publisher(for: .importFilesRequested)) { _ in
            pickComicFiles()
        }
        .onReceive(NotificationCenter.default.publisher(for: .importFolderRequested)) { _ in
            pickComicFolder()
        }
    }

    private func sidebar(palette: NeoPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("BCR")
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(hex: "#171717"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.primary)
                    .overlay(Rectangle().stroke(palette.border, lineWidth: 2))
                Text("BhuShanComicReader")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(palette.text)
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(LibrarySection.allCases) { section in
                        let isSelected = selectedSection == section
                        Button {
                            selectedSection = section
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: section.systemImage)
                                    .frame(width: 18)
                                Text(section.rawValue.uppercased())
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                Spacer()
                            }
                            .foregroundStyle(isSelected ? Color(hex: "#171717") : palette.text)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(isSelected ? palette.primary : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(isSelected ? palette.border : Color.clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 6) {
                Text("LIBRARY: \(library.activeLibrary?.name ?? "Main")")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.mutedText)
                Text("\(library.comics.count) COMICS")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundStyle(palette.text)
            }
            .padding(14)
        }
        .frame(minWidth: 215)
        .background(palette.surfaceAlt)
    }

    @ViewBuilder
    private func detailContent(palette: NeoPalette) -> some View {
        switch selectedSection {
        case .home:
            DashboardView(
                onOpen: { activeReaderPayload = ComicWindowPayload(comicId: $0.id) },
                onOpenNewWindow: { openWindow(value: ComicWindowPayload(comicId: $0.id)) },
                onEditMetadata: { editingComic = $0 },
                onSelectSection: { selectedSection = $0 },
                onImportFiles: pickComicFiles,
                onImportFolder: pickComicFolder
            )
        case .library:
            LibraryGridView(
                title: "Comic Library",
                fixedComics: nil,
                onOpen: { activeReaderPayload = ComicWindowPayload(comicId: $0.id) },
                onOpenNewWindow: { openWindow(value: ComicWindowPayload(comicId: $0.id)) },
                onEditMetadata: { editingComic = $0 },
                onImportFiles: pickComicFiles,
                onImportFolder: pickComicFolder
            )
        case .collections:
            CollectionsView(
                onOpen: { activeReaderPayload = ComicWindowPayload(comicId: $0.id) },
                onOpenNewWindow: { openWindow(value: ComicWindowPayload(comicId: $0.id)) },
                onEditMetadata: { editingComic = $0 }
            )
        case .recentlyRead:
            LibraryGridView(
                title: "Recently Read",
                fixedComics: library.recentlyReadComics,
                onOpen: { activeReaderPayload = ComicWindowPayload(comicId: $0.id) },
                onOpenNewWindow: { openWindow(value: ComicWindowPayload(comicId: $0.id)) },
                onEditMetadata: { editingComic = $0 },
                onImportFiles: pickComicFiles,
                onImportFolder: pickComicFolder
            )
        case .favorites:
            LibraryGridView(
                title: "Favorites",
                fixedComics: library.favoriteComics,
                onOpen: { activeReaderPayload = ComicWindowPayload(comicId: $0.id) },
                onOpenNewWindow: { openWindow(value: ComicWindowPayload(comicId: $0.id)) },
                onEditMetadata: { editingComic = $0 },
                onImportFiles: pickComicFiles,
                onImportFolder: pickComicFolder
            )
        case .history:
            LibraryGridView(
                title: "Reading History",
                fixedComics: library.recentlyReadComics,
                onOpen: { activeReaderPayload = ComicWindowPayload(comicId: $0.id) },
                onOpenNewWindow: { openWindow(value: ComicWindowPayload(comicId: $0.id)) },
                onEditMetadata: { editingComic = $0 },
                onImportFiles: pickComicFiles,
                onImportFolder: pickComicFolder
            )
        case .imports:
            ServerBrowserView { serverURL, libId, comicId in
                activeReaderPayload = ComicWindowPayload(
                    comicId: 0,
                    remoteServerURL: serverURL,
                    remoteLibraryId: libId,
                    remoteComicId: comicId
                )
            }
        case .settings:
            SettingsView()
        }
    }

    private func pickComicFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.message = "Select comic files (CBZ, CBR, CB7, CBT, PDF, EPUB, Images)"
        if panel.runModal() == .OK {
            library.importURLs(panel.urls)
        }
    }

    private func pickComicFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.message = "Select a folder containing comics or comic page images"
        if panel.runModal() == .OK {
            library.importURLs(panel.urls)
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var urls: [URL] = []
        let group = DispatchGroup()
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                        urls.append(url)
                    } else if let url = item as? URL {
                        urls.append(url)
                    }
                    group.leave()
                }
            }
        }
        group.notify(queue: .main) {
            if !urls.isEmpty {
                library.importURLs(urls)
            }
        }
        return true
    }
}
