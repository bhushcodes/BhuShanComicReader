import Foundation

public struct RemoteLibraryInfo: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let uuid: String?
}

public struct RemoteFolderItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let isFolder: Bool
    public let hash: String?
    public let numPages: Int
    public let currentPage: Int
    public let fileSize: Int64
    public let isRead: Bool
}

/// Client for YACReaderLibraryServer (/v2 REST API).
public final class YACReaderServerClient: Sendable {
    private let session: URLSession
    private let requestId = UUID().uuidString

    public init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        self.session = URLSession(configuration: config)
    }

    private func normalizedBase(_ rawURL: String) -> URL? {
        var str = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !str.hasPrefix("http://") && !str.hasPrefix("https://") {
            str = "http://" + str
        }
        while str.hasSuffix("/") { str.removeLast() }
        return URL(string: str)
    }

    private func makeRequest(url: URL, method: String = "GET", body: Data? = nil) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(requestId, forHTTPHeaderField: "x-request-id")
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    public func fetchServerVersion(baseURL: String) async throws -> String {
        guard let base = normalizedBase(baseURL) else { throw URLError(.badURL) }
        let url = base.appendingPathComponent("v2/version")
        let (data, _) = try await session.data(for: makeRequest(url: url))
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Unknown"
    }

    public func fetchLibraries(baseURL: String) async throws -> [RemoteLibraryInfo] {
        guard let base = normalizedBase(baseURL) else { throw URLError(.badURL) }
        let url = base.appendingPathComponent("v2/libraries")
        let (data, _) = try await session.data(for: makeRequest(url: url))
        if let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            return arr.compactMap { dict in
                guard let name = dict["name"] as? String else { return nil }
                let idVal = dict["id"].map { "\($0)" } ?? "0"
                return RemoteLibraryInfo(id: idVal, name: name, uuid: dict["uuid"] as? String)
            }
        }
        return []
    }

    public func fetchFolderContent(baseURL: String, libraryId: String, folderId: String = "1") async throws -> [RemoteFolderItem] {
        guard let base = normalizedBase(baseURL) else { throw URLError(.badURL) }
        let url = base.appendingPathComponent("v2/library/\(libraryId)/folder/\(folderId)/content")
        let (data, _) = try await session.data(for: makeRequest(url: url))
        guard let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return arr.compactMap { item in
            let type = item["type"] as? String ?? ""
            let id = item["id"].map { "\($0)" } ?? UUID().uuidString
            if type == "folder" {
                let name = item["folder_name"] as? String ?? item["name"] as? String ?? "Folder"
                return RemoteFolderItem(id: id, name: name, isFolder: true, hash: nil, numPages: 0, currentPage: 1, fileSize: 0, isRead: false)
            } else {
                let name = item["file_name"] as? String ?? item["title"] as? String ?? "Comic"
                return RemoteFolderItem(
                    id: id,
                    name: name,
                    isFolder: false,
                    hash: item["hash"] as? String,
                    numPages: item["num_pages"] as? Int ?? 0,
                    currentPage: item["current_page"] as? Int ?? 1,
                    fileSize: (item["file_size"] as? NSNumber)?.int64Value ?? 0,
                    isRead: (item["read"] as? Bool) ?? ((item["read"] as? Int ?? 0) != 0)
                )
            }
        }
    }

    public func coverURL(baseURL: String, libraryId: String, hash: String) -> URL? {
        normalizedBase(baseURL)?.appendingPathComponent("v2/library/\(libraryId)/cover/\(hash)")
    }

    public func openRemoteComic(baseURL: String, libraryId: String, comicId: String) async throws -> Int {
        guard let base = normalizedBase(baseURL) else { throw URLError(.badURL) }
        let url = base.appendingPathComponent("v2/library/\(libraryId)/comic/\(comicId)/remote")
        let (data, _) = try await session.data(for: makeRequest(url: url))
        let text = String(data: data, encoding: .utf8) ?? ""
        for line in text.components(separatedBy: .newlines) {
            if line.hasPrefix("numPages:") {
                let val = line.replacingOccurrences(of: "numPages:", with: "").trimmingCharacters(in: .whitespaces)
                if let pages = Int(val) { return pages }
            }
        }
        return 0
    }

    public func fetchRemotePage(baseURL: String, libraryId: String, comicId: String, page: Int) async throws -> Data {
        guard let base = normalizedBase(baseURL) else { throw URLError(.badURL) }
        let url = base.appendingPathComponent("v2/library/\(libraryId)/comic/\(comicId)/page/\(page)/remote")
        let (data, _) = try await session.data(for: makeRequest(url: url))
        return data
    }

    public func updateRemoteProgress(baseURL: String, libraryId: String, comicId: String, currentPage: Int) async throws {
        guard let base = normalizedBase(baseURL) else { throw URLError(.badURL) }
        let url = base.appendingPathComponent("v2/library/\(libraryId)/comic/\(comicId)/update")
        let body = "currentPage=\(currentPage)".data(using: .utf8)
        var req = makeRequest(url: url, method: "POST", body: body)
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        _ = try await session.data(for: req)
    }

    public func downloadComicFile(baseURL: String, libraryId: String, comicId: String, fileName: String, to directory: URL) async throws -> URL {
        guard let base = normalizedBase(baseURL) else { throw URLError(.badURL) }
        let url = base.appendingPathComponent("v3/library/\(libraryId)/comic/\(comicId)/file")
        let (tempURL, _) = try await session.download(for: makeRequest(url: url))
        let destURL = directory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: destURL.path) {
            try FileManager.default.removeItem(at: destURL)
        }
        try FileManager.default.moveItem(at: tempURL, to: destURL)
        return destURL
    }
}
