import Foundation

struct ExclusionRule: Codable, Hashable, Identifiable, Sendable {

    enum Condition: Codable, Hashable, Sendable {
        case fileExtension(String)
        case nameContains(String)
        case largerThan(FileSize)
        case smallerThan(FileSize)
    }

    var id = UUID()
    var condition: Condition

    func excludes(name: String, size: Int64) -> Bool {
        switch condition {
        case .fileExtension(let fileExtension):
            !fileExtension.isEmpty && name.lowercased().hasSuffix("." + fileExtension.lowercased())
        case .nameContains(let text):
            !text.isEmpty && name.localizedStandardContains(text)
        case .largerThan(let limit):
            size > limit.bytes
        case .smallerThan(let limit):
            size < limit.bytes
        }
    }
}

struct FileSize: Codable, Hashable, Sendable {

    enum Unit: String, Codable, CaseIterable, Sendable {
        case kilobytes = "KB"
        case megabytes = "MB"
        case gigabytes = "GB"

        var bytes: Double {
            switch self {
            case .kilobytes: 1_000
            case .megabytes: 1_000_000
            case .gigabytes: 1_000_000_000
            }
        }
    }

    static let maximumAmount = 1_000_000.0

    var amount: Double
    var unit: Unit

    var bytes: Int64 {
        Int64(min(max(amount, 0), Self.maximumAmount) * unit.bytes)
    }
}
