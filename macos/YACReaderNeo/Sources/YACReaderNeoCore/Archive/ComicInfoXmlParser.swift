import Foundation

/// Parses ComicRack / YACReader ComicInfo.xml metadata embedded inside comic archives.
public final class ComicInfoXmlParser: NSObject, XMLParserDelegate {
    private var currentElement = ""
    private var currentText = ""
    private var metadata = ComicMetadata()
    private var year = ""
    private var month = ""
    private var day = ""
    private var isMangaFlag = false

    public static func parse(data: Data) -> (metadata: ComicMetadata, isManga: Bool) {
        let instance = ComicInfoXmlParser()
        let parser = XMLParser(data: data)
        parser.delegate = instance
        parser.parse()
        instance.finalizeDate()
        return (instance.metadata, instance.isMangaFlag)
    }

    private func finalizeDate() {
        if !year.isEmpty || !month.isEmpty || !day.isEmpty {
            let d = day.isEmpty ? "01" : String(format: "%02d", Int(day) ?? 1)
            let m = month.isEmpty ? "01" : String(format: "%02d", Int(month) ?? 1)
            let y = year.isEmpty ? "" : year
            if !y.isEmpty {
                metadata.publicationDate = "\(d)/\(m)/\(y)"
            }
        }
    }

    public func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName
        currentText = ""
    }

    public func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    public func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let val = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !val.isEmpty else {
            currentElement = ""
            return
        }
        switch elementName {
        case "Title": metadata.title = val
        case "Series": metadata.series = val
        case "Number": metadata.number = val
        case "Volume": metadata.volume = val
        case "Publisher": metadata.publisher = val
        case "Writer": metadata.writer = val
        case "Penciller":
            metadata.penciller = val
            if metadata.artist.isEmpty { metadata.artist = val }
        case "Inker": metadata.inker = val
        case "Colorist": metadata.colorist = val
        case "Letterer": metadata.letterer = val
        case "CoverArtist": metadata.coverArtist = val
        case "Editor": metadata.editor = val
        case "Genre": metadata.genre = val
        case "Summary": metadata.synopsis = val
        case "StoryArc": metadata.storyArc = val
        case "Characters": metadata.characters = val
        case "Tags": metadata.tags = val
        case "Notes": metadata.notes = val
        case "Year": year = val
        case "Month": month = val
        case "Day": day = val
        case "Manga":
            if val.lowercased() == "yes" || val.lowercased() == "yesandrighttoleft" {
                isMangaFlag = true
            }
        case "Web":
            // Extract ComicVine issue ID if present (matching YACReader xml_info_parser.cpp)
            if val.contains("comicvine"), let last = val.split(separator: "/").last {
                let digits = last.replacingOccurrences(of: "4000-", with: "")
                if digits.allSatisfy(\.isNumber) {
                    metadata.comicVineID = digits
                }
            }
        default:
            break
        }
        currentElement = ""
    }
}
