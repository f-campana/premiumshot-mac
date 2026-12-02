import CoreServices
import Darwin
import Foundation

public enum LatestScreenshot {
    public static var folder: URL {
        let domain = UserDefaults.standard.persistentDomain(forName: "com.apple.screencapture")
        if let path = domain?["location"] as? String {
            return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
    }
    /// Metadata flags avoid assuming the screenshot's filename language. Only this directory is inspected.
    public static func find(in folder: URL) throws -> URL? {
        try find(in: folder, spotlightFlag: spotlightFlag)
    }

    static func find(in folder: URL, spotlightFlag: (URL) -> Bool) throws -> URL? {
        let candidates = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles])
        let extensions: Set<String> = ["png", "jpg", "jpeg", "heic", "heif", "tif", "tiff"]
        return candidates.compactMap { url -> (URL, Date)? in
            guard extensions.contains(url.pathExtension.lowercased()),
                let info = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
                info.isRegularFile == true,
                (spotlightFlag(url) || fileFlag(url))
            else { return nil }
            return (url, info.contentModificationDate ?? .distantPast)
        }.max { $0.1 < $1.1 }?.0
    }

    private static func spotlightFlag(_ url: URL) -> Bool {
        guard let item = MDItemCreateWithURL(nil, url as CFURL),
              let value = MDItemCopyAttribute(item, "kMDItemIsScreenCapture" as CFString) as? NSNumber
        else { return false }
        return value.boolValue
    }

    private static func fileFlag(_ url: URL) -> Bool {
        let name = "com.apple.metadata:kMDItemIsScreenCapture"
        return url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return false }
            let size = getxattr(path, name, nil, 0, 0, 0)
            guard size > 0, size <= 4096 else { return false }
            var bytes = [UInt8](repeating: 0, count: size)
            let count = getxattr(path, name, &bytes, size, 0, 0)
            guard count == size,
                  let value = try? PropertyListSerialization.propertyList(from: Data(bytes), options: [], format: nil),
                  CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID(),
                  let flag = value as? NSNumber else { return false }
            return flag.boolValue
        }
    }
}
