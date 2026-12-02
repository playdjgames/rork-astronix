import SpriteKit
import UIKit

/// The player's starfighter: angular hull, glowing core, twin thruster flares.
/// Painted with whichever ShipSkin the pilot has equipped in the hangar.
final class PlayerNode: SKNode {
    let hitRadius: CGFloat = 13
    private let skin: ShipSkin
    private let hull = SKShapeNode()
    private let core = SKShapeNode(circleOfRadius: 3.6)
    private let flame = SKShapeNode()
    private let flameGlow = SKShapeNode(circleOfRadius: 9)
    private let shieldRing = SKShapeNode(circleOfRadius: 31)
    private var flameTime: CGFloat = 0

    init(skin: ShipSkin = ShipSkins.vanguard) {
        self.skin = skin
        super.init()
        let shipSize = CGSize(width: 46, height: 56)

        hull.path = ShipArt.playerPath(size: shipSize)
        hull.fillColor = skin.uiHullFill
        hull.strokeColor = skin.uiAccent
        hull.lineWidth = 2
        hull.glowWidth = 2.5
        addChild(hull)

        core.fillColor = skin.uiCore
        core.strokeColor = skin.uiCore
        core.glowWidth = 4
        core.blendMode = .add
        core.position = CGPoint(x: 0, y: 4)
        addChild(core)

        flameGlow.fillColor = skin.uiThruster.withAlphaComponent(0.5)
        flameGlow.strokeColor = .clear
        flameGlow.blendMode = .add
        flameGlow.position = CGPoint(x: 0, y: -26)
        addChild(flameGlow)

        flame.fillColor = skin.uiThruster
        flame.strokeColor = .clear
        flame.blendMode = .add
        flame.position = CGPoint(x: 0, y: -22)
        addChild(flame)

        shieldRing.fillColor = .clear
        shieldRing.strokeColor = Theme.UI.green
        shieldRing.lineWidth = 2
        shieldRing.glowWidth = 6
        shieldRing.blendMode = .add
        shieldRing.alpha = 0
        addChild(shieldRing)

        let trail = FX.burst(color: skin.uiThruster, count: 0, speed: 40, scale: 0.18, lifetime: 0.4)
        trail.numParticlesToEmit = 0
        trail.particleBirthRate = 90
        trail.emissionAngle = -.pi / 2
        trail.emissionAngleRange = .pi / 7
        trail.particleSpeed = 180
        trail.particlePositionRange = CGVector(dx: 9, dy: 2)
        trail.position = CGPoint(x: 0, y: -24)
        trail.targetNode = self
        trail.zPosition = -1
        addChild(trail)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Animates the exhaust plume; call once per frame.
    func tick(_ dt: TimeInterval, boosted: Bool) {
        flameTime += CGFloat(dt)
        let pulse = 0.75 + 0.25 * sin(flameTime * 26)
        let length: CGFloat = (boosted ? 30 : 22) * pulse
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -7, y: 0))
        path.addLine(to: CGPoint(x: 0, y: -length))
        path.addLine(to: CGPoint(x: 7, y: 0))
        path.closeSubpath()
        flame.path = path
        flameGlow.setScale(0.8 + 0.25 * pulse)
        core.alpha = 0.7 + 0.3 * sin(flameTime * 6)
    }

    func setShield(_ active: Bool) {
        shieldRing.removeAllActions()
        if active {
            shieldRing.alpha = 0.9
            shieldRing.strokeColor = skin.uiAccent
            shieldRing.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.45, duration: 0.7),
                .fadeAlpha(to: 0.95, duration: 0.7),
            ])))
        } else {
            shieldRing.alpha = 0
        }
    }

    func setInvincibleAura(_ active: Bool) {
        if active {
            shieldRing.strokeColor = Theme.UI.amber
            shieldRing.alpha = 0.9
            shieldRing.removeAllActions()
            shieldRing.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.3, duration: 0.22),
                .fadeAlpha(to: 1.0, duration: 0.22),
            ])))
        } else {
            shieldRing.removeAllActions()
            shieldRing.alpha = 0
        }
    }

    func blinkRespawn() {
        removeAction(forKey: "blink")
        run(.repeat(.sequence([
            .fadeAlpha(to: 0.25, duration: 0.12),
            .fadeAlpha(to: 1.0, duration: 0.12),
        ]), count: 10), withKey: "blink")
    }
}

/// A hostile craft with formation, dive, and return behaviour.
final class EnemyNode: SKNode {
    enum State {
        case entering
        case formed
        case diving
        case returning
    }

    let kind: EnemyKind
    var hp: Int
    let maxHP: Int
    let slotIndex: Int
    var state: State = .entering
    var entryProgress: CGFloat = 0
    var entryDuration: CGFloat = 1.1
    var entryStart: CGPoint = .zero
    var entryControl: CGPoint = .zero
    var entryEnd: CGPoint = .zero
    var diveElapsed: TimeInterval = 0
    var diveTargetX: CGFloat = 0
    var diveDirection: CGFloat = 1
    var fireCooldown: TimeInterval = 1.0
    var seed: CGFloat
    var strafeTimer: TimeInterval = 0

    private let hull = SKShapeNode()
    private let core = SKShapeNode(circleOfRadius: 4)
    private let flash = SKShapeNode()

    var hitRadius: CGFloat { kind.hitRadius }

    init(kind: EnemyKind, slotIndex: Int, bonusHP: Int) {
        self.kind = kind
        self.slotIndex = slotIndex
        self.hp = kind.baseHP + bonusHP
        self.maxHP = kind.baseHP + bonusHP
        self.seed = CGFloat.random(in: 0..<(.pi * 2))
        super.init()

        let path = ShipArt.path(for: kind, size: kind.size)
        hull.path = path
        hull.fillColor = Self.fillColor(kind)
        hull.strokeColor = Self.strokeColor(kind)
        hull.lineWidth = kind == .guardian ? 2.6 : 1.8
        hull.glowWidth = 2.2
        addChild(hull)

        core.fillColor = Self.coreColor(kind)
        core.strokeColor = Self.coreColor(kind)
        core.glowWidth = 5
        core.blendMode = .add
        core.setScale(kind == .elite ? 1.35 : 1.0)
        addChild(core)

        flash.path = path
        flash.fillColor = .white
        flash.strokeColor = .white
        flash.blendMode = .add
        flash.alpha = 0
        addChild(flash)

        core.run(.repeatForever(.sequence([
            .fadeAlpha(to: 0.45, duration: 0.6 + Double(seed) * 0.08),
            .fadeAlpha(to: 1.0, duration: 0.6 + Double(seed) * 0.08),
        ])))
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func flashHit() {
        flash.removeAllActions()
        flash.alpha = 0.85
        flash.run(.fadeOut(withDuration: 0.14))
    }

    private static func fillColor(_ kind: EnemyKind) -> UIColor {
        switch kind {
        case .scout: UIColor(red: 0.05, green: 0.13, blue: 0.06, alpha: 0.95)
        case .striker: UIColor(red: 0.13, green: 0.09, blue: 0.02, alpha: 0.95)
        case .phantom: UIColor(red: 0.04, green: 0.12, blue: 0.11, alpha: 0.9)
        case .guardian: UIColor(red: 0.08, green: 0.12, blue: 0.08, alpha: 0.98)
        case .elite: UIColor(red: 0.15, green: 0.09, blue: 0.02, alpha: 0.97)
        }
    }

    private static func strokeColor(_ kind: EnemyKind) -> UIColor {
        switch kind {
        case .scout: Theme.UI.green
        case .striker: Theme.UI.amber
        case .phantom: Theme.UI.violetSteel
        case .guardian: Theme.UI.bone
        case .elite: Theme.UI.ember
        }
    }

    private static func coreColor(_ kind: EnemyKind) -> UIColor {
        switch kind {
        case .scout: Theme.UI.amber
        case .striker: Theme.UI.ember
        case .phantom: Theme.UI.green
        case .guardian: Theme.UI.green
        case .elite: Theme.UI.amber
        }
    }

    static func accentColor(_ kind: EnemyKind) -> UIColor { strokeColor(kind) }
    static func burstColor(_ kind: EnemyKind) -> UIColor { coreColor(kind) }
}

/// Player and enemy projectiles.
final class BulletNode: SKNode {
    var velocity: CGVector
    let damage: Int
    let radius: CGFloat
    let isEnemy: Bool

    init(isEnemy: Bool, velocity: CGVector, damage: Int, length: CGFloat, width: CGFloat, color: UIColor) {
        self.velocity = velocity
        self.damage = damage
        self.radius = width * 0.9
        self.isEnemy = isEnemy
        super.init()

        let bolt = SKShapeNode(rectOf: CGSize(width: width, height: length), cornerRadius: width / 2)
        bolt.fillColor = color
        bolt.strokeColor = color
        bolt.glowWidth = 3.5
        bolt.blendMode = .add
        addChild(bolt)

        let cap = SKShapeNode(circleOfRadius: width * 0.85)
        cap.fillColor = .white
        cap.strokeColor = .clear
        cap.alpha = 0.75
        cap.blendMode = .add
        cap.position = CGPoint(x: 0, y: isEnemy ? -length / 2 : length / 2)
        addChild(cap)

        zRotation = atan2(velocity.dy, velocity.dx) + .pi / 2
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// A falling power-up pod: glowing color-coded orb, orbiting dashed ring, and a
/// custom vector glyph that identifies its effect at a glance.
final class PowerUpNode: SKNode {
    let kind: PowerUpKind
    var life: TimeInterval = 9
    var drift: CGFloat
    let hitRadius: CGFloat = 30

    private let tint: UIColor
    private let glow: SKSpriteNode
    private let icon: SKNode

    init(kind: PowerUpKind) {
        self.kind = kind
        self.drift = CGFloat.random(in: -1...1)
        self.tint = Self.accent(for: kind)
        self.icon = Self.makeIcon(for: kind, tint: tint)
        let glowNode = SKSpriteNode(texture: FX.spark, color: tint, size: CGSize(width: 64, height: 64))
        glowNode.colorBlendFactor = 0.9
        glowNode.blendMode = .add
        self.glow = glowNode
        super.init()

        addChild(glow)

        let core = SKShapeNode(circleOfRadius: 14)
        core.fillColor = UIColor(red: 0.03, green: 0.07, blue: 0.04, alpha: 0.95)
        core.strokeColor = tint
        core.lineWidth = 1.6
        core.glowWidth = 2.5
        core.blendMode = .add
        addChild(core)

        let ring = SKShapeNode(path: Self.dashedRingPath(radius: 20, segments: 6))
        ring.strokeColor = tint
        ring.lineWidth = 1.7
        ring.glowWidth = 1.5
        ring.alpha = 0.85
        ring.blendMode = .add
        addChild(ring)
        ring.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 4.2)))

        icon.zPosition = 2
        addChild(icon)

        let label = SKLabelNode(text: kind.title)
        label.fontName = "AvenirNextCondensed-Heavy"
        label.fontSize = 10
        label.fontColor = tint
        label.alpha = 0.9
        label.position = CGPoint(x: 0, y: -36)
        addChild(label)

        let trail = SKEmitterNode()
        trail.name = "trail"
        trail.particleTexture = FX.spark
        trail.particleBirthRate = 30
        trail.particleLifetime = 0.45
        trail.particleLifetimeRange = 0.2
        trail.emissionAngle = .pi / 2
        trail.emissionAngleRange = 0.5
        trail.particleSpeed = 26
        trail.particleSpeedRange = 14
        trail.particleScale = 0.16
        trail.particleScaleRange = 0.08
        trail.particleScaleSpeed = -0.25
        trail.particleAlpha = 0.8
        trail.particleAlphaSpeed = -1.8
        trail.particleColor = tint
        trail.particleColorBlendFactor = 1
        trail.particleBlendMode = .add
        trail.zPosition = -1
        addChild(trail)

        // Springy spawn pop.
        setScale(0.05)
        alpha = 0
        run(.sequence([
            .group([.scale(to: 1.22, duration: 0.2), .fadeIn(withDuration: 0.12)]),
            .scale(to: 1.0, duration: 0.16),
        ]))

        glow.run(.repeatForever(.sequence([
            .fadeAlpha(to: 0.45, duration: 0.7),
            .fadeAlpha(to: 1.0, duration: 0.7),
        ])))
        icon.run(.repeatForever(.sequence([
            .scale(to: 1.12, duration: 0.55),
            .scale(to: 0.94, duration: 0.55),
        ])))
        run(.repeatForever(.sequence([
            .rotate(toAngle: 0.14, duration: 0.9),
            .rotate(toAngle: -0.14, duration: 0.9),
        ])), withKey: "wobble")
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Point the trail at the battle layer so particles are simulated in world
    /// space and stay behind the pod while it descends.
    func attachTrail(to target: SKNode) {
        if let trail = childNode(withName: "trail") as? SKEmitterNode {
            trail.targetNode = target
        }
    }

    func startExpiryWarning() {
        guard action(forKey: "expiry") == nil else { return }
        run(.repeatForever(.sequence([
            .fadeAlpha(to: 0.25, duration: 0.16),
            .fadeAlpha(to: 1.0, duration: 0.16),
        ])), withKey: "expiry")
    }

    /// Signature hue per power-up so drops read instantly mid-battle.
    private static func accent(for kind: PowerUpKind) -> UIColor {
        switch kind {
        case .rapidFire: Theme.UI.green
        case .tripleShot: Theme.UI.bone
        case .shield: Theme.UI.violetSteel
        case .laser: Theme.UI.amber
        case .invincible: UIColor(red: 1.0, green: 0.93, blue: 0.55, alpha: 1)
        case .multiplier: Theme.UI.amber
        case .extraLife: Theme.UI.ember
        }
    }

    /// Broken circle of arc segments, used as the pod's orbiting ring.
    private static func dashedRingPath(radius: CGFloat, segments: Int) -> CGPath {
        let path = CGMutablePath()
        let step = .pi * 2 / CGFloat(segments)
        for i in 0..<segments {
            let start = CGFloat(i) * step
            path.move(to: CGPoint(x: cos(start) * radius, y: sin(start) * radius))
            path.addArc(center: .zero, radius: radius, startAngle: start, endAngle: start + step * 0.55, clockwise: false)
        }
        return path
    }

    /// Hand-drawn vector glyph per effect, tinted to match the pod's hue.
    private static func makeIcon(for kind: PowerUpKind, tint: UIColor) -> SKNode {
        let node = SKNode()

        func stroke(_ path: CGPath, width: CGFloat) {
            let shape = SKShapeNode(path: path)
            shape.fillColor = .clear
            shape.strokeColor = tint
            shape.lineWidth = width
            shape.lineCap = .round
            shape.lineJoin = .round
            shape.glowWidth = 2.2
            shape.blendMode = .add
            node.addChild(shape)
        }

        func fill(_ path: CGPath) {
            let shape = SKShapeNode(path: path)
            shape.fillColor = tint
            shape.strokeColor = tint
            shape.lineWidth = 1
            shape.glowWidth = 2.5
            shape.blendMode = .add
            node.addChild(shape)
        }

        switch kind {
        case .rapidFire:
            let path = CGMutablePath()
            for base in [CGFloat(1.5), -6.5] {
                path.move(to: CGPoint(x: -7, y: base))
                path.addLine(to: CGPoint(x: 0, y: base + 6))
                path.addLine(to: CGPoint(x: 7, y: base))
            }
            stroke(path, width: 3)

        case .tripleShot:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: -7))
            path.addLine(to: CGPoint(x: -8, y: 7))
            path.move(to: CGPoint(x: 0, y: -7))
            path.addLine(to: CGPoint(x: 0, y: 9))
            path.move(to: CGPoint(x: 0, y: -7))
            path.addLine(to: CGPoint(x: 8, y: 7))
            stroke(path, width: 2.6)

        case .shield:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 9))
            path.addLine(to: CGPoint(x: 8, y: 5.5))
            path.addLine(to: CGPoint(x: 8, y: -0.5))
            path.addCurve(to: CGPoint(x: 0, y: -9), control1: CGPoint(x: 8, y: -5), control2: CGPoint(x: 4, y: -7.5))
            path.addCurve(to: CGPoint(x: -8, y: -0.5), control1: CGPoint(x: -4, y: -7.5), control2: CGPoint(x: -8, y: -5))
            path.addLine(to: CGPoint(x: -8, y: 5.5))
            path.closeSubpath()
            fill(path)

        case .laser:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: -7, y: -4.5))
            path.addLine(to: CGPoint(x: 7, y: -4.5))
            path.move(to: CGPoint(x: -10, y: 0))
            path.addLine(to: CGPoint(x: 10, y: 0))
            path.move(to: CGPoint(x: -7, y: 4.5))
            path.addLine(to: CGPoint(x: 7, y: 4.5))
            stroke(path, width: 2.4)

        case .invincible:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 10))
            path.addLine(to: CGPoint(x: 2.6, y: 2.6))
            path.addLine(to: CGPoint(x: 10, y: 0))
            path.addLine(to: CGPoint(x: 2.6, y: -2.6))
            path.addLine(to: CGPoint(x: 0, y: -10))
            path.addLine(to: CGPoint(x: -2.6, y: -2.6))
            path.addLine(to: CGPoint(x: -10, y: 0))
            path.addLine(to: CGPoint(x: -2.6, y: 2.6))
            path.closeSubpath()
            fill(path)

        case .multiplier:
            let label = SKLabelNode(text: "×2")
            label.fontName = "AvenirNextCondensed-Heavy"
            label.fontSize = 16
            label.fontColor = tint
            label.verticalAlignmentMode = .center
            node.addChild(label)

        case .extraLife:
            let s: CGFloat = 0.52
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: (x - 16) * s, y: (15 - y) * s)
            }
            let path = CGMutablePath()
            path.move(to: p(16, 29))
            path.addCurve(to: p(0.8, 8.5), control1: p(9.5, 23.5), control2: p(0.8, 16.5))
            path.addCurve(to: p(16, 1.5), control1: p(3.2, 3.5), control2: p(9.5, 1.5))
            path.addCurve(to: p(31.2, 8.5), control1: p(22.5, 1.5), control2: p(28.8, 3.5))
            path.addCurve(to: p(16, 29), control1: p(31.2, 16.5), control2: p(22.5, 23.5))
            path.closeSubpath()
            fill(path)
        }

        return node
    }
}

/// The command ship that anchors every fifth wave.
final class BossNode: SKNode {
    var hp: Int
    let maxHP: Int
    let tier: Int
    var attackTimer: TimeInterval = 2.2
    var patternIndex: Int = 0
    var phaseTime: TimeInterval = 0
    var entryComplete = false

    let hullSize: CGSize
    var hitRadius: CGFloat { hullSize.width * 0.36 }

    private let hull = SKShapeNode()
    private let core = SKShapeNode(circleOfRadius: 22)
    private let innerCore = SKShapeNode(circleOfRadius: 11)
    private let flash = SKShapeNode()

    init(tier: Int, width: CGFloat) {
        self.tier = tier
        self.maxHP = 55 + tier * 45
        self.hp = self.maxHP
        let w = min(max(width * 0.64, 210), 300)
        self.hullSize = CGSize(width: w, height: w * 0.78)
        super.init()

        let path = ShipArt.bossPath(size: hullSize)
        hull.path = path
        hull.fillColor = UIColor(red: 0.09, green: 0.11, blue: 0.06, alpha: 0.98)
        hull.strokeColor = Theme.UI.amber
        hull.lineWidth = 2.6
        hull.glowWidth = 3
        addChild(hull)

        core.fillColor = Theme.UI.amberDeep
        core.strokeColor = Theme.UI.amber
        core.lineWidth = 3
        core.glowWidth = 8
        core.blendMode = .add
        addChild(core)

        innerCore.fillColor = .white
        innerCore.strokeColor = Theme.UI.amber
        innerCore.glowWidth = 10
        innerCore.blendMode = .add
        addChild(innerCore)

        for side in [-1.0, 1.0] {
            let pod = SKShapeNode(circleOfRadius: 7)
            pod.fillColor = Theme.UI.ember
            pod.strokeColor = Theme.UI.ember
            pod.glowWidth = 5
            pod.blendMode = .add
            pod.position = CGPoint(x: CGFloat(side) * hullSize.width * 0.34, y: -hullSize.height * 0.06)
            addChild(pod)
        }

        flash.path = path
        flash.fillColor = .white
        flash.strokeColor = .white
        flash.blendMode = .add
        flash.alpha = 0
        addChild(flash)

        innerCore.run(.repeatForever(.sequence([
            .scale(to: 1.4, duration: 0.5),
            .scale(to: 0.85, duration: 0.5),
        ])))
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func flashHit() {
        flash.removeAllActions()
        flash.alpha = 0.6
        flash.run(.fadeOut(withDuration: 0.12))
    }

    /// Muzzle points for the flanking weapon pods.
    func muzzles() -> [CGPoint] {
        [
            CGPoint(x: position.x - hullSize.width * 0.34, y: position.y - hullSize.height * 0.2),
            CGPoint(x: position.x + hullSize.width * 0.34, y: position.y - hullSize.height * 0.2),
        ]
    }
}
