import Foundation

@MainActor
enum Preferences {

    static let defaultSourceFolder: URL = .downloadsDirectory
    static let iCloudDriveFolder: URL = URL.libraryDirectory.appending(
        path: "Mobile Documents/com~apple~CloudDocs",
        directoryHint: .isDirectory
    )
    static let defaultDestinationFolder: URL = iCloudDriveFolder.appending(
        path: "Downloads",
        directoryHint: .isDirectory
    )

    private static let defaults = UserDefaults.standard
    private static let pausedKey = "IsPaused"
    private static let rulesKey = "ExclusionRules"
    private static let startDateKey = "StartDate"
    private static let sourceFolderKey = "SourceFolder"
    private static let destinationFolderKey = "DestinationFolder"

    static var isPaused: Bool {
        get { defaults.bool(forKey: pausedKey) }
        set { defaults.set(newValue, forKey: pausedKey) }
    }

    static var startDate: Date? {
        get { defaults.object(forKey: startDateKey) as? Date }
        set { defaults.set(newValue, forKey: startDateKey) }
    }

    static var sourceFolder: URL {
        get {
            guard let path = defaults.string(forKey: sourceFolderKey), !path.isEmpty else {
                return defaultSourceFolder
            }
            return URL(filePath: path, directoryHint: .isDirectory)
        }
        set {
            let standardized = newValue.standardizedFileURL
            if standardized == defaultSourceFolder.standardizedFileURL {
                defaults.removeObject(forKey: sourceFolderKey)
            } else {
                defaults.set(standardized.path(percentEncoded: false), forKey: sourceFolderKey)
            }
        }
    }

    static var destinationFolder: URL {
        get {
            guard let path = defaults.string(forKey: destinationFolderKey), !path.isEmpty else {
                return defaultDestinationFolder
            }
            return URL(filePath: path, directoryHint: .isDirectory)
        }
        set {
            let standardized = newValue.standardizedFileURL
            if standardized == defaultDestinationFolder.standardizedFileURL {
                defaults.removeObject(forKey: destinationFolderKey)
            } else {
                defaults.set(standardized.path(percentEncoded: false), forKey: destinationFolderKey)
            }
        }
    }

    static func displayName(for url: URL) -> String {
        let standardized = url.standardizedFileURL
        let iCloud = iCloudDriveFolder.standardizedFileURL
        let iCloudPath = iCloud.path(percentEncoded: false)
        let folderPath = standardized.path(percentEncoded: false)
        let iCloudDisplayName: String
        if FileManager.default.fileExists(atPath: iCloudPath) {
            let name = FileManager.default.displayName(atPath: iCloudPath)
            iCloudDisplayName = name == "com~apple~CloudDocs" ? "iCloud Drive" : name
        } else {
            iCloudDisplayName = "iCloud Drive"
        }
        if standardized == iCloud {
            return iCloudDisplayName
        }
        let prefix = iCloudPath.hasSuffix("/") ? iCloudPath : iCloudPath + "/"
        if folderPath.hasPrefix(prefix) {
            let folderName = FileManager.default.displayName(atPath: folderPath)
            return "\(iCloudDisplayName) / \(folderName)"
        }
        return FileManager.default.displayName(atPath: folderPath)
    }

    static func loadRules() throws -> [ExclusionRule] {
        guard let data = defaults.data(forKey: rulesKey) else { return [] }
        return try JSONDecoder().decode([ExclusionRule].self, from: data)
    }

    static func saveRules(_ rules: [ExclusionRule]) {
        do {
            defaults.set(try JSONEncoder().encode(rules), forKey: rulesKey)
        } catch {
            NSLog("Could not save exclusion rules: %@", error as NSError)
        }
    }
}
