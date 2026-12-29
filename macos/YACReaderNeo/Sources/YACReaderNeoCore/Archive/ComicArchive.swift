import AppKit
import CryptoKit
import Foundation
import PDFKit

public protocol ComicArchive: AnyObject, Sendable {
    var pageCount: Int { get }
    func pageImageData(at index: Int) throws -> Data
    func pageImage(at index: Int) throws -> NSImage
    func extractComicInfoXml() -> (metadata: ComicMetadata, isManga: Bool)?
}

public enum ComicArchiveError: Error, LocalizedError {
    case unsupportedFormat(String)
    case pageOutOfRange(Int)
    case unreadableImage
    case archiveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext): return "Unsupported comic format: .\(ext)"
        case .pageOutOfRange(let idx): return "Page index out of range: \(idx)"
        case .unreadableImage: return "Could not decode page image"
        case .archiveFailed(let msg): return msg
        }
    }
}

public enum SupportedFormats {
    public static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "tiff", "tif", "bmp"]
    public static let zipExtensions: Set<String> = ["cbz", "zip", "epub"]
    public static let bsdtarExtensions: Set<String> = ["cbr", "rar", "cb7", "7z", "cbt", "tar"]
    public static let pdfExtensions: Set<String> = ["pdf"]
    public static let allComicExtensions: Set<String> = zipExtensions.union(bsdtarExtensions).union(pdfExtensions).union(imageExtensions)

    public static func isImageFile(_ name: String) -> Bool {
        let ext = (name as NSString).pathExtension.lowercased()
        return imageExtensions.contains(ext) && !name.contains("__MACOSX") && !(name as NSString).lastPathComponent.hasPrefix("._")
    }

    public static func isSupportedComicURL(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return true
        }
        return allComicExtensions.contains(url.pathExtension.lowercased())
    }
}

// MARK: - ZIP / CBZ / EPUB Archive

public final class ZipComicArchive: ComicArchive, @unchecked Sendable {
    private let reader: ZipArchiveReader
    private let imageEntries: [ZipEntry]
    private let xmlEntry: ZipEntry?
    private let lock = NSLock()

    public var pageCount: Int { imageEntries.count }

    public init(url: URL) throws {
        self.reader = try ZipArchiveReader(url: url)
        let imgs = reader.entries.filter { SupportedFormats.isImageFile($0.name) }
        self.imageEntries = imgs.sorted { NaturalSort.compare($0.name, $1.name) == .orderedAscending }
        self.xmlEntry = reader.entries.first { ($0.name as NSString).lastPathComponent.lowercased() == "comicinfo.xml" }
    }

    public func pageImageData(at index: Int) throws -> Data {
        guard index >= 0 && index < imageEntries.count else {
            throw ComicArchiveError.pageOutOfRange(index)
        }
        lock.lock()
        defer { lock.unlock() }
        return try reader.readEntry(imageEntries[index])
    }

    public func pageImage(at index: Int) throws -> NSImage {
        let data = try pageImageData(at: index)
        guard let image = NSImage(data: data) else { throw ComicArchiveError.unreadableImage }
        return image
    }

    public func extractComicInfoXml() -> (metadata: ComicMetadata, isManga: Bool)? {
        guard let entry = xmlEntry else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? reader.readEntry(entry) else { return nil }
        return ComicInfoXmlParser.parse(data: data)
    }
}

// MARK: - bsdtar (libarchive) Archive for CBR/RAR, CB7/7Z, CBT/TAR

public final class BsdtarComicArchive: ComicArchive, @unchecked Sendable {
    private let fileURL: URL
    private let imageNames: [String]
    private let xmlName: String?

    public var pageCount: Int { imageNames.count }

    public init(url: URL) throws {
        self.fileURL = url
        let listing = try Self.listEntries(url: url)
        self.imageNames = NaturalSort.sort(listing.filter { SupportedFormats.isImageFile($0) })
        self.xmlName = listing.first { ($0 as NSString).lastPathComponent.lowercased() == "comicinfo.xml" }
    }

    private static func listEntries(url: URL) throws -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/bsdtar")
        process.arguments = ["-tf", url.path]
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        try process.run()
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let errStr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "bsdtar failed"
            throw ComicArchiveError.archiveFailed(errStr)
        }
        let text = String(data: outData, encoding: .utf8) ?? ""
        return text.components(separatedBy: .newlines).filter { !$0.isEmpty && !$0.hasSuffix("/") }
    }

    private func extractEntry(named name: String) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/bsdtar")
        process.arguments = ["-xOf", fileURL.path, name]
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        try process.run()
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let errStr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "extraction failed"
            throw ComicArchiveError.archiveFailed(errStr)
        }
        return data
    }

    public func pageImageData(at index: Int) throws -> Data {
        guard index >= 0 && index < imageNames.count else {
            throw ComicArchiveError.pageOutOfRange(index)
        }
        return try extractEntry(named: imageNames[index])
    }

    public func pageImage(at index: Int) throws -> NSImage {
        let data = try pageImageData(at: index)
        guard let image = NSImage(data: data) else { throw ComicArchiveError.unreadableImage }
        return image
    }

    public func extractComicInfoXml() -> (metadata: ComicMetadata, isManga: Bool)? {
        guard let name = xmlName, let data = try? extractEntry(named: name) else { return nil }
        return ComicInfoXmlParser.parse(data: data)
    }
}

// MARK: - PDFKit Archive

public final class PdfComicArchive: ComicArchive, @unchecked Sendable {
    private let document: PDFDocument
    private let lock = NSLock()

    public var pageCount: Int { document.pageCount }

    public init(url: URL) throws {
        guard let doc = PDFDocument(url: url) else {
            throw ComicArchiveError.archiveFailed("Could not open PDF document")
        }
        self.document = doc
    }

    public func pageImage(at index: Int) throws -> NSImage {
        lock.lock()
        defer { lock.unlock() }
        guard index >= 0 && index < document.pageCount, let page = document.page(at: index) else {
            throw ComicArchiveError.pageOutOfRange(index)
        }
        let bounds = page.bounds(for: .cropBox).standardized
        let baseRect = (bounds.width > 0 && bounds.height > 0) ? bounds : page.bounds(for: .mediaBox).standardized
        let scale: CGFloat = 2.0
        let targetSize = NSSize(width: max(1, baseRect.width * scale), height: max(1, baseRect.height * scale))
        let image = NSImage(size: targetSize)
        image.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(origin: .zero, size: targetSize))
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -baseRect.origin.x, y: -baseRect.origin.y)
            page.draw(with: .cropBox, to: ctx)
        }
        image.unlockFocus()
        return image
    }

    public func pageImageData(at index: Int) throws -> Data {
        let img = try pageImage(at: index)
        guard let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.88]) else {
            throw ComicArchiveError.unreadableImage
        }
        return jpeg
    }

    public func extractComicInfoXml() -> (metadata: ComicMetadata, isManga: Bool)? { nil }
}

// MARK: - Folder & Single Image Archive

public final class FolderComicArchive: ComicArchive, @unchecked Sendable {
    private let imageURLs: [URL]
    private let xmlURL: URL?

    public var pageCount: Int { imageURLs.count }

    public init(url: URL) throws {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            let contents = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
            let imgs = contents.filter { SupportedFormats.isImageFile($0.lastPathComponent) }
            self.imageURLs = imgs.sorted { NaturalSort.compare($0.lastPathComponent, $1.lastPathComponent) == .orderedAscending }
            self.xmlURL = contents.first { $0.lastPathComponent.lowercased() == "comicinfo.xml" }
        } else {
            self.imageURLs = [url]
            self.xmlURL = nil
        }
    }

    public func pageImageData(at index: Int) throws -> Data {
        guard index >= 0 && index < imageURLs.count else {
            throw ComicArchiveError.pageOutOfRange(index)
        }
        return try Data(contentsOf: imageURLs[index])
    }

    public func pageImage(at index: Int) throws -> NSImage {
        let data = try pageImageData(at: index)
        guard let img = NSImage(data: data) else { throw ComicArchiveError.unreadableImage }
        return img
    }

    public func extractComicInfoXml() -> (metadata: ComicMetadata, isManga: Bool)? {
        guard let url = xmlURL, let data = try? Data(contentsOf: url) else { return nil }
        return ComicInfoXmlParser.parse(data: data)
    }
}

// MARK: - Factory & Hashing

public enum ComicArchiveFactory {
    public static func open(url: URL) throws -> ComicArchive {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return try FolderComicArchive(url: url)
        }
        let ext = url.pathExtension.lowercased()
        if SupportedFormats.zipExtensions.contains(ext) {
            return try ZipComicArchive(url: url)
        } else if SupportedFormats.bsdtarExtensions.contains(ext) {
            return try BsdtarComicArchive(url: url)
        } else if SupportedFormats.pdfExtensions.contains(ext) {
            return try PdfComicArchive(url: url)
        } else if SupportedFormats.imageExtensions.contains(ext) {
            return try FolderComicArchive(url: url)
        }
        throw ComicArchiveError.unsupportedFormat(ext)
    }

    /// Computes a fast deterministic SHA256 hash using file size + head/tail chunks (or folder name) for duplicate detection.
    public static func computeContentHash(url: URL) -> String {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            let digest = SHA256.hash(data: Data(url.path.utf8))
            return digest.map { String(format: "%02x", $0) }.joined()
        }
        guard let handle = try? FileHandle(forReadingFrom: url),
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return UUID().uuidString
        }
        defer { try? handle.close() }
        let size = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        var hasher = SHA256()
        var sizeBytes = size
        hasher.update(data: Data(bytes: &sizeBytes, count: MemoryLayout<UInt64>.size))
        if let head = try? handle.read(upToCount: 65_536) {
            hasher.update(data: head)
        }
        if size > 65_536 {
            try? handle.seek(toOffset: size - 65_536)
            if let tail = try? handle.read(upToCount: 65_536) {
                hasher.update(data: tail)
            }
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
