import AppKit
import XCTest
@testable import YACReaderNeoCore

final class YACReaderNeoTests: XCTestCase {
    func testNaturalSortOrdersNumericPages() {
        let unsorted = ["page_10.jpg", "page_2.jpg", "page_1.jpg", "cover.jpg"]
        let sorted = NaturalSort.sort(unsorted)
        XCTAssertEqual(sorted, ["cover.jpg", "page_1.jpg", "page_2.jpg", "page_10.jpg"])
    }

    func testDoublePageLayoutWideAndCoverHandling() {
        var layout = DoublePageLayout(pageCount: 6, coverIsSinglePage: true, offset: 0)
        layout.updateShape(at: 0, size: CGSize(width: 800, height: 1200)) // cover
        layout.updateShape(at: 1, size: CGSize(width: 800, height: 1200)) // portrait
        layout.updateShape(at: 2, size: CGSize(width: 800, height: 1200)) // portrait
        layout.updateShape(at: 3, size: CGSize(width: 1800, height: 1200)) // wide spread!
        layout.updateShape(at: 4, size: CGSize(width: 800, height: 1200)) // portrait

        XCTAssertEqual(layout.spread(containing: 0), PageSpread(primaryIndex: 0, secondaryIndex: nil))
        XCTAssertEqual(layout.spread(containing: 1), PageSpread(primaryIndex: 1, secondaryIndex: 2))
        XCTAssertEqual(layout.spread(containing: 3), PageSpread(primaryIndex: 3, secondaryIndex: nil))
        XCTAssertEqual(layout.spread(containing: 4), PageSpread(primaryIndex: 4, secondaryIndex: 5))
        XCTAssertEqual(layout.nextSpreadStart(from: 1), 3)
        XCTAssertEqual(layout.previousSpreadStart(from: 3), 1)
    }

    func testComicInfoXmlParser() {
        let xml = """
        <ComicInfo>
            <Title>The Night of the Owls</Title>
            <Series>Batman</Series>
            <Number>8</Number>
            <Volume>2</Volume>
            <Publisher>DC Comics</Publisher>
            <Writer>Scott Snyder</Writer>
            <Penciller>Greg Capullo</Penciller>
            <Year>2012</Year>
            <Month>4</Month>
            <Day>18</Day>
            <Manga>Yes</Manga>
            <Web>https://comicvine.gamespot.com/batman-8/4000-332194/</Web>
        </ComicInfo>
        """.data(using: .utf8)!

        let parsed = ComicInfoXmlParser.parse(data: xml)
        XCTAssertEqual(parsed.metadata.title, "The Night of the Owls")
        XCTAssertEqual(parsed.metadata.series, "Batman")
        XCTAssertEqual(parsed.metadata.number, "8")
        XCTAssertEqual(parsed.metadata.publicationDate, "18/04/2012")
        XCTAssertEqual(parsed.metadata.comicVineID, "332194")
        XCTAssertTrue(parsed.isManga)
    }

    func testZipArchiveReaderAndImageFolder() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // Create a real 1x1 PNG image
        let img = NSImage(size: NSSize(width: 20, height: 30))
        img.lockFocus()
        NSColor.yellow.setFill()
        NSRect(x: 0, y: 0, width: 20, height: 30).fill()
        img.unlockFocus()
        let pngData = NSBitmapImageRep(data: img.tiffRepresentation!)!.representation(using: .png, properties: [:])!

        let img1 = tmpDir.appendingPathComponent("001.png")
        let img2 = tmpDir.appendingPathComponent("002.png")
        try pngData.write(to: img1)
        try pngData.write(to: img2)

        // Test FolderComicArchive
        let folderArchive = try ComicArchiveFactory.open(url: tmpDir)
        XCTAssertEqual(folderArchive.pageCount, 2)
        let loaded = try folderArchive.pageImage(at: 0)
        XCTAssertEqual(loaded.size.width, 20, accuracy: 1)

        // Create a real CBZ using /usr/bin/zip and read it with our pure-Swift ZipComicArchive
        let cbzURL = tmpDir.appendingPathComponent("test.cbz")
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        proc.currentDirectoryURL = tmpDir
        proc.arguments = ["-q", cbzURL.path, "001.png", "002.png"]
        try proc.run()
        proc.waitUntilExit()
        XCTAssertEqual(proc.terminationStatus, 0)

        let zipArchive = try ComicArchiveFactory.open(url: cbzURL)
        XCTAssertEqual(zipArchive.pageCount, 2)
        let extracted = try zipArchive.pageImage(at: 1)
        XCTAssertEqual(extracted.size.height, 30, accuracy: 1)
    }

    func testLibraryDatabaseCRUDAndCollections() throws {
        let tmpDB = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).sqlite").path
        defer { try? FileManager.default.removeItem(atPath: tmpDB) }

        let db = try LibraryDatabase(path: tmpDB)
        let lib = try db.ensureDefaultLibrary()

        var comic = Comic(
            libraryId: lib.id,
            fileName: "issue1.cbz",
            filePath: "/tmp/issue1.cbz",
            hash: "abc123",
            numPages: 24,
            currentPage: 5,
            isFavorite: true,
            bookmark1: 3,
            metadata: ComicMetadata(title: "Origin", series: "Neo Hero", number: "1", writer: "Jane Doe")
        )
        comic = try db.upsertComic(comic)
        XCTAssertGreaterThan(comic.id, 0)

        let fetched = try db.fetchComics(libraryId: lib.id)
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.metadata.series, "Neo Hero")
        XCTAssertEqual(fetched.first?.bookmarks, [3])

        let col = try db.createCollection(libraryId: lib.id, name: "Must Read")
        try db.addComic(comic.id, toCollection: col.id)
        let inCol = try db.fetchComicsInCollection(collectionId: col.id)
        XCTAssertEqual(inCol.count, 1)
    }
}
