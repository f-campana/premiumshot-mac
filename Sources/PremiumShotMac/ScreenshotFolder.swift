import AppKit
import Foundation

/// Folder selection is independent of Save. No directory is enumerated until Open latest is requested.
enum ScreenshotFolder {
    static let bookmarkKey = "screenshotsFolderBookmark.v1"
    static let bookmarkBuildKey = "screenshotsFolderBookmarkBuild.v1"
    static var currentBuild: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unversioned"
    }

    // Ad-hoc signatures change identity across builds; revisit with Developer ID signing (FAB-10).
    static func requiresSelection(in defaults: UserDefaults, build: String = currentBuild) -> Bool {
        defaults.data(forKey: bookmarkKey) == nil || defaults.string(forKey: bookmarkBuildKey) != build
    }

    static func selected(in defaults: UserDefaults) throws -> URL {
        guard let data = defaults.data(forKey: bookmarkKey) else { return LatestScreenshot.folder }
        var stale = false
        let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI],
                          relativeTo: nil, bookmarkDataIsStale: &stale)
        if stale {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            try remember(url, in: defaults)
        }
        return url
    }

    static func remember(_ url: URL, in defaults: UserDefaults, build: String = currentBuild) throws {
        let data = try url.bookmarkData(options: .withSecurityScope,
                                        includingResourceValuesForKeys: nil, relativeTo: nil)
        defaults.set(data, forKey: bookmarkKey)
        defaults.set(build, forKey: bookmarkBuildKey)
    }

    static func isDenied(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoPermissionError { return true }
        if error.domain == NSPOSIXErrorDomain && [Int(EACCES), Int(EPERM)].contains(error.code) { return true }
        if let underlying = error.userInfo[NSUnderlyingErrorKey] as? Error { return isDenied(underlying) }
        return false
    }

    @MainActor static func openPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") else { return }
        NSWorkspace.shared.open(url)
    }
}
