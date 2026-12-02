import SpriteKit
import UIKit

/// Procedural textures and particle effects for the neon battlefield.
enum FX {
    static let spark: SKTexture = softDot(diameter: 36)
    static let star: SKTexture = softDot(diameter: 12)

    /// Radial-gradient dot used for every particle and star.
    static func softDot(diameter: CGFloat) -> SKTexture {
        let size = CGSize(width: diameter, height: diameter)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let colors = [
                UIColor.white.withAlphaComponent(1).cgColor,
                UIColor.white.withAlphaComponent(0.55).cgColor,
                UIColor.white.withAlphaComponent(0).cgColor,
            ] as CFArray
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 0.35, 1]
            ) else { return }
            let center = CGPoint(x: diameter / 2, y: diameter / 2)
            context.cgContext.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: diameter / 2,
                options: []
            )
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        return texture
    }

    /// Symbol glyph rendered into a texture, used for power-up capsules.
    static func symbol(_ name: String, tint: UIColor, pointSize: CGFloat) -> SKTexture? {
        let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .heavy)
        guard let image = UIImage(systemName: name, withConfiguration: config)?
            .withTintColor(tint, renderingMode: .alwaysOriginal) else { return nil }
        return SKTexture(image: image)
    }

    static func burst(
        color: UIColor,
        count: Int,
        speed: CGFloat,
        scale: CGFloat,
        lifetime: CGFloat
    ) -> SKEmitterNode {
        let emitter = SKEmitterNode()
        emitter.particleTexture = spark
        emitter.particleBirthRate = 3000
        emitter.numParticlesToEmit = count
        emitter.particleLifetime = lifetime
        emitter.particleLifetimeRange = lifetime * 0.6
        emitter.emissionAngleRange = .pi * 2
        emitter.particleSpeed = speed
        emitter.particleSpeedRange = speed * 0.8
        emitter.particleAlpha = 1
        emitter.particleAlphaSpeed = -1 / max(lifetime, 0.05)
        emitter.particleScale = scale
        emitter.particleScaleRange = scale * 0.7
        emitter.particleScaleSpeed = -scale / max(lifetime, 0.05)
        emitter.particleColorSequence = nil
        emitter.particleColor = color
        emitter.particleColorBlendFactor = 1
        emitter.particleBlendMode = .add
        return emitter
    }

    /// Flash ring + particle burst combo used for every destroyed craft.
    static func explosion(at point: CGPoint, color: UIColor, secondary: UIColor, power: CGFloat) -> SKNode {
        let container = SKNode()
        container.position = point

        let flash = SKShapeNode(circleOfRadius: 12 * power)
        flash.fillColor = secondary.withAlphaComponent(0.9)
        flash.strokeColor = .clear
        flash.blendMode = .add
        flash.setScale(0.3)
        flash.run(.sequence([
            .group([
                .scale(to: 1.6 * power, duration: 0.26),
                .fadeOut(withDuration: 0.26),
            ]),
            .removeFromParent(),
        ]))
        container.addChild(flash)

        let ring = SKShapeNode(circleOfRadius: 10 * power)
        ring.fillColor = .clear
        ring.strokeColor = color
        ring.lineWidth = 2.5
        ring.glowWidth = 3
        ring.blendMode = .add
        ring.run(.sequence([
            .group([
                .scale(to: 2.8 * power, duration: 0.34),
                .fadeOut(withDuration: 0.34),
            ]),
            .removeFromParent(),
        ]))
        container.addChild(ring)

        let core = burst(
            color: color,
            count: Int(22 * power),
            speed: 150 * power,
            scale: 0.28 * power,
            lifetime: 0.5
        )
        container.addChild(core)

        let embers = burst(
            color: secondary,
            count: Int(14 * power),
            speed: 90 * power,
            scale: 0.2 * power,
            lifetime: 0.75
        )
        container.addChild(embers)

        container.run(.sequence([.wait(forDuration: 1.4), .removeFromParent()]))
        return container
    }

    static func scorePopup(_ text: String, color: UIColor, at point: CGPoint) -> SKLabelNode {
        let label = SKLabelNode(text: text)
        label.fontName = "AvenirNextCondensed-Heavy"
        label.fontSize = 19
        label.fontColor = color
        label.position = point
        label.zPosition = 60
        label.alpha = 0
        label.setScale(0.6)
        label.run(.sequence([
            .group([
                .fadeIn(withDuration: 0.08),
                .scale(to: 1.0, duration: 0.14),
            ]),
            .group([
                .moveBy(x: 0, y: 46, duration: 0.65),
                .sequence([.wait(forDuration: 0.28), .fadeOut(withDuration: 0.37)]),
            ]),
            .removeFromParent(),
        ]))
        return label
    }
}
