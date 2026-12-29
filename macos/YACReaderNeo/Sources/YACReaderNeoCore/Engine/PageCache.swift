import AppKit
import Foundation

/// Thread-safe LRU cache for decoded comic pages so large archives never exhaust memory.
public final class PageCache: @unchecked Sendable {
    private let cache = NSCache<NSNumber, NSImage>()
    private let lock = NSLock()

    public init(maxCostBytes: Int = 180 * 1024 * 1024, countLimit: Int = 16) {
        cache.totalCostLimit = maxCostBytes
        cache.countLimit = countLimit
    }

    public func image(forPage index: Int) -> NSImage? {
        lock.lock()
        defer { lock.unlock() }
        return cache.object(forKey: NSNumber(value: index))
    }

    public func insert(_ image: NSImage, forPage index: Int) {
        lock.lock()
        defer { lock.unlock() }
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: NSNumber(value: index), cost: max(1, cost))
    }

    public func removeAll() {
        lock.lock()
        defer { lock.unlock() }
        cache.removeAllObjects()
    }
}
