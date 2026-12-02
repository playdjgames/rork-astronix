import CoreGraphics
import UIKit

/// Original vector silhouettes for every craft in the game.
/// Player art points up; every enemy silhouette points down toward the player.
enum ShipArt {
    static func path(for kind: EnemyKind, size: CGSize) -> CGPath {
        let w = size.width
        let h = size.height
        switch kind {
        case .scout:
            return polygon([
                (0, -0.50), (0.42, 0.16), (0.20, 0.06), (0.26, 0.50),
                (0, 0.28), (-0.26, 0.50), (-0.20, 0.06), (-0.42, 0.16),
            ], w, h)
        case .striker:
            return polygon([
                (0, -0.50), (0.16, -0.20), (0.50, -0.04), (0.45, 0.18),
                (0.18, 0.10), (0.28, 0.50), (0, 0.30), (-0.28, 0.50),
                (-0.18, 0.10), (-0.45, 0.18), (-0.50, -0.04), (-0.16, -0.20),
            ], w, h)
        case .phantom:
            return polygon([
                (0, -0.50), (0.50, 0.08), (0.22, 0.02), (0.11, 0.50),
                (0, 0.34), (-0.11, 0.50), (-0.22, 0.02), (-0.50, 0.08),
            ], w, h)
        case .guardian:
            return polygon([
                (0, -0.50), (0.30, -0.36), (0.46, -0.10), (0.50, 0.18),
                (0.26, 0.46), (0, 0.34), (-0.26, 0.46), (-0.50, 0.18),
                (-0.46, -0.10), (-0.30, -0.36),
            ], w, h)
        case .elite:
            return polygon([
                (0, -0.50), (0.13, -0.26), (0.52, -0.10), (0.36, 0.04),
                (0.50, 0.30), (0.20, 0.20), (0.25, 0.50), (0, 0.30),
                (-0.25, 0.50), (-0.20, 0.20), (-0.50, 0.30), (-0.36, 0.04),
                (-0.52, -0.10), (-0.13, -0.26),
            ], w, h)
        }
    }

    static func playerPath(size: CGSize) -> CGPath {
        polygon([
            (0, 0.50), (0.11, 0.14), (0.20, 0.10), (0.50, -0.16),
            (0.36, -0.32), (0.13, -0.22), (0.07, -0.40), (0, -0.30),
            (-0.07, -0.40), (-0.13, -0.22), (-0.36, -0.32), (-0.50, -0.16),
            (-0.20, 0.10), (-0.11, 0.14),
        ], size.width, size.height)
    }

    /// Wide command-ship hull with flanking prongs.
    static func bossPath(size: CGSize) -> CGPath {
        polygon([
            (0, -0.50), (0.16, -0.30), (0.34, -0.34), (0.30, -0.12),
            (0.50, -0.02), (0.44, 0.16), (0.26, 0.10), (0.33, 0.44),
            (0.15, 0.36), (0.10, 0.50), (-0.10, 0.50), (-0.15, 0.36),
            (-0.33, 0.44), (-0.26, 0.10), (-0.44, 0.16), (-0.50, -0.02),
            (-0.30, -0.12), (-0.34, -0.34), (-0.16, -0.30),
        ], size.width, size.height)
    }

    /// Small ship glyph used for the lives indicator in the HUD.
    static func lifeGlyphPath(size: CGSize) -> CGPath {
        polygon([
            (0, 0.50), (0.16, 0.02), (0.50, -0.20), (0.30, -0.34),
            (0.10, -0.24), (0, -0.42), (-0.10, -0.24), (-0.30, -0.34),
            (-0.50, -0.20), (-0.16, 0.02),
        ], size.width, size.height)
    }

    private static func polygon(_ points: [(CGFloat, CGFloat)], _ w: CGFloat, _ h: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for (index, point) in points.enumerated() {
            let p = CGPoint(x: point.0 * w, y: point.1 * h)
            if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}
