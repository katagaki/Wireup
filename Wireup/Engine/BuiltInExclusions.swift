import Foundation

enum BuiltInExclusions {

    private static let extensions: Set<String> = [
        "ipsw", "xip", "xcarchive",
        "app", "download", "crdownload", "part", "partial", "opdownload", "aria2", "tmp"
    ]

    // Firefox reserves the final name with an empty file until the download finishes.
    static func excludes(name: String, size: Int64) -> Bool {
        size == 0 || extensions.contains((name as NSString).pathExtension.lowercased())
    }
}
