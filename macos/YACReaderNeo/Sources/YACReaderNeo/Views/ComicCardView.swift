import AppKit
import SwiftUI
import YACReaderNeoCore

struct ComicCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    let comic: Comic
    let onOpen: (Comic) -> Void
    let onOpenNewWindow: (Comic) -> Void
    let onEditMetadata: (Comic) -> Void
    let onRequestDeleteFile: (Comic) -> Void

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                coverView(palette: palette)
                    .frame(height: 210)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(
                        Rectangle()
                            .stroke(palette.border, lineWidth: 2)
                    )

                HStack(spacing: 4) {
                    if comic.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#171717"))
                            .padding(5)
                            .background(palette.secondary)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))
                    }
                    if comic.isRead {
                        Text("READ")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(Color(hex: "#171717"))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3)
                            .background(palette.accent)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))
                    } else if comic.hasBeenOpened && comic.numPages > 0 {
                        Text("\(comic.currentPage)/\(comic.numPages)")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(Color(hex: "#171717"))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3)
                            .background(palette.primary)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))
                    }
                }
                .padding(6)
            }

            Text(comic.displayTitle)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(palette.text)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            HStack {
                Text(comic.metadata.series.isEmpty ? comic.fileType.displayName : comic.metadata.series)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.mutedText)
                    .lineLimit(1)
                Spacer()
                if comic.numPages > 0 {
                    Text("\(comic.numPages)p")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.mutedText)
                }
            }

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(palette.surfaceAlt)
                    Rectangle()
                        .fill(comic.isRead ? palette.accent : palette.primary)
                        .frame(width: geo.size.width * comic.progressFraction)
                }
                .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))
            }
            .frame(height: 8)
        }
        .padding(10)
        .neoCard(cornerRadius: 6, borderWidth: 2.5, shadowOffset: 4)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { onOpen(comic) }
        .onTapGesture(count: 1) { onOpen(comic) }
        .contextMenu {
            Button("Open Reader") { onOpen(comic) }
            Button("Open in New Window") { onOpenNewWindow(comic) }
            Divider()
            Button(comic.isFavorite ? "Remove from Favorites" : "Add to Favorites") {
                library.toggleFavorite(comic)
            }
            Button(comic.isRead ? "Mark as Unread" : "Mark as Read") {
                library.toggleRead(comic)
            }
            if !library.collections.isEmpty {
                Menu("Add to Collection") {
                    ForEach(library.collections) { col in
                        Button(col.name) {
                            library.addComic(comic, to: col)
                        }
                    }
                }
            }
            Divider()
            Button("Edit Metadata...") { onEditMetadata(comic) }
            Button("Reveal in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: comic.filePath)])
            }
            Divider()
            Button("Remove from Library") {
                library.removeFromLibrary(comic)
            }
            Button("Move File to Trash...", role: .destructive) {
                onRequestDeleteFile(comic)
            }
        }
    }

    @ViewBuilder
    private func coverView(palette: NeoPalette) -> some View {
        if !comic.coverPath.isEmpty, let nsImage = NSImage(contentsOfFile: comic.coverPath) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            ZStack {
                palette.surfaceAlt
                VStack(spacing: 6) {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(palette.text)
                    Text((comic.fileName as NSString).pathExtension.uppercased())
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(palette.primary)
                        .overlay(Rectangle().stroke(palette.border, lineWidth: 1.5))
                }
            }
        }
    }
}
