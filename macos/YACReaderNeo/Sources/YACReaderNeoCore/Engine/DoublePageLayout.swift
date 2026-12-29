import CoreGraphics
import Foundation

public enum PageShape: Sendable {
    case unknown
    case portrait
    case wide
}

public struct PageSpread: Equatable, Sendable {
    public let primaryIndex: Int
    public let secondaryIndex: Int?

    public var pages: [Int] {
        if let sec = secondaryIndex {
            return [primaryIndex, sec]
        }
        return [primaryIndex]
    }
}

/// Computes YACReader-compatible double-page spreads with wide-page awareness, cover-single-page, and manual pairing offset.
public struct DoublePageLayout: Sendable {
    public var pageShapes: [PageShape]
    public var coverIsSinglePage: Bool
    public var offset: Int

    public init(pageCount: Int, coverIsSinglePage: Bool = true, offset: Int = 0) {
        self.pageShapes = Array(repeating: .unknown, count: max(0, pageCount))
        self.coverIsSinglePage = coverIsSinglePage
        self.offset = offset
    }

    public mutating func updateShape(at index: Int, size: CGSize) {
        guard index >= 0 && index < pageShapes.count, size.height > 0 else { return }
        pageShapes[index] = (size.width / size.height) > 1.05 ? .wide : .portrait
    }

    public func spread(containing pageIndex: Int) -> PageSpread {
        let count = pageShapes.count
        guard count > 0 else { return PageSpread(primaryIndex: 0, secondaryIndex: nil) }
        let idx = max(0, min(pageIndex, count - 1))

        if coverIsSinglePage && idx == 0 && offset == 0 {
            return PageSpread(primaryIndex: 0, secondaryIndex: nil)
        }
        if pageShapes[idx] == .wide {
            return PageSpread(primaryIndex: idx, secondaryIndex: nil)
        }

        // Walk forward from start to determine exact pairing
        var cursor = 0
        if coverIsSinglePage && offset == 0 {
            cursor = 1
        } else if offset != 0 && count > 1 {
            // Shift pairing by 1
            if idx == 0 {
                return PageSpread(primaryIndex: 0, secondaryIndex: nil)
            }
            cursor = 1
        }

        while cursor < count {
            if pageShapes[cursor] == .wide {
                if cursor == idx {
                    return PageSpread(primaryIndex: cursor, secondaryIndex: nil)
                }
                cursor += 1
                continue
            }

            let next = cursor + 1
            if next < count && pageShapes[next] != .wide {
                if idx == cursor || idx == next {
                    return PageSpread(primaryIndex: cursor, secondaryIndex: next)
                }
                cursor += 2
            } else {
                if idx == cursor {
                    return PageSpread(primaryIndex: cursor, secondaryIndex: nil)
                }
                cursor += 1
            }
        }

        return PageSpread(primaryIndex: idx, secondaryIndex: nil)
    }

    public func nextSpreadStart(from currentPage: Int) -> Int {
        let current = spread(containing: currentPage)
        let lastInSpread = current.secondaryIndex ?? current.primaryIndex
        return min(max(0, pageShapes.count - 1), lastInSpread + 1)
    }

    public func previousSpreadStart(from currentPage: Int) -> Int {
        let current = spread(containing: currentPage)
        let prevIdx = max(0, current.primaryIndex - 1)
        return spread(containing: prevIdx).primaryIndex
    }
}
