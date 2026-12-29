import SwiftUI
import YACReaderNeoCore

struct MetadataEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    @State private var comic: Comic

    init(comic: Comic) {
        _comic = State(initialValue: comic)
    }

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        VStack(spacing: 0) {
            HStack {
                Text("EDIT COMIC METADATA")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(palette.text)
                Spacer()
                Button("CANCEL") { dismiss() }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
                Button("SAVE") {
                    library.updateComic(comic)
                    dismiss()
                }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))
            }
            .padding(18)
            .background(palette.surfaceAlt)
            .overlay(Rectangle().frame(height: 2.5).foregroundStyle(palette.border), alignment: .bottom)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Group {
                        field("Title", text: $comic.metadata.title, palette: palette)
                        HStack(spacing: 12) {
                            field("Series", text: $comic.metadata.series, palette: palette)
                            field("Issue #", text: $comic.metadata.number, palette: palette)
                            field("Volume", text: $comic.metadata.volume, palette: palette)
                        }
                        HStack(spacing: 12) {
                            field("Publisher", text: $comic.metadata.publisher, palette: palette)
                            field("Publication Date", text: $comic.metadata.publicationDate, palette: palette)
                        }
                        HStack(spacing: 12) {
                            field("Writer", text: $comic.metadata.writer, palette: palette)
                            field("Artist / Penciller", text: $comic.metadata.artist, palette: palette)
                        }
                        HStack(spacing: 12) {
                            field("Inker", text: $comic.metadata.inker, palette: palette)
                            field("Colorist", text: $comic.metadata.colorist, palette: palette)
                            field("Letterer", text: $comic.metadata.letterer, palette: palette)
                        }
                        HStack(spacing: 12) {
                            field("Genre", text: $comic.metadata.genre, palette: palette)
                            field("Story Arc", text: $comic.metadata.storyArc, palette: palette)
                        }
                        field("Tags", text: $comic.metadata.tags, palette: palette)
                    }

                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("READING TYPE")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                            Picker("", selection: $comic.fileType) {
                                ForEach(ComicFileType.allCases, id: \.self) { t in
                                    Text(t.displayName).tag(t)
                                }
                            }
                            .labelsHidden()
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("RATING (\(Int(comic.rating))/5)")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                            Slider(value: $comic.rating, in: 0...5, step: 0.5)
                                .frame(width: 180)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("SYNOPSIS / DESCRIPTION")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                        TextEditor(text: $comic.metadata.synopsis)
                            .frame(height: 90)
                            .padding(6)
                            .background(palette.card)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 2))
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 620, height: 600)
        .background(palette.background)
    }

    private func field(_ label: String, text: Binding<String>, palette: NeoPalette) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundStyle(palette.mutedText)
            TextField(label, text: text)
                .textFieldStyle(.plain)
                .padding(8)
                .background(palette.card)
                .overlay(Rectangle().stroke(palette.border, lineWidth: 2))
        }
    }
}
