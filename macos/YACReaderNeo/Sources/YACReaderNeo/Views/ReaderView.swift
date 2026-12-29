import AppKit
import SwiftUI
import UniformTypeIdentifiers
import YACReaderNeoCore

@MainActor
final class ReaderViewModel: ObservableObject {
    @Published var comic: Comic?
    @Published var totalPages: Int = 0
    @Published var currentPage: Int = 0 // 0-indexed internally
    @Published var readingMode: ReadingMode = .singlePage
    @Published var fitMode: FitMode = .fullPage
    @Published var zoomScale: Double = 1.0 // 0.3 ... 5.0
    @Published var adjustment = ImageAdjustment()
    @Published var doublePageOffset: Int = 0
    @Published var isLoading: Bool = true
    @Published var errorMessage: String?

    @Published var primaryImage: NSImage?
    @Published var secondaryImage: NSImage?
    @Published var continuousImages: [Int: NSImage] = [:]

    private var archive: ComicArchive?
    private let pageCache = PageCache()
    private var doubleLayout = DoublePageLayout(pageCount: 0)
    private var remoteConfig: (url: String, libId: String, comicId: String)?
    private let serverClient = YACReaderServerClient()

    func loadLocal(comic: Comic, defaults: LibraryManager) {
        self.comic = comic
        self.readingMode = comic.fileType == .manga ? .doubleMangaPage : (comic.fileType == .webComic ? .continuousScroll : defaults.defaultReadingMode)
        self.fitMode = defaults.defaultFitMode
        self.adjustment = ImageAdjustment(brightness: comic.brightness, contrast: comic.contrast, gamma: comic.gamma, rotationDegrees: 0)
        self.isLoading = true
        self.errorMessage = nil
        self.pageCache.removeAll()

        let path = comic.filePath
        let startPage = max(0, comic.currentPage - 1)
        let coverSP = defaults.coverIsSinglePage

        Task.detached(priority: .userInitiated) {
            do {
                let opened = try ComicArchiveFactory.open(url: URL(fileURLWithPath: path))
                let count = opened.pageCount
                await MainActor.run {
                    self.archive = opened
                    self.totalPages = count
                    self.doubleLayout = DoublePageLayout(pageCount: count, coverIsSinglePage: coverSP)
                    self.currentPage = min(max(0, startPage), max(0, count - 1))
                    self.isLoading = false
                    self.refreshVisiblePages()
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }

    func loadRemote(serverURL: String, libraryId: String, comicId: String, defaults: LibraryManager) {
        self.remoteConfig = (serverURL, libraryId, comicId)
        self.readingMode = defaults.defaultReadingMode
        self.fitMode = defaults.defaultFitMode
        self.isLoading = true
        self.errorMessage = nil
        self.pageCache.removeAll()

        Task {
            do {
                let count = try await serverClient.openRemoteComic(baseURL: serverURL, libraryId: libraryId, comicId: comicId)
                self.totalPages = count
                self.doubleLayout = DoublePageLayout(pageCount: count, coverIsSinglePage: defaults.coverIsSinglePage)
                self.currentPage = 0
                self.isLoading = false
                self.refreshVisiblePages()
            } catch {
                self.isLoading = false
                self.errorMessage = error.localizedDescription
            }
        }
    }

    func refreshVisiblePages() {
        guard totalPages > 0 else { return }

        if readingMode == .continuousScroll {
            let start = max(0, currentPage - 1)
            let end = min(totalPages - 1, currentPage + 3)
            for idx in start...end {
                loadPage(idx) { img in
                    self.continuousImages[idx] = img
                }
            }
            return
        }

        if readingMode == .doublePage || readingMode == .doubleMangaPage {
            doubleLayout.offset = doublePageOffset
            let spread = doubleLayout.spread(containing: currentPage)
            loadPage(spread.primaryIndex) { img in
                self.doubleLayout.updateShape(at: spread.primaryIndex, size: img.size)
                let updatedSpread = self.doubleLayout.spread(containing: self.currentPage)
                if let sec = updatedSpread.secondaryIndex {
                    self.loadPage(sec) { secImg in
                        self.doubleLayout.updateShape(at: sec, size: secImg.size)
                        if self.readingMode == .doubleMangaPage {
                            self.primaryImage = secImg
                            self.secondaryImage = img
                        } else {
                            self.primaryImage = img
                            self.secondaryImage = secImg
                        }
                    }
                } else {
                    self.primaryImage = img
                    self.secondaryImage = nil
                }
            }
        } else {
            secondaryImage = nil
            loadPage(currentPage) { img in
                self.primaryImage = img
            }
        }

        // Prefetch adjacent pages
        for offset in [-1, 1, 2] {
            let p = currentPage + offset
            if p >= 0 && p < totalPages {
                loadPage(p) { _ in }
            }
        }
    }

    func loadPage(_ index: Int, completion: @escaping (NSImage) -> Void) {
        if let cached = pageCache.image(forPage: index) {
            completion(ImageFilterPipeline.apply(adjustment, to: cached))
            return
        }
        if let archive {
            let adj = adjustment
            Task.detached(priority: .userInitiated) {
                if let raw = try? archive.pageImage(at: index) {
                    self.pageCache.insert(raw, forPage: index)
                    let filtered = ImageFilterPipeline.apply(adj, to: raw)
                    await MainActor.run { completion(filtered) }
                }
            }
        } else if let remote = remoteConfig {
            let adj = adjustment
            Task {
                if let data = try? await serverClient.fetchRemotePage(baseURL: remote.url, libraryId: remote.libId, comicId: remote.comicId, page: index),
                   let raw = NSImage(data: data) {
                    self.pageCache.insert(raw, forPage: index)
                    completion(ImageFilterPipeline.apply(adj, to: raw))
                }
            }
        }
    }

    func goToPage(_ index: Int, library: LibraryManager) {
        guard totalPages > 0 else { return }
        currentPage = max(0, min(index, totalPages - 1))
        refreshVisiblePages()
        persistProgress(library: library)
    }

    func stepForward(library: LibraryManager) {
        guard totalPages > 0 else { return }
        if readingMode == .doublePage || readingMode == .doubleMangaPage {
            let next = doubleLayout.nextSpreadStart(from: currentPage)
            goToPage(next, library: library)
        } else {
            goToPage(currentPage + 1, library: library)
        }
    }

    func stepBackward(library: LibraryManager) {
        guard totalPages > 0 else { return }
        if readingMode == .doublePage || readingMode == .doubleMangaPage {
            let prev = doubleLayout.previousSpreadStart(from: currentPage)
            goToPage(prev, library: library)
        } else {
            goToPage(currentPage - 1, library: library)
        }
    }

    func navigateLeft(library: LibraryManager) {
        if readingMode == .doubleMangaPage {
            stepForward(library: library)
        } else {
            stepBackward(library: library)
        }
    }

    func navigateRight(library: LibraryManager) {
        if readingMode == .doubleMangaPage {
            stepBackward(library: library)
        } else {
            stepForward(library: library)
        }
    }

    func toggleBookmarkOnCurrentPage(library: LibraryManager) {
        guard var c = comic else { return }
        let oneBased = currentPage + 1
        if c.bookmark1 == oneBased { c.bookmark1 = -1 }
        else if c.bookmark2 == oneBased { c.bookmark2 = -1 }
        else if c.bookmark3 == oneBased { c.bookmark3 = -1 }
        else if c.bookmark1 <= 0 { c.bookmark1 = oneBased }
        else if c.bookmark2 <= 0 { c.bookmark2 = oneBased }
        else { c.bookmark3 = oneBased }
        self.comic = c
        library.updateComic(c)
    }

    var isCurrentPageBookmarked: Bool {
        guard let c = comic else { return false }
        let oneBased = currentPage + 1
        return c.bookmark1 == oneBased || c.bookmark2 == oneBased || c.bookmark3 == oneBased
    }

    func persistProgress(library: LibraryManager) {
        if var c = comic {
            c.currentPage = currentPage + 1
            c.hasBeenOpened = true
            c.lastOpenedAt = Int64(Date().timeIntervalSince1970)
            c.brightness = adjustment.brightness
            c.contrast = adjustment.contrast
            c.gamma = adjustment.gamma
            if c.numPages > 0 && c.currentPage >= c.numPages {
                c.isRead = true
            }
            self.comic = c
            library.updateComic(c)
        } else if let remote = remoteConfig {
            Task {
                try? await serverClient.updateRemoteProgress(baseURL: remote.url, libraryId: remote.libId, comicId: remote.comicId, currentPage: currentPage + 1)
            }
        }
    }

    func exportCurrentPage() {
        guard let img = primaryImage,
              let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "page_\(currentPage + 1).png"
        if panel.runModal() == .OK, let url = panel.url {
            try? png.write(to: url)
        }
    }
}

struct ReaderView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var library: LibraryManager

    let payload: ComicWindowPayload
    let onClose: (() -> Void)?

    @StateObject private var vm = ReaderViewModel()
    @State private var showToolbars = true
    @State private var showThumbnailStrip = false
    @State private var showGoToSheet = false
    @State private var showBookmarksSheet = false
    @State private var showAdjustmentsPopover = false
    @State private var showMagnifier = false
    @State private var magnifierPoint: CGPoint = .zero
    @State private var magnifierSize: CGFloat = 200
    @State private var magnifierZoom: CGFloat = 2.0
    @State private var goToInput = ""
    @State private var keyMonitor: Any?

    var body: some View {
        let palette = NeoPalette.forScheme(colorScheme)

        ZStack {
            Color(hex: "#101010").ignoresSafeArea()

            if vm.isLoading {
                ProgressView("Loading comic...")
                    .foregroundStyle(.white)
            } else if let err = vm.errorMessage {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(palette.secondary)
                    Text(err).foregroundStyle(.white)
                    if let onClose {
                        Button("CLOSE", action: onClose)
                            .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary))
                    }
                }
            } else {
                GeometryReader { geo in
                    ZStack {
                        if vm.readingMode == .continuousScroll {
                            continuousReaderView(viewport: geo.size)
                        } else {
                            pagedReaderView(viewport: geo.size)
                        }

                        if showMagnifier, let img = vm.primaryImage {
                            magnifierOverlay(image: img, viewport: geo.size, palette: palette)
                        }
                    }
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case .active(let pt) = phase {
                            magnifierPoint = pt
                        }
                    }
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                vm.zoomScale = min(5.0, max(0.3, value))
                            }
                    )
                }
            }

            // Overlays
            VStack(spacing: 0) {
                if showToolbars {
                    topToolbar(palette: palette)
                }
                Spacer()
                if showThumbnailStrip && vm.totalPages > 0 {
                    thumbnailStrip(palette: palette)
                }
                if library.showPageInfoOverlay && vm.totalPages > 0 {
                    bottomInfoBar(palette: palette)
                }
            }
        }
        .onAppear {
            if let remoteURL = payload.remoteServerURL, let libId = payload.remoteLibraryId, let cid = payload.remoteComicId {
                vm.loadRemote(serverURL: remoteURL, libraryId: libId, comicId: cid, defaults: library)
            } else if let found = library.comics.first(where: { $0.id == payload.comicId }) ?? (try? library.database.fetchComic(id: payload.comicId)) {
                vm.loadLocal(comic: found, defaults: library)
            }
            installKeyMonitor()
        }
        .onDisappear {
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        }
        .sheet(isPresented: $showGoToSheet) {
            goToDialog(palette: palette)
        }
        .sheet(isPresented: $showBookmarksSheet) {
            bookmarksDialog(palette: palette)
        }
    }

    @ViewBuilder
    private func pagedReaderView(viewport: CGSize) -> some View {
        ScrollView([.horizontal, .vertical]) {
            HStack(spacing: 0) {
                if let primary = vm.primaryImage {
                    pageImageView(primary, viewport: viewport, isDouble: vm.secondaryImage != nil)
                }
                if let secondary = vm.secondaryImage {
                    if library.showBookFoldShadow {
                        LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 14)
                    }
                    pageImageView(secondary, viewport: viewport, isDouble: true)
                }
            }
            .frame(minWidth: viewport.width, minHeight: viewport.height)
        }
    }

    @ViewBuilder
    private func pageImageView(_ image: NSImage, viewport: CGSize, isDouble: Bool) -> some View {
        let targetWidth = isDouble ? viewport.width / 2 : viewport.width
        let size = computedSize(for: image.size, container: CGSize(width: targetWidth, height: viewport.height))
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: size.width * vm.zoomScale, height: size.height * vm.zoomScale)
    }

    private func computedSize(for imgSize: CGSize, container: CGSize) -> CGSize {
        guard imgSize.width > 0, imgSize.height > 0 else { return container }
        switch vm.fitMode {
        case .fullRes:
            return imgSize
        case .toWidth:
            let w = library.enlargeSmallImages ? container.width : min(container.width, imgSize.width)
            return CGSize(width: w, height: w * (imgSize.height / imgSize.width))
        case .toHeight:
            let h = library.enlargeSmallImages ? container.height : min(container.height, imgSize.height)
            return CGSize(width: h * (imgSize.width / imgSize.height), height: h)
        case .fullPage:
            let scale = min(container.width / imgSize.width, container.height / imgSize.height)
            return CGSize(width: imgSize.width * scale, height: imgSize.height * scale)
        }
    }

    @ViewBuilder
    private func continuousReaderView(viewport: CGSize) -> some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(0..<vm.totalPages, id: \.self) { idx in
                    Group {
                        if let img = vm.continuousImages[idx] {
                            let w = min(viewport.width - 32, img.size.width) * vm.zoomScale
                            let h = w * (img.size.height / max(1, img.size.width))
                            Image(nsImage: img)
                                .resizable()
                                .frame(width: w, height: h)
                        } else {
                            Rectangle()
                                .fill(Color(hex: "#222222"))
                                .frame(width: min(700, viewport.width - 40), height: 500)
                                .overlay(ProgressView())
                                .onAppear {
                                    vm.loadPage(idx) { loaded in
                                        vm.continuousImages[idx] = loaded
                                    }
                                    if idx != vm.currentPage {
                                        vm.currentPage = idx
                                        vm.persistProgress(library: library)
                                    }
                                }
                        }
                    }
                }
            }
            .padding(.vertical, 48)
        }
    }

    @ViewBuilder
    private func magnifierOverlay(image: NSImage, viewport: CGSize, palette: NeoPalette) -> some View {
        let size = magnifierSize
        Image(nsImage: image)
            .resizable()
            .frame(width: viewport.width * magnifierZoom, height: viewport.height * magnifierZoom)
            .offset(
                x: -(magnifierPoint.x - viewport.width / 2) * magnifierZoom,
                y: -(magnifierPoint.y - viewport.height / 2) * magnifierZoom
            )
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().stroke(palette.primary, lineWidth: 3))
            .overlay(Circle().stroke(palette.border, lineWidth: 1.5))
            .position(magnifierPoint)
            .allowsHitTesting(false)
    }

    private func topToolbar(palette: NeoPalette) -> some View {
        HStack(spacing: 10) {
            if let onClose {
                Button("BACK", action: onClose)
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.secondary, compact: true))
            }

            Text(vm.comic?.displayTitle ?? "Reader")
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(palette.text)
                .lineLimit(1)

            Spacer()

            Picker("Mode", selection: $vm.readingMode) {
                ForEach(ReadingMode.allCases, id: \.self) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .frame(width: 120)
            .onChange(of: vm.readingMode) { _, _ in vm.refreshVisiblePages() }

            Picker("Fit", selection: $vm.fitMode) {
                ForEach(FitMode.allCases, id: \.self) { f in
                    Text(f.displayName).tag(f)
                }
            }
            .frame(width: 110)

            HStack(spacing: 4) {
                Button("-") { vm.zoomScale = max(0.3, vm.zoomScale - 0.1) }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
                Text("\(Int(vm.zoomScale * 100))%")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .frame(width: 44)
                Button("+") { vm.zoomScale = min(5.0, vm.zoomScale + 0.1) }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
            }

            Button { showMagnifier.toggle() } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(NeoBrutalButtonStyle(fill: showMagnifier ? palette.primary : palette.card, foreground: Color(hex: "#171717"), compact: true))

            Button { vm.toggleBookmarkOnCurrentPage(library: library) } label: {
                Image(systemName: vm.isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
            }
            .buttonStyle(NeoBrutalButtonStyle(fill: vm.isCurrentPageBookmarked ? palette.primary : palette.card, foreground: Color(hex: "#171717"), compact: true))

            Button("BM") { showBookmarksSheet = true }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))

            Button { showAdjustmentsPopover.toggle() } label: {
                Image(systemName: "slider.horizontal.3")
            }
            .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
            .popover(isPresented: $showAdjustmentsPopover) {
                adjustmentsPopover(palette: palette)
            }

            Button { showThumbnailStrip.toggle() } label: {
                Image(systemName: "rectangle.grid.1x2")
            }
            .buttonStyle(NeoBrutalButtonStyle(fill: showThumbnailStrip ? palette.accent : palette.card, foreground: Color(hex: "#171717"), compact: true))

            Button {
                NSApp.keyWindow?.toggleFullScreen(nil)
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }
            .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(palette.surfaceAlt.opacity(0.95))
        .overlay(Rectangle().frame(height: 2.5).foregroundStyle(palette.border), alignment: .bottom)
    }

    private func bottomInfoBar(palette: NeoPalette) -> some View {
        HStack {
            Button("< PREV") { vm.navigateLeft(library: library) }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))

            Spacer()

            Button("PAGE \(vm.currentPage + 1) / \(vm.totalPages)") {
                goToInput = "\(vm.currentPage + 1)"
                showGoToSheet = true
            }
            .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))

            Spacer()

            Button("NEXT >") { vm.navigateRight(library: library) }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(palette.surfaceAlt.opacity(0.92))
        .overlay(Rectangle().frame(height: 2).foregroundStyle(palette.border), alignment: .top)
    }

    private func thumbnailStrip(palette: NeoPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 8) {
                let indices = vm.readingMode == .doubleMangaPage ? Array((0..<vm.totalPages).reversed()) : Array(0..<vm.totalPages)
                ForEach(indices, id: \.self) { idx in
                    Button {
                        vm.goToPage(idx, library: library)
                    } label: {
                        VStack(spacing: 3) {
                            Text("\(idx + 1)")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .foregroundStyle(Color(hex: "#171717"))
                                .frame(width: 48, height: 64)
                                .background(idx == vm.currentPage ? palette.primary : palette.card)
                                .overlay(Rectangle().stroke(palette.border, lineWidth: idx == vm.currentPage ? 3 : 1.5))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
        }
        .frame(height: 86)
        .background(palette.surfaceAlt.opacity(0.95))
        .overlay(Rectangle().frame(height: 2).foregroundStyle(palette.border), alignment: .top)
    }

    private func adjustmentsPopover(palette: NeoPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("IMAGE ADJUSTMENTS")
                .font(.system(size: 12, weight: .black, design: .monospaced))

            VStack(alignment: .leading) {
                Text("Brightness: \(Int(vm.adjustment.brightness))")
                Slider(value: $vm.adjustment.brightness, in: -50...50)
            }
            VStack(alignment: .leading) {
                Text("Contrast: \(Int(vm.adjustment.contrast))%")
                Slider(value: $vm.adjustment.contrast, in: 50...200)
            }
            VStack(alignment: .leading) {
                Text("Gamma: \(Int(vm.adjustment.gamma))%")
                Slider(value: $vm.adjustment.gamma, in: 50...200)
            }

            HStack {
                Button("ROTATE L") {
                    vm.adjustment.rotationDegrees = (vm.adjustment.rotationDegrees + 270) % 360
                    vm.refreshVisiblePages()
                }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))

                Button("ROTATE R") {
                    vm.adjustment.rotationDegrees = (vm.adjustment.rotationDegrees + 90) % 360
                    vm.refreshVisiblePages()
                }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))

                Button("RESET") {
                    vm.adjustment = ImageAdjustment()
                    vm.refreshVisiblePages()
                }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.secondary, compact: true))
            }

            HStack {
                Button("SHIFT SPREAD") {
                    vm.doublePageOffset = vm.doublePageOffset == 0 ? 1 : 0
                    vm.refreshVisiblePages()
                }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.accent, compact: true))

                Button("EXPORT PAGE") {
                    vm.exportCurrentPage()
                }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.blue, compact: true))
            }
        }
        .padding(16)
        .frame(width: 280)
        .onChange(of: vm.adjustment) { _, _ in
            vm.refreshVisiblePages()
            vm.persistProgress(library: library)
        }
    }

    private func goToDialog(palette: NeoPalette) -> some View {
        VStack(spacing: 14) {
            Text("GO TO PAGE (1–\(vm.totalPages))")
                .font(.system(size: 14, weight: .black, design: .rounded))
            TextField("Page number", text: $goToInput)
                .textFieldStyle(.plain)
                .padding(8)
                .background(palette.card)
                .overlay(Rectangle().stroke(palette.border, lineWidth: 2))
            HStack {
                Button("CANCEL") { showGoToSheet = false }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.card, foreground: palette.text, compact: true))
                Button("GO") {
                    if let p = Int(goToInput), p >= 1, p <= vm.totalPages {
                        vm.goToPage(p - 1, library: library)
                    }
                    showGoToSheet = false
                }
                .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))
            }
        }
        .padding(20)
        .frame(width: 260)
    }

    private func bookmarksDialog(palette: NeoPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("BOOKMARKS")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                Spacer()
                Button("CLOSE") { showBookmarksSheet = false }
                    .buttonStyle(NeoBrutalButtonStyle(fill: palette.primary, compact: true))
            }
            if let c = vm.comic {
                let bms = c.bookmarks
                if bms.isEmpty {
                    Text("No bookmarks set. Press Cmd+M or click the bookmark icon to save up to 3 pages.")
                        .foregroundStyle(palette.mutedText)
                } else {
                    ForEach(bms, id: \.self) { page in
                        Button("Jump to Page \(page)") {
                            vm.goToPage(page - 1, library: library)
                            showBookmarksSheet = false
                        }
                        .buttonStyle(NeoBrutalButtonStyle(fill: palette.accent, compact: true))
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 340)
    }

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Ignore when typing in text fields
            if let responder = NSApp.keyWindow?.firstResponder, responder is NSTextView {
                return event
            }
            switch event.keyCode {
            case 123: // Left arrow
                vm.navigateLeft(library: library)
                return nil
            case 124: // Right arrow
                vm.navigateRight(library: library)
                return nil
            case 49: // Space
                vm.stepForward(library: library)
                return nil
            case 115: // Home
                vm.goToPage(0, library: library)
                return nil
            case 119: // End
                vm.goToPage(max(0, vm.totalPages - 1), library: library)
                return nil
            case 53: // Esc
                if showMagnifier { showMagnifier = false; return nil }
                if showThumbnailStrip { showThumbnailStrip = false; return nil }
                if let onClose { onClose(); return nil }
            default:
                break
            }

            switch event.charactersIgnoringModifiers?.lowercased() {
            case "b": vm.stepBackward(library: library); return nil
            case "d": vm.readingMode = vm.readingMode == .doublePage ? .singlePage : .doublePage; vm.refreshVisiblePages(); return nil
            case "j": vm.readingMode = vm.readingMode == .doubleMangaPage ? .singlePage : .doubleMangaPage; vm.refreshVisiblePages(); return nil
            case "a": vm.fitMode = vm.fitMode == .toWidth ? .toHeight : .toWidth; return nil
            case "w": vm.fitMode = .fullRes; return nil
            case "g": goToInput = "\(vm.currentPage + 1)"; showGoToSheet = true; return nil
            case "s": showThumbnailStrip.toggle(); return nil
            case "z": showMagnifier.toggle(); return nil
            case "m":
                if event.modifierFlags.contains(.command) {
                    vm.toggleBookmarkOnCurrentPage(library: library)
                } else {
                    showBookmarksSheet.toggle()
                }
                return nil
            case "h": showToolbars.toggle(); return nil
            case "f": NSApp.keyWindow?.toggleFullScreen(nil); return nil
            case "l": vm.adjustment.rotationDegrees = (vm.adjustment.rotationDegrees + 270) % 360; vm.refreshVisiblePages(); return nil
            case "r": vm.adjustment.rotationDegrees = (vm.adjustment.rotationDegrees + 90) % 360; vm.refreshVisiblePages(); return nil
            case "=", "+": vm.zoomScale = min(5.0, vm.zoomScale + 0.1); return nil
            case "-": vm.zoomScale = max(0.3, vm.zoomScale - 0.1); return nil
            case "0": vm.zoomScale = 1.0; return nil
            default: break
            }
            return event
        }
    }
}
