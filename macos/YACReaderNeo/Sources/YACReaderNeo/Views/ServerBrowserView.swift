import SwiftUI
import YACReaderNeoCore

struct ServerBrowserView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    let onOpenRemote: (String, String, String) -> Void

    @AppStorage("yacServerURL") private var serverURL: String = "http://localhost:8080"
    @State private var serverVersion: String = ""
    @State private var libraries: [RemoteLibraryInfo] = []
    @State private var selectedLibrary: RemoteLibraryInfo?
    @State private var folderStack: [String] = ["1"]
    @State private var items: [RemoteFolderItem] = []
    @State private var statusMessage: String = ""
    @State private var isLoading: Bool = false

    private let client = YACReaderServerClient()

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        VStack(spacing: 0) {
            // Connection Bar
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("YACREADERLIBRARY SERVER")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(palette.text)
                    if !serverVersion.isEmpty {
                        Text("v\(serverVersion)")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(Color(hex: "#171717"))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.accent)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))
                    }
                    Spacer()
                    if !statusMessage.isEmpty {
                        Text(statusMessage)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.mutedText)
                    }
                }

                HStack(spacing: 10) {
                    TextField("http://192.168.1.10:8080", text: $serverURL)
                        .textFieldStyle(.plain)
                        .padding(8)
                        .background(palette.card)
                        .overlay(Rectangle().stroke(palette.border, lineWidth: 2))

                    Button("CONNECT") { Task { await connect() } }
                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary))

                    if folderStack.count > 1 {
                        Button("BACK") {
                            folderStack.removeLast()
                            Task { await loadCurrentFolder() }
                        }
                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text))
                    }
                }
            }
            .padding(18)
            .background(palette.surfaceAlt)
            .overlay(Rectangle().frame(height: 2.5).foregroundStyle(palette.border), alignment: .bottom)

            if isLoading {
                ProgressView("Connecting to YACReaderLibraryServer...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if libraries.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "server.rack")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(palette.mutedText)
                    Text("CONNECT TO A YACREADERLIBRARY SERVER")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                    Text("Browse remote libraries, stream pages over /v2, or download comics for offline reading.")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.mutedText)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    // Remote Libraries Sidebar
                    List(libraries, selection: $selectedLibrary) { lib in
                        Text(lib.name)
                            .font(.system(size: 13, weight: .bold))
                            .tag(lib)
                    }
                    .frame(width: 220)
                    .onChange(of: selectedLibrary) { _, newLib in
                        if newLib != nil {
                            folderStack = ["1"]
                            Task { await loadCurrentFolder() }
                        }
                    }

                    Divider()

                    // Remote Folder / Comics List
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(items) { item in
                                HStack(spacing: 12) {
                                    Image(systemName: item.isFolder ? "folder.fill" : "book.fill")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(item.isFolder ? palette.primary : palette.blue)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(palette.text)
                                        if !item.isFolder {
                                            Text("\(item.numPages) pages • Page \(item.currentPage)")
                                                .font(.system(size: 11, design: .monospaced))
                                                .foregroundStyle(palette.mutedText)
                                        }
                                    }

                                    Spacer()

                                    if item.isFolder {
                                        Button("OPEN") {
                                            folderStack.append(item.id)
                                            Task { await loadCurrentFolder() }
                                        }
                                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.accent, compact: true))
                                    } else if let lib = selectedLibrary {
                                        Button("STREAM") {
                                            onOpenRemote(serverURL, lib.id, item.id)
                                        }
                                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))

                                        Button("DOWNLOAD") {
                                            Task { await download(item: item, libId: lib.id) }
                                        }
                                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.blue, compact: true))
                                    }
                                }
                                .padding(12)
                                .neoCard(cornerRadius: 6, borderWidth: 2, shadowOffset: 3)
                            }
                        }
                        .padding(16)
                    }
                }
            }
        }
        .background(palette.background)
    }

    private func connect() async {
        isLoading = true
        statusMessage = ""
        defer { isLoading = false }
        do {
            let ver = try await client.fetchServerVersion(baseURL: serverURL)
            let libs = try await client.fetchLibraries(baseURL: serverURL)
            self.serverVersion = ver
            self.libraries = libs
            if let first = libs.first {
                self.selectedLibrary = first
                self.folderStack = ["1"]
                self.items = try await client.fetchFolderContent(baseURL: serverURL, libraryId: first.id, folderId: "1")
            }
            statusMessage = "Connected (\(libs.count) libraries)"
        } catch {
            statusMessage = "Connection failed: \(error.localizedDescription)"
        }
    }

    private func loadCurrentFolder() async {
        guard let lib = selectedLibrary, let folderId = folderStack.last else { return }
        do {
            self.items = try await client.fetchFolderContent(baseURL: serverURL, libraryId: lib.id, folderId: folderId)
        } catch {
            statusMessage = "Failed to load folder: \(error.localizedDescription)"
        }
    }

    private func download(item: RemoteFolderItem, libId: String) async {
        statusMessage = "Downloading \(item.name)..."
        do {
            let localURL = try await client.downloadComicFile(
                baseURL: serverURL,
                libraryId: libId,
                comicId: item.id,
                fileName: item.name,
                to: library.downloadsDirectory
            )
            library.importURLs([localURL])
            statusMessage = "Downloaded \(item.name) to local library"
        } catch {
            statusMessage = "Download failed: \(error.localizedDescription)"
        }
    }
}
