import Darwin
import Foundation
import XCTest
@testable import PremiumShotMac

final class LatestScreenshotTests: XCTestCase {
    func testFreshFileFlagWorksBeforeSpotlightAndKeepsFilteringAndOrdering() throws {
        let folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func file(_ name: String, _ date: TimeInterval, flag: Bool?) throws -> URL {
            let url = folder.appendingPathComponent(name)
            try Data().write(to: url)
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: date)], ofItemAtPath: url.path)
            if let flag {
                let data = try PropertyListSerialization.data(fromPropertyList: flag, format: .binary, options: 0)
                let result = data.withUnsafeBytes { bytes in
                    setxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", bytes.baseAddress, bytes.count, 0, 0)
                }
                XCTAssertEqual(result, 0)
            }
            return url
        }
        _ = try file("older.png", 1, flag: true)
        let fresh = try file("fresh.heic", 2, flag: true)
        _ = try file("not-a-screenshot.png", 3, flag: false)
        _ = try file("unflagged.png", 4, flag: nil)
        _ = try file("not-an-image.txt", 5, flag: true)
        XCTAssertEqual(try LatestScreenshot.find(in: folder, spotlightFlag: { _ in false })?.lastPathComponent, fresh.lastPathComponent)
        let spotlight = try file("indexed.jpg", 6, flag: nil)
        XCTAssertEqual(try LatestScreenshot.find(in: folder, spotlightFlag: { $0.lastPathComponent == spotlight.lastPathComponent })?.lastPathComponent, spotlight.lastPathComponent)
    }
}
