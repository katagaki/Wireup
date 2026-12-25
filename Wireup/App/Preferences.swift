import Foundation

@MainActor
enum Preferences {

    private static let defaults = UserDefaults.standard
    private static let pausedKey = "IsPaused"
    private static let rulesKey = "ExclusionRules"
    private static let startDateKey = "StartDate"

    static var isPaused: Bool {
        get { defaults.bool(forKey: pausedKey) }
        set { defaults.set(newValue, forKey: pausedKey) }
    }

    static var startDate: Date? {
        get { defaults.object(forKey: startDateKey) as? Date }
        set { defaults.set(newValue, forKey: startDateKey) }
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
