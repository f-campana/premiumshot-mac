import AppKit
import PremiumShotCore
import SwiftUI
import XCTest

@testable import PremiumShotMac

@MainActor final class PanelGeometryTests: XCTestCase {
    func testMaterialOutlineAndShadowUseFullSizeContinuousContourDuringResize() throws {
        let model = PanelModel(store: SessionStore())
        model.defaults = makeDefaults()
        let material = PanelMaterialView(model: model)
        let shadow = ShadowView(frame: .zero)
        // Include intermediate reveal sizes, not only the settled endpoints.
        for size in [
            CGSize(width: 600, height: 412), CGSize(width: 717, height: 412),
            CGSize(width: 844, height: 412), CGSize(width: 903, height: 527),
            CGSize(width: 960, height: 608), CGSize(width: 820, height: 500),
        ] {
            let bounds = CGRect(origin: .zero, size: size)
            material.setFrameSize(size)
            material.layoutSubtreeIfNeeded()
            let clip = try XCTUnwrap(material.layer?.mask as? CAShapeLayer)
            let expected = RoundedRectangle(cornerRadius: 26, style: .continuous).path(in: bounds).cgPath
            XCTAssertEqual(clip.path, expected, "Material silhouette at \(size)")
            let materialMask = try XCTUnwrap(material.maskImage)
            XCTAssertEqual(materialMask.capInsets.left, 52)
            XCTAssertEqual(materialMask.size, CGSize(width: 105, height: 105))
            let seed = RoundedRectangle(cornerRadius: 26, style: .continuous)
                .path(in: CGRect(origin: .zero, size: materialMask.size)).cgPath
            // Probe the retained corner, including its full continuous-curve reach.
            for y in stride(from: CGFloat(0.125), to: 52, by: 0.25) {
                for x in stride(from: CGFloat(0.125), to: 52, by: 0.25) {
                    let point = CGPoint(x: x, y: y)
                    XCTAssertEqual(
                        seed.contains(point), expected.contains(point), "Mask at \(size): \(point)")
                }
            }
            XCTAssertEqual(
                material.chrome.outline.path,
                RoundedRectangle(cornerRadius: 25.75, style: .continuous)
                    .path(in: bounds.insetBy(dx: 0.25, dy: 0.25)).cgPath)
            XCTAssertTrue(material.chrome.outline.animationKeys()?.isEmpty ?? true)
            let padding: CGFloat = 80
            let card = bounds.offsetBy(dx: padding, dy: padding)
            shadow.frame.size = CGSize(width: size.width + 2 * padding, height: size.height + 2 * padding)
            shadow.configure(card: card, weight: .light)
            let mask = try XCTUnwrap(shadow.layer?.mask as? CAShapeLayer)
            let exclusion = CGMutablePath()
            exclusion.addRect(shadow.bounds)
            exclusion.addPath(RoundedRectangle(cornerRadius: 26, style: .continuous).path(in: card).cgPath)
            XCTAssertEqual(mask.fillRule, .evenOdd)
            XCTAssertEqual(mask.path, exclusion)
            for (index, spread) in [CGFloat(-14), -2].enumerated() {
                let layer = try XCTUnwrap(shadow.layer?.sublayers?[index])
                XCTAssertEqual(
                    layer.shadowPath,
                    RoundedRectangle(cornerRadius: 26 + spread, style: .continuous)
                        .path(in: card.insetBy(dx: -spread, dy: -spread)).cgPath)
            }
        }
    }

    func testRoundRandomizeFocusFollowsFullCircularBody() throws {
        let model = PanelModel(store: SessionStore())
        let button = ActionButton(model: model)
        button.style = .roundIcon
        let focus = try drawFocused(button, model: model, size: CGSize(width: 32, height: 32))
        XCTAssertEqual(button.bodyRect, CGRect(x: 0, y: 0, width: 32, height: 32))
        XCTAssertEqual(
            focus.path, CGPath(ellipseIn: CGRect(x: -2, y: -2, width: 36, height: 36), transform: nil))
        XCTAssertEqual(focus.opacity, 1)
    }

    func testPrimaryCapsuleAndSwatchKeepHitTargetsAndParallelFocus() throws {
        let model = PanelModel(store: SessionStore())
        let copy = ActionButton(model: model)
        copy.style = .primary
        let focus = try drawFocused(copy, model: model, size: CGSize(width: 106, height: 38))
        XCTAssertEqual(copy.bounds.size, CGSize(width: 106, height: 38))
        XCTAssertEqual(copy.bodyRect, CGRect(x: 3.5, y: 3.5, width: 99, height: 31))
        XCTAssertEqual(
            focus.path,
            CGPath(
                roundedRect: CGRect(x: 1.5, y: 1.5, width: 103, height: 35),
                cornerWidth: 17.5, cornerHeight: 17.5, transform: nil))
        let swatch = ActionButton(model: model)
        swatch.style = .swatch(.clear)
        let ring = try drawFocused(swatch, model: model, size: CGSize(width: 38, height: 32))
        XCTAssertEqual(swatch.bodyRect, CGRect(x: 3, y: 4, width: 32, height: 24))
        XCTAssertEqual(
            ring.path,
            CGPath(
                roundedRect: CGRect(x: -0.5, y: 0.5, width: 39, height: 31),
                cornerWidth: 11.5, cornerHeight: 11.5, transform: nil))
    }

    private func drawFocused(_ button: ActionButton, model: PanelModel, size: CGSize) throws -> CAShapeLayer {
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
            backing: .buffered, defer: false)
        window.contentView = button
        button.frame = CGRect(origin: .zero, size: size)
        XCTAssertTrue(window.makeFirstResponder(button))
        model.keyboardFocus = true
        let image = NSImage(size: size)
        image.lockFocus()
        button.draw(button.bounds)
        image.unlockFocus()
        let focus = try XCTUnwrap(button.layer?.sublayers?.compactMap { $0 as? CAShapeLayer }.first)
        window.contentView = nil
        return focus
    }
}
