import SwiftUI
import YACReaderNeoCore

struct LibraryGridView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    let title: String
    let fixedComics: [Comic]?
    let onOpen: (Comic) -> Void
    let onOpenNewWindow: (Comic) -> Void
    let onEditMetadata: (Comic) -> Void
    let onImportFiles: () -> Void
    let onImportFolder: () -> Void

    @State private var searchText = ""
    @State private var filter: FilterOption = .all
    @State private var sort: SortOption = .recentlyAdded
    @State private var showDuplicatesSheet = false
    @State private var comicPendingTrash: Comic?

    var displayedComics: [Comic] {
        if let fixed = fixedComics {
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if q.isEmpty { return fixed }
            return fixed.filter { $0.displayTitle.lowercased().contains(q) || $0.metadata.series.lowercased().contains(q) }
        }
        return library.filteredComics(search: searchText, filter: filter, sort: sort)
    }

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        VStack(spacing: 0) {
            // Top Toolbar
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Text(title.uppercased())
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundStyle(palette.text)

                    Text("\(displayedComics.count)")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(Color(hex: "#171717"))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(palette.primary)
                        .overlay(Rectangle().stroke(palette.border, lineWidth: 2))

                    Spacer()

                    Button("DUPLICATES") { showDuplicatesSheet = true }
                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))

                    Button("IMPORT", action: onImportFiles)
                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))

                    Button("SCAN FOLDER", action: onImportFolder)
                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.blue, compact: true))
                }

                HStack(spacing: 10) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .bold))
                        TextField("Search title, series, writer, publisher, tags...", text: $searchText)
                            .textFieldStyle(.plain)
                    }
                    .padding(8)
                    .background(palette.card)
                    .overlay(Rectangle().stroke(palette.border, lineWidth: 2))

                    if fixedComics == nil {
                        Picker("Filter", selection: $filter) {
                            ForEach(FilterOption.allCases, id: \.self) { opt in
                                Text(opt.rawValue).tag(opt)
                            }
                        }
                        .frame(width: 130)

                        Picker("Sort", selection: $sort) {
                            ForEach(SortOption.allCases, id: \.self) { opt in
                                Text(opt.rawValue).tag(opt)
                            }
                        }
                        .frame(width: 165)
                    }
                }
            }
            .padding(18)
            .background(palette.surfaceAlt)
            .overlay(Rectangle().frame(height: 2.5).foregroundStyle(palette.border), alignment: .bottom)

            if displayedComics.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(palette.mutedText)
                    Text("NO MATCHING COMICS")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(palette.text)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170, maximum: 210), spacing: 18)], spacing: 18) {
                        ForEach(displayedComics) { comic in
                            ComicCardView(
                                comic: comic,
                                onOpen: onOpen,
                                onOpenNewWindow: onOpenNewWindow,
                                onEditMetadata: onEditMetadata,
                                onRequestDeleteFile: { comicPendingTrash = $0 }
                            )
                        }
                    }
                    .padding(20)
                }
            }
        }
        .background(palette.background)
        .sheet(isPresented: $showDuplicatesSheet) {
            DuplicatesSheetView()
                .environmentObject(library)
        }
        .alert("Move Comic to Trash?", isPresented: Binding(
            get: { comicPendingTrash != nil },
            set: { if !$0 { comicPendingTrash = nil } }
        )) {
            Button("Move to Trash", role: .destructive) {
                if let c = comicPendingTrash {
                    library.deleteComicFile(c)
                }
                comicPendingTrash = nil
            }
            Button("Cancel", role: .cancel) { comicPendingTrash = nil }
        } message: {
            Text("This will move \"\(comicPendingTrash?.fileName ?? "")\" to the macOS Trash and remove it from your library.")
        }
    }
}

struct DuplicatesSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)
        let groups = library.duplicateGroups()

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("DUPLICATE DETECTION")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                Spacer()
                Button("CLOSE") { dismiss() }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))
            }

            if groups.isEmpty {
                Text("No duplicate comic files detected in this library.")
                    .foregroundStyle(palette.mutedText)
                    .padding(.vertical, 24)
            } else {
                List {
                    ForEach(Array(groups.enumerated()), id: \.offset) { idx, group in
                        Section("Duplicate Group \(idx + 1) (\(group.count) files)") {
                            ForEach(group) { comic in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(comic.displayTitle).bold()
                                        Text(comic.filePath).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Remove") { library.removeFromLibrary(comic) }
                                    Button("Trash", role: .destructive) { library.deleteComicFile(comic) }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 560, height: 420)
        .background(palette.background)
    }
}
