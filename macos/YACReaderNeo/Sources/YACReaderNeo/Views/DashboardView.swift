import AppKit
import SwiftUI
import YACReaderNeoCore

struct DashboardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    let onOpen: (Comic) -> Void
    let onOpenNewWindow: (Comic) -> Void
    let onEditMetadata: (Comic) -> Void
    let onSelectSection: (LibrarySection) -> Void
    let onImportFiles: () -> Void
    let onImportFolder: () -> Void

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)
        let featured = library.recentlyReadComics.first ?? library.recentlyAddedComics.first

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(library.activeLibrary?.name.uppercased() ?? "MAIN LIBRARY")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.accent)
                            .foregroundStyle(Color(hex: "#171717"))
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))

                        Text("DASHBOARD")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundStyle(palette.text)
                    }
                    Spacer()
                    HStack(spacing: 10) {
                        Button("IMPORT COMICS", action: onImportFiles)
                            .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary))
                        Button("SCAN FOLDER", action: onImportFolder)
                            .buttonStyle(NeoBrutalButtonStyle(fill: palette.blue))
                    }
                }

                // Stats Row
                HStack(spacing: 14) {
                    statBox(title: "TOTAL COMICS", value: "\(library.comics.count)", color: palette.primary, palette: palette)
                    statBox(title: "IN PROGRESS", value: "\(library.continueReadingComics.count)", color: palette.blue, palette: palette)
                    statBox(title: "COMPLETED", value: "\(library.comics.filter(\.isRead).count)", color: palette.accent, palette: palette)
                    statBox(title: "FAVORITES", value: "\(library.favoriteComics.count)", color: palette.secondary, palette: palette)
                }

                // Featured Comic Hero
                if let hero = featured {
                    featuredHero(comic: hero, palette: palette)
                } else {
                    emptyState(palette: palette)
                }

                // Continue Reading
                if !library.continueReadingComics.isEmpty {
                    sectionHeader("CONTINUE READING", actionTitle: "VIEW ALL", palette: palette) {
                        onSelectSection(.recentlyRead)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(library.continueReadingComics.prefix(10)) { comic in
                                ComicCardView(
                                    comic: comic,
                                    onOpen: onOpen,
                                    onOpenNewWindow: onOpenNewWindow,
                                    onEditMetadata: onEditMetadata,
                                    onRequestDeleteFile: { library.deleteComicFile($0) }
                                )
                                .frame(width: 175)
                            }
                        }
                        .padding(.bottom, 6)
                    }
                }

                // Collections
                if !library.collections.isEmpty {
                    sectionHeader("COLLECTIONS", actionTitle: "MANAGE", palette: palette) {
                        onSelectSection(.collections)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(library.collections) { col in
                                Button {
                                    onSelectSection(.collections)
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Image(systemName: "folder.fill")
                                            .font(.system(size: 20, weight: .bold))
                                        Text(col.name)
                                            .font(.system(size: 14, weight: .black, design: .rounded))
                                            .lineLimit(1)
                                        Text("\(col.comicCount) COMICS")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    }
                                    .foregroundStyle(Color(hex: "#171717"))
                                    .frame(width: 160, alignment: .leading)
                                    .padding(12)
                                    .neoCard(fill: palette.accent, cornerRadius: 6, borderWidth: 2.5, shadowOffset: 4)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.bottom, 6)
                    }
                }

                // Recently Added
                if !library.recentlyAddedComics.isEmpty {
                    sectionHeader("RECENTLY ADDED", actionTitle: "LIBRARY", palette: palette) {
                        onSelectSection(.library)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170, maximum: 210), spacing: 16)], spacing: 16) {
                        ForEach(library.recentlyAddedComics.prefix(12)) { comic in
                            ComicCardView(
                                comic: comic,
                                onOpen: onOpen,
                                onOpenNewWindow: onOpenNewWindow,
                                onEditMetadata: onEditMetadata,
                                onRequestDeleteFile: { library.deleteComicFile($0) }
                            )
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(palette.background)
    }

    private func statBox(title: String, value: String, color: Color, palette: NeoPalette) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundStyle(Color(hex: "#171717"))
            Text(value)
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: "#171717"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .neoCard(fill: color, cornerRadius: 6, borderWidth: 2.5, shadowOffset: 4)
    }

    private func featuredHero(comic: Comic, palette: NeoPalette) -> some View {
        HStack(spacing: 20) {
            Group {
                if !comic.coverPath.isEmpty, let img = NSImage(contentsOfFile: comic.coverPath) {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Rectangle().fill(palette.surfaceAlt)
                }
            }
            .frame(width: 130, height: 185)
            .clipped()
            .overlay(Rectangle().stroke(palette.border, lineWidth: 2.5))

            VStack(alignment: .leading, spacing: 10) {
                Text(comic.hasBeenOpened ? "PICK UP WHERE YOU LEFT OFF" : "FEATURED IN LIBRARY")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(palette.primary)
                    .foregroundStyle(Color(hex: "#171717"))
                    .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))

                Text(comic.displayTitle)
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundStyle(palette.text)
                    .lineLimit(2)

                if !comic.metadata.writer.isEmpty || !comic.metadata.publisher.isEmpty {
                    Text([comic.metadata.writer, comic.metadata.publisher].filter { !$0.isEmpty }.joined(separator: " • "))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.mutedText)
                }

                if !comic.metadata.synopsis.isEmpty {
                    Text(comic.metadata.synopsis)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.mutedText)
                        .lineLimit(3)
                }

                HStack(spacing: 12) {
                    Button(comic.hasBeenOpened ? "RESUME PAGE \(comic.currentPage)/\(comic.numPages)" : "START READING") {
                        onOpen(comic)
                    }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary))

                    Button("OPEN NEW WINDOW") {
                        onOpenNewWindow(comic)
                    }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text))
                }
            }
            Spacer()
        }
        .padding(18)
        .neoCard(cornerRadius: 6, borderWidth: 3, shadowOffset: 5)
    }

    private func emptyState(palette: NeoPalette) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(palette.text)
            Text("NO COMICS IN LIBRARY YET")
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(palette.text)
            Text("Drag & drop CBZ, CBR, CB7, CBT, PDF, or image folders anywhere, or click Import.")
                .font(.system(size: 13))
                .foregroundStyle(palette.mutedText)
            HStack(spacing: 12) {
                Button("IMPORT COMIC FILES", action: onImportFiles)
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary))
                Button("IMPORT FOLDER", action: onImportFolder)
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.accent))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(36)
        .neoCard(cornerRadius: 6, borderWidth: 2.5, shadowOffset: 5)
    }

    private func sectionHeader(_ title: String, actionTitle: String, palette: NeoPalette, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(palette.text)
            Spacer()
            Button(actionTitle, action: action)
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
        }
    }
}
