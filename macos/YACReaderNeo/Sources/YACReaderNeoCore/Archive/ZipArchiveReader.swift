import Foundation
import zlib

public struct ZipEntry: Sendable {
    public let name: String
    public let compressionMethod: UInt16
    public let compressedSize: UInt64
    public let uncompressedSize: UInt64
    public let localHeaderOffset: UInt64
}

public enum ZipArchiveError: Error, LocalizedError {
    case cannotOpenFile(String)
    case invalidZipStructure
    case entryNotFound(String)
    case unsupportedCompression(UInt16)
    case decompressionFailed

    public var errorDescription: String? {
        switch self {
        case .cannotOpenFile(let path): return "Cannot open archive: \(path)"
        case .invalidZipStructure: return "Corrupted or invalid ZIP/CBZ archive"
        case .entryNotFound(let name): return "Entry not found: \(name)"
        case .unsupportedCompression(let method): return "Unsupported ZIP compression method: \(method)"
        case .decompressionFailed: return "Failed to decompress ZIP entry"
        }
    }
}

/// Random-access ZIP/CBZ/EPUB reader that parses the Central Directory and streams individual entries on demand.
public final class ZipArchiveReader {
    private let fileURL: URL
    private let fileSize: UInt64
    public private(set) var entries: [ZipEntry] = []
    private var entriesByName: [String: ZipEntry] = [:]

    public init(url: URL) throws {
        self.fileURL = url
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        self.fileSize = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        try parseCentralDirectory()
    }

    private func parseCentralDirectory() throws {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        guard fileSize >= 22 else { throw ZipArchiveError.invalidZipStructure }
        let tailLen = min(fileSize, 65_557)
        let tailOffset = fileSize - tailLen
        try handle.seek(toOffset: tailOffset)
        guard let tailData = try handle.read(upToCount: Int(tailLen)) else {
            throw ZipArchiveError.invalidZipStructure
        }

        // Find End of Central Directory signature 0x06054b50
        let eocdSig: [UInt8] = [0x50, 0x4B, 0x05, 0x06]
        var eocdPos: Int? = nil
        if tailData.count >= 22 {
            for i in stride(from: tailData.count - 22, through: 0, by: -1) {
                if tailData[i] == eocdSig[0] && tailData[i+1] == eocdSig[1] && tailData[i+2] == eocdSig[2] && tailData[i+3] == eocdSig[3] {
                    eocdPos = i
                    break
                }
            }
        }
        guard let pos = eocdPos else { throw ZipArchiveError.invalidZipStructure }

        let totalEntries = Int(readUInt16(tailData, pos + 10))
        let cdSize = Int(readUInt32(tailData, pos + 12))
        let cdOffset = UInt64(readUInt32(tailData, pos + 16))

        guard cdOffset + UInt64(cdSize) <= fileSize else {
            throw ZipArchiveError.invalidZipStructure
        }

        try handle.seek(toOffset: cdOffset)
        guard let cdData = try handle.read(upToCount: cdSize), cdData.count == cdSize else {
            throw ZipArchiveError.invalidZipStructure
        }

        var cursor = 0
        var parsed: [ZipEntry] = []
        parsed.reserveCapacity(totalEntries)

        while cursor + 46 <= cdData.count {
            guard cdData[cursor] == 0x50 && cdData[cursor+1] == 0x4B && cdData[cursor+2] == 0x01 && cdData[cursor+3] == 0x02 else {
                break
            }
            let method = readUInt16(cdData, cursor + 10)
            let compSize = UInt64(readUInt32(cdData, cursor + 20))
            let uncompSize = UInt64(readUInt32(cdData, cursor + 24))
            let nameLen = Int(readUInt16(cdData, cursor + 28))
            let extraLen = Int(readUInt16(cdData, cursor + 30))
            let commentLen = Int(readUInt16(cdData, cursor + 32))
            let localOffset = UInt64(readUInt32(cdData, cursor + 42))

            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLen
            guard nameEnd <= cdData.count else { break }

            let nameData = cdData.subdata(in: nameStart..<nameEnd)
            let name = String(data: nameData, encoding: .utf8) ?? String(data: nameData, encoding: .isoLatin1) ?? ""
            let entry = ZipEntry(
                name: name,
                compressionMethod: method,
                compressedSize: compSize,
                uncompressedSize: uncompSize,
                localHeaderOffset: localOffset
            )
            parsed.append(entry)
            entriesByName[name] = entry
            cursor = nameEnd + extraLen + commentLen
        }

        self.entries = parsed
    }

    public func readEntry(named name: String) throws -> Data {
        guard let entry = entriesByName[name] else {
            throw ZipArchiveError.entryNotFound(name)
        }
        return try readEntry(entry)
    }

    public func readEntry(_ entry: ZipEntry) throws -> Data {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        try handle.seek(toOffset: entry.localHeaderOffset)
        guard let lfh = try handle.read(upToCount: 30), lfh.count == 30 else {
            throw ZipArchiveError.invalidZipStructure
        }
        guard lfh[0] == 0x50 && lfh[1] == 0x4B && lfh[2] == 0x03 && lfh[3] == 0x04 else {
            throw ZipArchiveError.invalidZipStructure
        }

        let nameLen = UInt64(readUInt16(lfh, 26))
        let extraLen = UInt64(readUInt16(lfh, 28))
        let dataOffset = entry.localHeaderOffset + 30 + nameLen + extraLen

        try handle.seek(toOffset: dataOffset)
        guard let compressed = try handle.read(upToCount: Int(entry.compressedSize)) else {
            throw ZipArchiveError.decompressionFailed
        }

        switch entry.compressionMethod {
        case 0: // Stored
            return compressed
        case 8: // Deflate
            return try inflateRaw(compressed, expectedSize: Int(entry.uncompressedSize))
        default:
            throw ZipArchiveError.unsupportedCompression(entry.compressionMethod)
        }
    }

    private func inflateRaw(_ data: Data, expectedSize: Int) throws -> Data {
        if data.isEmpty { return Data() }
        var stream = z_stream()
        let initStatus = inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard initStatus == Z_OK else { throw ZipArchiveError.decompressionFailed }
        defer { inflateEnd(&stream) }

        var output = Data(capacity: max(expectedSize, data.count * 2))
        let chunkSize = 65_536
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        return try data.withUnsafeBytes { (rawBuf: UnsafeRawBufferPointer) -> Data in
            guard let basePtr = rawBuf.bindMemory(to: Bytef.self).baseAddress else {
                throw ZipArchiveError.decompressionFailed
            }
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: basePtr)
            stream.avail_in = uInt(data.count)

            while true {
                let status: Int32 = buffer.withUnsafeMutableBytes { outBuf in
                    stream.next_out = outBuf.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(chunkSize)
                    return inflate(&stream, Z_NO_FLUSH)
                }
                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    output.append(buffer, count: produced)
                }
                if status == Z_STREAM_END {
                    break
                }
                if status != Z_OK {
                    throw ZipArchiveError.decompressionFailed
                }
            }
            return output
        }
    }

    private func readUInt16(_ data: Data, _ offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private func readUInt32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
        | (UInt32(data[offset + 1]) << 8)
        | (UInt32(data[offset + 2]) << 16)
        | (UInt32(data[offset + 3]) << 24)
    }
}
