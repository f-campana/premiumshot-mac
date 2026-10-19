import AppKit
import SwiftUI

/// Editor chrome only. Rendered screenshot corners belong to PremiumShotCore.
enum PanelGeometry {
    static let wellInset: CGFloat = 12
    static let wellRadius: CGFloat = 14
    static let cardRadius = wellInset + wellRadius
    static var card: RoundedRectangle { RoundedRectangle(cornerRadius: cardRadius, style: .continuous) }
    static var well: RoundedRectangle { RoundedRectangle(cornerRadius: wellRadius, style: .continuous) }

    static func cardPath(in rect: CGRect, spread: CGFloat = 0) -> CGPath {
        RoundedRectangle(cornerRadius: max(0, cardRadius + spread), style: .continuous)
            .path(in: rect.insetBy(dx: -spread, dy: -spread)).cgPath
    }

    // Continuous corners reach beyond the nominal radius. Keep two radii on
    // each side of the stretchable pixel, verified against full-size paths.
    static let materialCornerExtent = cardRadius * 2
    @MainActor static let materialMask: NSImage = {
        let edge = materialCornerExtent * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(cgPath: cardPath(in: rect)).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(
            top: materialCornerExtent, left: materialCornerExtent,
            bottom: materialCornerExtent, right: materialCornerExtent)
        image.resizingMode = .stretch
        return image
    }()
}

/// The visible body and its focus outline use the same shape and parallel offset.
enum ControlContour: Equatable {
    case rounded(CGFloat)
    case capsule, ellipse

    func path(in rect: CGRect, outset: CGFloat = 0) -> CGPath {
        let expanded = rect.insetBy(dx: -outset, dy: -outset)
        switch self {
        case .rounded(let radius):
            return CGPath(
                roundedRect: expanded, cornerWidth: max(0, radius + outset),
                cornerHeight: max(0, radius + outset), transform: nil)
        case .capsule:
            let radius = min(expanded.width, expanded.height) / 2
            return CGPath(roundedRect: expanded, cornerWidth: radius, cornerHeight: radius, transform: nil)
        case .ellipse:
            return CGPath(ellipseIn: expanded, transform: nil)
        }
    }
}

struct ControlOutline: Shape {
    let contour: ControlContour
    var outset: CGFloat = 0
    func path(in rect: CGRect) -> Path { Path(contour.path(in: rect, outset: outset)) }
}

/// Full-size vector clipping avoids stretching a tiny continuous-corner mask.
/// Its outline follows the actual window, even while endpoint content is being revealed.
@MainActor final class PanelChrome {
    let clip = CAShapeLayer()
    let outline = CAShapeLayer()

    func update(in view: NSVisualEffectView) {
        view.wantsLayer = true
        // AppKit masks the backdrop material separately from the subviews.
        if view.maskImage !== PanelGeometry.materialMask { view.maskImage = PanelGeometry.materialMask }
        guard let layer = view.layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        clip.frame = view.bounds
        clip.path = PanelGeometry.cardPath(in: view.bounds)
        layer.mask = clip
        outline.frame = view.bounds
        outline.path = PanelGeometry.cardPath(in: view.bounds, spread: -0.25)
        outline.fillColor = NSColor.clear.cgColor
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            outline.strokeColor = NSColor.labelColor.withAlphaComponent(0.10).cgColor
        }
        outline.lineWidth = 0.5
        outline.zPosition = 1_000
        if outline.superlayer !== layer { layer.addSublayer(outline) }
        CATransaction.commit()
    }
}
