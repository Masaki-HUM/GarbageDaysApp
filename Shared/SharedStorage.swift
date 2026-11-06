import Foundation

/// Where the app and the widget both read the saved data: an App Group
/// named after the app's bundle id (`group.<app bundle id>`).
enum SharedStorage {
    static let stateKey = "gomiday.state.v1"

    /// The app's bundle id, also when running inside the widget (`<app id>.widget`).
    static var appBundleID: String {
        let id = Bundle.main.bundleIdentifier ?? "com.example.gomiday"
        return id.hasSuffix(".widget") ? String(id.dropLast(".widget".count)) : id
    }

    static var appGroupID: String { "group.\(appBundleID)" }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    /// nil when the App Group isn't available (e.g. signing without it).
    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    static func loadState() -> AppState? {
        guard let data = defaults.data(forKey: stateKey) else { return nil }
        return try? JSONDecoder().decode(AppState.self, from: data)
    }

    static func save(_ state: AppState) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: stateKey)
        }
    }

    /// Data saved by versions before the widget lived in the app's own defaults.
    static func migrateFromStandardDefaults() {
        guard defaults.data(forKey: stateKey) == nil,
              let old = UserDefaults.standard.data(forKey: stateKey) else { return }
        defaults.set(old, forKey: stateKey)
    }
}
