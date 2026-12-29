import SwiftUI
import YACReaderNeoCore

struct CollectionsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    let onOpen: (Comic) -> Void
    let onOpenNewWindow: (Comic) -> Void
    let onEditMetadata: (Comic) -> Void

    @State private var selectedCollection: CollectionList?
    @State private var newCollectionName = ""

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        HStack(spacing: 0) {
            // Left Collections List
            VStack(alignment: .leading, spacing: 12) {
                Text("COLLECTIONS")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(palette.text)

                HStack(spacing: 8) {
                    TextField("New collection...", text: $newCollectionName)
                        .textFieldStyle(.plain)
                        .padding(7)
                        .background(palette.card)
                        .overlay(Rectangle().stroke(palette.border, lineWidth: 2))

                    Button("ADD") {
                        library.createCollection(name: newCollectionName)
                        newCollectionName = ""
                    }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))
                }

                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(library.collections) { col in
                            let isSelected = selectedCollection?.id == col.id
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(col.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Color(hex: "#171717"))
                                    Text("\(col.comicCount) comics")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(Color(hex: "#333333"))
                                }
                                Spacer()
                                Button {
                                    if selectedCollection?.id == col.id { selectedCollection = nil }
                                    library.deleteCollection(col)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(Color(hex: "#171717"))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(10)
                            .background(isSelected ? palette.primary : palette.card)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 2))
                            .contentShape(Rectangle())
                            .onTapGesture { selectedCollection = col }
                        }
                    }
                }
            }
            .padding(16)
            .frame(width: 260)
            .background(palette.surfaceAlt)
            .overlay(Rectangle().frame(width: 2.5).foregroundStyle(palette.border), alignment: .trailing)

            // Right Comics in Collection
            if let col = selectedCollection {
                let items = library.comics(in: col)
                LibraryGridView(
                    title: col.name,
                    fixedComics: items,
                    onOpen: onOpen,
                    onOpenNewWindow: onOpenNewWindow,
                    onEditMetadata: onEditMetadata,
                    onImportFiles: {},
                    onImportFolder: {}
                )
            } else {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "folder.fill")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(palette.mutedText)
                    Text("SELECT OR CREATE A COLLECTION")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundStyle(palette.text)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.background)
            }
        }
    }
}
