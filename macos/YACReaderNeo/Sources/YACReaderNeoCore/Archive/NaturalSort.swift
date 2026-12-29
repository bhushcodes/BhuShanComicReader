import Foundation

public enum NaturalSort {
    /// Compares two strings using natural numeric ordering (matching YACReader's qnaturalsorting).
    public static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        lhs.localizedStandardCompare(rhs)
    }

    public static func sort(_ items: [String]) -> [String] {
        items.sorted { compare($0, $1) == .orderedAscending }
    }
}
