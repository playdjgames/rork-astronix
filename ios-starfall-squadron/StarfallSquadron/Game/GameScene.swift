import SpriteKit
import UIKit

/// The full Starfall Squadron battle simulation: starfield, formations, dives,
/// power-ups, bosses, combos, and scoring.
final class GameScene: SKScene {
    // MARK: - Tuning

    private enum Tune {
        static let playerBaseCooldown: TimeInterval = 0.19
        static let rapidCooldown: TimeInterval = 0.095
        static let bulletSpeed: CGFloat = 1060
        static let enemyBulletSpeed: CGFloat = 430
        static let comboWindow: TimeInterval = 2.1
        static let respawnDelay: TimeInterval = 1.15
        static let invulnAfterRespawn: TimeInterval = 2.0
    }

    // MARK: - Wiring

    /// Bundled nebula backdrop shared with the SwiftUI menus.
    static let backdropAsset = "neon_arcade_space_bg"

    var session: GameSession?
    var store: GameStore?
    var onGameOver: ((RunStats) -> Void)?

    /// Ruleset for this run. Daily runs use the shared seeded wave set.
    var mode: GameMode = .classic
    /// The day's shared sortie, present only in `.daily` mode.
    var challenge: DailyChallenge?

    // MARK: - Layers

    private let starLayerFar = SKNode()
    private let starLayerNear = SKNode()
    private let nebulaLayer = SKNode()
    private let battleLayer = SKNode()
    private let fxLayer = SKNode()

    // MARK: - State

    private var player: PlayerNode?
    private var enemies: [EnemyNode] = []
    private var bullets: [BulletNode] = []
    private var enemyBullets: [BulletNode] = []
    private var powerUps: [PowerUpNode] = []
    private var boss: BossNode?

    private var formationSlots: [CGPoint] = []
    private var formationOffset: CGFloat = 0
    private var formationPhase: CGFloat = 0
    private var formationTop: CGFloat = 0
    private var formationHeight: CGFloat = 0

    private var lastUpdate: TimeInterval = 0
    private var fireCooldown: TimeInterval = 0
    private var diveTimer: TimeInterval = 2.4
    private var comboTimer: TimeInterval = 0
    private var comboCount: Int = 0
    private var respawnTimer: TimeInterval = 0
    private var invulnTimer: TimeInterval = 0
    private var waveIntermission: TimeInterval = 0
    private var bossSpawnDelay: TimeInterval = 0
    private var laserTickTimer: TimeInterval = 0
    private var abilityCooldownRemaining: TimeInterval = 0
    private var abilityActiveUntil: TimeInterval = 0

    private var wave: Int = 1
    private var score: Int = 0
    private var lives: Int = 3
    private var enemiesDestroyed: Int = 0
    private var highestCombo: Int = 1
    private var isAwaitingRespawn = false
    private var isRunOver = false
    private var isFiringHeld = false
    private var pendingBossTier: Int = 0

    private var activeEffects: [PowerUpKind: TimeInterval] = [:]
    private var hasShield = false
    private var dragOffset: CGFloat?
    private var dragOffsetY: CGFloat?
    private var targetX: CGFloat?
    private var targetY: CGFloat?
    private var laserBeam: SKShapeNode?

    private var playArea: CGRect = .zero
    private var safeTop: CGFloat = 0
    private var safeBottom: CGFloat = 0
    private var playerRestY: CGFloat = 0

    private var isAutoFire: Bool { store?.autoFire ?? true }

    /// The equipped hull, whose stats shape fire rate, volley, damage, and handling.
    private var ship: ShipClass { store?.equippedShip ?? ShipClasses.defaultShip }

    /// Bolt damage including the hangar's permanent damage upgrade.
    private var effectiveBoltDamage: Int {
        ship.boltDamage + (store?.damageUpgradeLevel ?? 0)
    }

    /// Active daily rule twist, if any.
    private var modifier: DailyModifier? { challenge?.modifier }

    /// Global hostile speed multiplier contributed by the day's seed.
    private var challengeSpeedScale: CGFloat {
        guard let challenge else { return 1 }
        return CGFloat(challenge.speedScale * challenge.modifier.speedScale)
    }

    /// Vertical flight band: just above the home indicator, up to a buffer
    /// below the swarm so the player can advance to meet divers.
    private var playerMinY: CGFloat { safeBottom + 72 }
    private var playerMaxY: CGFloat { max(playerMinY + 10, formationTop - 130) }

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        backgroundColor = Theme.UI.void
        scaleMode = .resizeFill
        view.isMultipleTouchEnabled = true

        safeTop = view.safeAreaInsets.top
        safeBottom = view.safeAreaInsets.bottom

        addChild(nebulaLayer)
        addChild(starLayerFar)
        addChild(starLayerNear)
        addChild(battleLayer)
        addChild(fxLayer)

        nebulaLayer.zPosition = -30
        starLayerFar.zPosition = -20
        starLayerNear.zPosition = -10
        battleLayer.zPosition = 0
        fxLayer.zPosition = 50

        buildBackground()
        layoutMetrics()
        startRun()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutMetrics()
    }

    /// Resolution-adaptive layout: every anchor scales with the device so the
    /// battle fills iPhone SE through Pro Max without fixed-point waste.
    private func layoutMetrics() {
        guard size.width > 10, size.height > 10 else { return }
        playArea = CGRect(x: 0, y: 0, width: size.width, height: size.height)

        playerRestY = safeBottom + min(max(size.height * 0.15, 96), 130)
        formationTop = size.height - safeTop - min(max(size.height * 0.115, 78), 112)

        // Keep the swarm above the player with room to dodge dives.
        let room = formationTop - playerRestY - 185
        formationHeight = max(min(size.height * 0.32, 290, room), 125)

        layoutNebula()
        if let player {
            player.position.y = min(max(player.position.y, playerMinY), playerMaxY)
            player.position.x = min(max(player.position.x, 26), size.width - 26)
        }
    }

    // MARK: - Background

    private func buildBackground() {
        nebulaLayer.removeAllChildren()
        starLayerFar.removeAllChildren()
        starLayerNear.removeAllChildren()

        if UIImage(named: Self.backdropAsset) != nil {
            for i in 0..<2 {
                let sprite = SKSpriteNode(imageNamed: Self.backdropAsset)
                sprite.name = "nebula"
                sprite.alpha = 0.75
                sprite.zPosition = -1
                sprite.userData = ["index": i]
                nebulaLayer.addChild(sprite)
            }
        } else {
            let fallback = SKSpriteNode(color: Theme.UI.void, size: CGSize(width: 1200, height: 2400))
            nebulaLayer.addChild(fallback)
        }
        layoutNebula()

        for (layer, count, scaleRange, alphaRange) in [
            (starLayerFar, 90, CGFloat(0.10)...CGFloat(0.26), CGFloat(0.25)...CGFloat(0.6)),
            (starLayerNear, 40, CGFloat(0.22)...CGFloat(0.45), CGFloat(0.5)...CGFloat(1.0)),
        ] {
            for _ in 0..<count {
                let star = SKSpriteNode(texture: FX.star)
                star.position = CGPoint(
                    x: CGFloat.random(in: 0...max(size.width, 1)),
                    y: CGFloat.random(in: 0...max(size.height, 1))
                )
                star.setScale(CGFloat.random(in: scaleRange))
                star.alpha = CGFloat.random(in: alphaRange)
                star.blendMode = .add
                star.color = Bool.random() ? Theme.UI.bone : Theme.UI.green
                star.colorBlendFactor = CGFloat.random(in: 0.1...0.7)
                layer.addChild(star)
            }
        }
    }

    private func layoutNebula() {
        let sprites = nebulaLayer.children.compactMap { $0 as? SKSpriteNode }
        guard !sprites.isEmpty, size.height > 0 else { return }
        for sprite in sprites {
            guard let texture = sprite.texture else {
                sprite.size = CGSize(width: size.width, height: size.height)
                sprite.position = CGPoint(x: size.width / 2, y: size.height / 2)
                continue
            }
            let aspect = texture.size().height / max(texture.size().width, 1)
            let height = max(size.width * aspect, size.height)
            sprite.size = CGSize(width: size.width, height: height)
            let index = (sprite.userData?["index"] as? Int) ?? 0
            sprite.position = CGPoint(x: size.width / 2, y: height / 2 + CGFloat(index) * height)
        }
    }

    private func scrollBackground(_ dt: TimeInterval) {
        let d = CGFloat(dt)
        for sprite in nebulaLayer.children.compactMap({ $0 as? SKSpriteNode }) {
            sprite.position.y -= 9 * d
            let h = sprite.size.height
            if sprite.position.y < -h / 2 {
                sprite.position.y += h * 2
            }
        }
        for (layer, speed) in [(starLayerFar, CGFloat(34)), (starLayerNear, CGFloat(96))] {
            for star in layer.children {
                star.position.y -= speed * d
                if star.position.y < -6 {
                    star.position.y = size.height + 6
                    star.position.x = CGFloat.random(in: 0...max(size.width, 1))
                }
            }
        }
    }

    // MARK: - Run control

    private func startRun() {
        isRunOver = false
        score = 0
        lives = (challenge?.startingLives ?? 3) + ship.bonusLives + (store?.livesUpgradeLevel ?? 0)
        wave = 1
        enemiesDestroyed = 0
        highestCombo = 1
        comboCount = 0
        comboTimer = 0
        activeEffects = [:]
        hasShield = ship.startsShielded
        invulnTimer = Tune.invulnAfterRespawn
        abilityCooldownRemaining = 0
        abilityActiveUntil = 0

        spawnPlayer()
        session?.resetForNewRun(lives: lives)
        session?.mode = mode
        session?.totalWaves = challenge?.waveCount ?? 0
        session?.challengeCodename = challenge?.codename ?? ""
        publishState()
        AudioEngine.shared.playMusic(.battle)

        if let challenge {
            showBanner(
                title: "DAILY SORTIE: \(challenge.codename)",
                subtitle: challenge.modifier.title,
                tone: .amber,
                duration: 2.6
            )
            beginWave(announce: false)
        } else {
            beginWave(announce: true)
        }
    }

    private func spawnPlayer() {
        player?.removeFromParent()
        let node = PlayerNode(skin: store?.equippedSkin ?? ShipSkins.vanguard)
        node.position = CGPoint(x: size.width / 2, y: playerRestY)
        node.zPosition = 20
        node.setScale(ship.hullScale)
        battleLayer.addChild(node)
        player = node
        targetX = node.position.x
        node.setShield(hasShield)
        node.blinkRespawn()
    }

    // MARK: - Waves

    private func beginWave(announce: Bool) {
        let plan: WavePlan
        if let challenge {
            plan = WavePlanner.dailyPlan(for: wave, challenge: challenge)
        } else {
            plan = WavePlanner.plan(for: wave)
        }
        formationSlots = Formations.slots(for: plan.formation, count: plan.kinds.count)
        formationPhase = 0
        let baseDive = plan.isBoss ? 3.4 : max(2.6 - Double(wave) * 0.09, 0.85)
        diveTimer = baseDive / (modifier?.diveRateScale ?? 1)

        for (index, kind) in plan.kinds.enumerated() {
            let enemy = EnemyNode(
                kind: kind,
                slotIndex: index,
                bonusHP: WavePlanner.bonusHP(for: kind, wave: wave, challenge: challenge)
            )
            enemy.zPosition = 10
            enemy.fireCooldown = Double.random(in: 1.6...5.5)
            configureEntry(for: enemy, index: index, total: plan.kinds.count)
            battleLayer.addChild(enemy)
            enemies.append(enemy)
        }

        if plan.isBoss {
            pendingBossTier = plan.bossTier
            bossSpawnDelay = 1.6
            AudioEngine.shared.play(.bossWarning)
            Haptics.warning()
            showBanner(
                title: "WARNING: COMMAND SHIP DETECTED",
                subtitle: nil,
                tone: .amber,
                duration: 3.0
            )
        } else if announce {
            showBanner(
                title: waveTitle,
                subtitle: plan.formation.displayName + " FORMATION",
                tone: .green,
                duration: 1.9
            )
        }
        publishState()
    }

    /// Dramatic curved sweep into each formation slot.
    private func configureEntry(for enemy: EnemyNode, index: Int, total: Int) {
        let target = slotPosition(index)
        let fromLeft = index % 2 == 0
        let startX = fromLeft ? -70 : size.width + 70
        let startY = size.height + CGFloat.random(in: 40...220)
        enemy.entryStart = CGPoint(x: startX, y: startY)
        enemy.entryEnd = target
        enemy.entryControl = CGPoint(
            x: fromLeft ? size.width * 0.86 : size.width * 0.14,
            y: size.height * CGFloat.random(in: 0.52...0.78)
        )
        enemy.entryDuration = 1.0 + CGFloat(index % 6) * 0.055
        enemy.entryProgress = -CGFloat(index) * 0.055
        enemy.position = enemy.entryStart
        enemy.alpha = 0
        enemy.run(.fadeIn(withDuration: 0.25))
    }

    private func slotPosition(_ index: Int) -> CGPoint {
        guard index < formationSlots.count else {
            return CGPoint(x: size.width / 2, y: formationTop)
        }
        let slot = formationSlots[index]
        let halfWidth = size.width * 0.42
        let x = min(max(size.width / 2 + slot.x * halfWidth + formationOffset, 24), size.width - 24)
        let y = formationTop - slot.y * formationHeight
        return CGPoint(x: x, y: y)
    }

    private func spawnBoss(tier: Int) {
        let node = BossNode(tier: tier, width: size.width)
        node.position = CGPoint(x: size.width / 2, y: size.height + node.hullSize.height)
        node.zPosition = 12
        battleLayer.addChild(node)
        let targetY = size.height - safeTop - node.hullSize.height * 0.62 - 70
        let descend = SKAction.moveTo(y: targetY, duration: 2.0)
        descend.timingMode = .easeOut
        node.run(.sequence([descend, .run { [weak node] in node?.entryComplete = true }]))
        boss = node
        session?.bossActive = true
        session?.bossHealthFraction = 1
    }

    /// "WAVE 3" in classic, "SORTIE 3/12" during a daily run.
    private var waveTitle: String {
        if let challenge {
            return "SORTIE \(wave)/\(challenge.waveCount)"
        }
        return "WAVE \(wave)"
    }

    private func completeWave() {
        let bonus = 500 * wave
        addScore(bonus, at: CGPoint(x: size.width / 2, y: size.height * 0.45), label: "WAVE CLEAR +\(bonus)", color: Theme.UI.green, applyMultipliers: false)
        AudioEngine.shared.play(.waveClear)
        Haptics.success()

        // A daily run is a fixed-length set — finishing the last sortie wins it.
        if let challenge, wave >= challenge.waveCount {
            completeChallenge()
            return
        }

        wave += 1
        waveIntermission = 1.5
        session?.wave = wave
        let clearedLabel = challenge != nil ? "SORTIE \(wave - 1) CLEARED" : "WAVE \(wave - 1) CLEARED"
        showBanner(title: clearedLabel, subtitle: "+\(bonus) BONUS", tone: .green, duration: 1.4)
    }

    /// Awards the daily completion bounty and ends the run as a victory.
    private func completeChallenge() {
        guard let challenge, !isRunOver else { return }
        let bounty = 10_000 * max(challenge.threatRating, 1) + 2_000 * lives
        addScore(
            bounty,
            at: CGPoint(x: size.width / 2, y: size.height * 0.5),
            label: "SORTIE COMPLETE +",
            color: Theme.UI.amber,
            applyMultipliers: false
        )
        AudioEngine.shared.play(.highScore)
        Haptics.success()
        showBanner(title: "DAILY SORTIE COMPLETE", subtitle: challenge.codename, tone: .amber, duration: 2.4)
        run(.sequence([
            .wait(forDuration: 1.8),
            .run { [weak self] in self?.endRun(cleared: true) },
        ]))
    }

    // MARK: - Update loop

    override func update(_ currentTime: TimeInterval) {
        let raw = lastUpdate == 0 ? 0 : currentTime - lastUpdate
        lastUpdate = currentTime
        let dt = min(raw, 1.0 / 30.0)
        guard dt > 0, !isRunOver else { return }
        guard session?.phase != .paused else { return }

        scrollBackground(dt)
        updateEffects(dt)
        updatePlayer(dt)
        if abilityCooldownRemaining > 0 {
            abilityCooldownRemaining = max(0, abilityCooldownRemaining - dt)
        }
        if abilityActiveUntil > 0 {
            abilityActiveUntil = max(0, abilityActiveUntil - dt)
            if abilityActiveUntil == 0 && ship.id == "solaris" {
                player?.setInvincibleAura(false)
                player?.setShield(hasShield)
            }
        }
        publishAbilityState()
        updateFormation(dt)
        updateEnemies(dt)
        updateBoss(dt)
        updateBullets(dt)
        updatePowerUps(dt)
        updateCombo(dt)
        handleCollisions()
        updateWaveFlow(dt)
    }

    private func updateWaveFlow(_ dt: TimeInterval) {
        if bossSpawnDelay > 0 {
            bossSpawnDelay -= dt
            if bossSpawnDelay <= 0 {
                spawnBoss(tier: pendingBossTier)
            }
        }
        if waveIntermission > 0 {
            waveIntermission -= dt
            if waveIntermission <= 0 {
                beginWave(announce: true)
            }
            return
        }
        if enemies.isEmpty, boss == nil, bossSpawnDelay <= 0, waveIntermission <= 0, !isRunOver {
            completeWave()
        }
    }

    // MARK: - Player

    private func updatePlayer(_ dt: TimeInterval) {
        if isAwaitingRespawn {
            respawnTimer -= dt
            if respawnTimer <= 0 {
                isAwaitingRespawn = false
                invulnTimer = Tune.invulnAfterRespawn
                spawnPlayer()
            }
            return
        }

        guard let player else { return }
        invulnTimer = max(0, invulnTimer - dt)
        player.tick(dt, boosted: activeEffects[.rapidFire] != nil)

        if let targetX {
            let margin: CGFloat = 26
            let clamped = min(max(targetX, margin), size.width - margin)
            let delta = clamped - player.position.x
            player.position.x += delta * min(1, CGFloat(dt) * 24 * ship.speedScale)
            player.zRotation = -max(min(delta / 120, 0.34), -0.34)
        }

        // Forward/back thrust: same smoothing as horizontal, slight pitch to sell motion.
        if let targetY {
            let clampedY = min(max(targetY, playerMinY), playerMaxY)
            let deltaY = clampedY - player.position.y
            player.position.y += deltaY * min(1, CGFloat(dt) * 24 * ship.speedScale)
            player.xScale = 1 - min(abs(deltaY) / 340, 0.16)
            player.yScale = player.xScale
        } else {
            player.xScale += (1 - player.xScale) * min(1, CGFloat(dt) * 10)
            player.yScale = player.xScale
        }

        fireCooldown -= dt
        let wantsFire = isAutoFire || isFiringHeld
        if activeEffects[.laser] != nil {
            updateLaser(dt, active: wantsFire)
        } else {
            clearLaser()
            if wantsFire, fireCooldown <= 0 {
                firePlayerWeapon(from: player.position)
                // Permanent fire-rate upgrade: -6% cooldown per level, never below 0.07s.
                let upgradeScale = 1.0 - Double(store?.fireUpgradeLevel ?? 0) * 0.06
                let baseCooldown = activeEffects[.rapidFire] != nil
                    ? Tune.rapidCooldown * ship.fireScale
                    : Tune.playerBaseCooldown * ship.fireScale
                fireCooldown = max(0.07, baseCooldown * upgradeScale)
            }
        }
    }

    /// Fires the equipped hull's active ability. Guarded so a dead or
    /// respawning pilot, a run already over, or an ability on cooldown is a no-op.
    private func tryActivateAbility() {
        guard let player, !isAwaitingRespawn, ship.hasAbility else { return }
        guard abilityCooldownRemaining <= 0 else { return }

        abilityCooldownRemaining = ship.abilityCooldown
        abilityActiveUntil = 0

        switch ship.id {
        case "tempest":
            let dash = CGVector(dx: sin(player.zRotation) * 180, dy: cos(player.zRotation) * 180)
            let newX = min(max(player.position.x + dash.dx, 26), size.width - 26)
            let newY = min(max(player.position.y + dash.dy, playerMinY), playerMaxY)
            player.position = CGPoint(x: newX, y: newY)
            AudioEngine.shared.play(.powerUp)
            Haptics.medium()

        case "aegis":
            hasShield = true
            player.setShield(true)
            session?.shieldCharged = true
            abilityActiveUntil = 3.5
            AudioEngine.shared.play(.powerUp)
            Haptics.success()

        case "nova":
            for angle in [-0.35, 0.0, 0.35] {
                let vel = CGVector(dx: sin(CGFloat(angle)) * Tune.bulletSpeed,
                                   dy: cos(CGFloat(angle)) * Tune.bulletSpeed)
                spawnPlayerBullet(at: CGPoint(x: player.position.x, y: player.position.y + 28),
                                  velocity: vel, ship: ship)
            }
            AudioEngine.shared.play(.shoot, pitchVariation: true)

        case "hellion":
            let vel = CGVector(dx: 0, dy: Tune.bulletSpeed * 1.15)
            let bullet = BulletNode(isEnemy: false, velocity: vel, damage: effectiveBoltDamage * 3,
                                    length: 40, width: 7, color: ship.uiAccent)
            bullet.position = CGPoint(x: player.position.x, y: player.position.y + 30)
            bullet.zPosition = 15
            battleLayer.addChild(bullet)
            bullets.append(bullet)
            AudioEngine.shared.play(.shoot, pitchVariation: true)

        case "solaris":
            activeEffects[.invincible] = 2.5
            activeEffects[.multiplier] = 4.0
            player.setInvincibleAura(true)
            abilityActiveUntil = 2.5
            AudioEngine.shared.play(.powerUp)
            Haptics.success()

        default:
            break
        }

        publishAbilityState()
    }

    /// Mirrors ability state into the observable session so the HUD ring tracks it.
    private func publishAbilityState() {
        guard let session else { return }
        let total = ship.abilityCooldown
        session.abilityFraction = total > 0 ? 1 - abilityCooldownRemaining / total : 1
        session.abilityActive = abilityActiveUntil > 0
    }

    private func firePlayerWeapon(from origin: CGPoint) {
        let muzzle = CGPoint(x: origin.x, y: origin.y + 30)
        let ship = self.ship
        if activeEffects[.tripleShot] != nil {
            for angle in [-0.22, 0.0, 0.22] {
                let velocity = CGVector(
                    dx: sin(CGFloat(angle)) * Tune.bulletSpeed,
                    dy: cos(CGFloat(angle)) * Tune.bulletSpeed
                )
                spawnPlayerBullet(at: muzzle, velocity: velocity, ship: ship)
            }
        } else if ship.boltCount > 1 {
            for dx in [-8.0, 8.0] {
                spawnPlayerBullet(
                    at: CGPoint(x: muzzle.x + dx, y: muzzle.y),
                    velocity: CGVector(dx: 0, dy: Tune.bulletSpeed),
                    ship: ship
                )
            }
        } else {
            spawnPlayerBullet(at: muzzle, velocity: CGVector(dx: 0, dy: Tune.bulletSpeed), ship: ship)
        }
        AudioEngine.shared.play(.shoot, pitchVariation: true)
        muzzleFlash(at: muzzle, color: ship.uiAccent)
    }

    private func spawnPlayerBullet(at point: CGPoint, velocity: CGVector, ship: ShipClass) {
        let bullet = BulletNode(
            isEnemy: false,
            velocity: velocity,
            damage: effectiveBoltDamage,
            length: 26,
            width: 4.5 * ship.bulletScale,
            color: ship.uiAccent
        )
        bullet.position = point
        bullet.zPosition = 15
        battleLayer.addChild(bullet)
        bullets.append(bullet)
    }

    private func muzzleFlash(at point: CGPoint, color: UIColor = Theme.UI.green) {
        let flash = SKShapeNode(circleOfRadius: 7)
        flash.fillColor = color
        flash.strokeColor = .clear
        flash.blendMode = .add
        flash.position = point
        flash.zPosition = 18
        fxLayer.addChild(flash)
        flash.run(.sequence([
            .group([.scale(to: 0.2, duration: 0.1), .fadeOut(withDuration: 0.1)]),
            .removeFromParent(),
        ]))
    }

    // MARK: - Laser

    private func updateLaser(_ dt: TimeInterval, active: Bool) {
        guard let player, active else {
            clearLaser()
            return
        }
        let beam: SKShapeNode
        if let laserBeam {
            beam = laserBeam
        } else {
            let created = SKShapeNode()
            created.strokeColor = Theme.UI.green
            created.lineWidth = 11
            created.glowWidth = 14
            created.blendMode = .add
            created.zPosition = 14
            created.alpha = 0.9
            battleLayer.addChild(created)
            laserBeam = created
            beam = created
        }

        let path = CGMutablePath()
        path.move(to: CGPoint(x: player.position.x, y: player.position.y + 24))
        path.addLine(to: CGPoint(x: player.position.x, y: size.height))
        beam.path = path
        beam.alpha = 0.6 + 0.35 * CGFloat.random(in: 0...1)

        laserTickTimer -= dt
        guard laserTickTimer <= 0 else { return }
        laserTickTimer = 0.09
        AudioEngine.shared.play(.shoot, pitchVariation: true)

        let beamX = player.position.x
        let beamY = player.position.y + 24
        for enemy in enemies where enemy.position.y > player.position.y {
            let dx = abs(enemy.position.x - beamX)
            let dy = abs(enemy.position.y - beamY)
            if dx < enemy.hitRadius + 7 && dy < enemy.hitRadius + 40 {
                damage(enemy: enemy, amount: 1)
            }
        }
        if let boss, boss.entryComplete {
            let dx = abs(boss.position.x - beamX)
            let dy = abs(boss.position.y - beamY)
            if dx < boss.hullSize.width * 0.34 && dy < boss.hullSize.height * 0.4 {
                damage(boss: boss, amount: 1)
            }
        }
    }

    private func clearLaser() {
        laserBeam?.removeFromParent()
        laserBeam = nil
    }

    // MARK: - Formation & enemies

    private func updateFormation(_ dt: TimeInterval) {
        formationPhase += CGFloat(dt) * (0.45 + CGFloat(wave) * 0.022)
        formationOffset = sin(formationPhase) * min(size.width * 0.1, 46)
    }

    private func updateEnemies(_ dt: TimeInterval) {
        let speedScale = (1 + CGFloat(wave - 1) * 0.045) * challengeSpeedScale

        for enemy in enemies {
            switch enemy.state {
            case .entering:
                enemy.entryProgress += CGFloat(dt) / enemy.entryDuration
                if enemy.entryProgress >= 1 {
                    enemy.state = .formed
                    enemy.position = slotPosition(enemy.slotIndex)
                    enemy.zRotation = 0
                } else if enemy.entryProgress > 0 {
                    let t = enemy.entryProgress
                    let pos = quadBezier(enemy.entryStart, enemy.entryControl, enemy.entryEnd, t)
                    let next = quadBezier(enemy.entryStart, enemy.entryControl, enemy.entryEnd, min(t + 0.03, 1))
                    enemy.zRotation = atan2(next.y - pos.y, next.x - pos.x) + .pi / 2
                    enemy.position = pos
                }

            case .formed:
                let slot = slotPosition(enemy.slotIndex)
                let bob = sin(formationPhase * 1.7 + enemy.seed) * 5
                enemy.position.x += (slot.x - enemy.position.x) * min(1, CGFloat(dt) * 9)
                enemy.position.y += (slot.y + bob - enemy.position.y) * min(1, CGFloat(dt) * 9)
                enemy.zRotation += (0 - enemy.zRotation) * min(1, CGFloat(dt) * 8)
                tryEnemyFire(enemy, dt: dt, chanceScale: 1)

            case .diving:
                enemy.diveElapsed += dt
                advanceDive(enemy, dt: dt, speedScale: speedScale)
                tryEnemyFire(enemy, dt: dt, chanceScale: 1.8)
                if enemy.position.y < -80 {
                    enemy.state = .returning
                    enemy.position = CGPoint(
                        x: CGFloat.random(in: size.width * 0.15...size.width * 0.85),
                        y: size.height + 70
                    )
                }

            case .returning:
                let slot = slotPosition(enemy.slotIndex)
                let dx = slot.x - enemy.position.x
                let dy = slot.y - enemy.position.y
                let dist = max(sqrt(dx * dx + dy * dy), 0.001)
                let speed: CGFloat = 330 * speedScale
                enemy.position.x += dx / dist * speed * CGFloat(dt)
                enemy.position.y += dy / dist * speed * CGFloat(dt)
                enemy.zRotation = atan2(dy, dx) + .pi / 2
                if dist < 16 {
                    enemy.state = .formed
                    enemy.alpha = 1
                }
            }
        }

        guard boss == nil || (boss?.entryComplete ?? false) else { return }
        diveTimer -= dt
        if diveTimer <= 0 {
            launchDive()
            let base = max(2.5 - Double(wave) * 0.1, 0.55) / (modifier?.diveRateScale ?? 1)
            diveTimer = Double.random(in: base...(base + 1.1))
        }
    }

    /// Distinct attack choreography per enemy class.
    private func advanceDive(_ enemy: EnemyNode, dt: TimeInterval, speedScale: CGFloat) {
        let speed = enemy.kind.diveSpeed * speedScale
        let t = CGFloat(enemy.diveElapsed)
        var dx: CGFloat = 0
        let dy = -speed * CGFloat(dt)

        switch enemy.kind {
        case .scout:
            dx = sin(t * 3.4 + enemy.seed) * 170 * CGFloat(dt) * 1.6
        case .striker:
            let steer = (enemy.diveTargetX - enemy.position.x)
            dx = max(min(steer, 260), -260) * CGFloat(dt) * 1.5
        case .phantom:
            enemy.strafeTimer -= dt
            if enemy.strafeTimer <= 0 {
                enemy.strafeTimer = Double.random(in: 0.25...0.55)
                enemy.diveDirection = Bool.random() ? 1 : -1
            }
            dx = enemy.diveDirection * 320 * CGFloat(dt)
            enemy.alpha = 0.35 + 0.55 * abs(sin(t * 2.6 + enemy.seed))
        case .guardian:
            dx = sin(t * 1.5 + enemy.seed) * 90 * CGFloat(dt) * 1.3
        case .elite:
            let steer = (enemy.diveTargetX - enemy.position.x) * 0.6
            dx = (max(min(steer, 200), -200) + sin(t * 4.2) * 190) * CGFloat(dt) * 1.4
        }

        enemy.position.x += dx
        enemy.position.y += dy
        enemy.position.x = min(max(enemy.position.x, 22), size.width - 22)
        enemy.zRotation = atan2(dy, dx) + .pi / 2
    }

    private func launchDive() {
        let candidates = enemies.filter { $0.state == .formed }
        guard !candidates.isEmpty else { return }
        let divers = min(1 + wave / 4, 4)
        let total = candidates.reduce(0.0) { $0 + $1.kind.diveWeight }
        var chosen: Set<ObjectIdentifier> = []

        for _ in 0..<divers {
            var roll = Double.random(in: 0..<max(total, 0.001))
            for enemy in candidates {
                roll -= enemy.kind.diveWeight
                if roll <= 0 {
                    guard !chosen.contains(ObjectIdentifier(enemy)) else { break }
                    chosen.insert(ObjectIdentifier(enemy))
                    enemy.state = .diving
                    enemy.diveElapsed = 0
                    enemy.diveTargetX = player?.position.x ?? size.width / 2
                    enemy.diveDirection = Bool.random() ? 1 : -1
                    enemy.strafeTimer = 0
                    break
                }
            }
        }
    }

    private func tryEnemyFire(_ enemy: EnemyNode, dt: TimeInterval, chanceScale: Double) {
        guard player != nil, !isAwaitingRespawn else { return }
        enemy.fireCooldown -= dt * chanceScale * (1 + Double(wave) * 0.05) * (modifier?.fireRateScale ?? 1)
        guard enemy.fireCooldown <= 0 else { return }
        enemy.fireCooldown = Double.random(in: 2.0...6.0)

        let origin = CGPoint(x: enemy.position.x, y: enemy.position.y - enemy.kind.size.height * 0.4)
        if enemy.kind == .elite {
            for angle in [-0.34, 0, 0.34] {
                spawnEnemyBullet(at: origin, angle: CGFloat(angle))
            }
        } else {
            let aim = enemy.state == .diving && enemy.kind == .striker
            let angle: CGFloat
            if aim, let player {
                angle = atan2(player.position.x - origin.x, -(player.position.y - origin.y)) * 0.5
            } else {
                angle = CGFloat.random(in: -0.18...0.18)
            }
            spawnEnemyBullet(at: origin, angle: angle)
        }
    }

    private func spawnEnemyBullet(at point: CGPoint, angle: CGFloat) {
        let speed = Tune.enemyBulletSpeed * (1 + CGFloat(wave - 1) * 0.035) * challengeSpeedScale
        let bullet = BulletNode(
            isEnemy: true,
            velocity: CGVector(dx: sin(angle) * speed, dy: -cos(angle) * speed),
            damage: 1,
            length: 22,
            width: 5,
            color: Theme.UI.ember
        )
        bullet.position = point
        bullet.zPosition = 14
        battleLayer.addChild(bullet)
        enemyBullets.append(bullet)
    }

    // MARK: - Boss

    private func updateBoss(_ dt: TimeInterval) {
        guard let boss, boss.entryComplete else { return }
        boss.phaseTime += dt

        let sway = sin(CGFloat(boss.phaseTime) * 0.7) * min(size.width * 0.17, 76)
        boss.position.x = size.width / 2 + sway
        boss.zRotation = sin(CGFloat(boss.phaseTime) * 0.7) * 0.06

        boss.attackTimer -= dt
        guard boss.attackTimer <= 0 else { return }

        let health = Double(boss.hp) / Double(boss.maxHP)
        let enraged = health < 0.4
        boss.patternIndex = (boss.patternIndex + 1) % 3

        switch boss.patternIndex {
        case 0:
            fanBarrage(boss: boss, count: enraged ? 11 : 7)
            boss.attackTimer = enraged ? 1.5 : 2.1
        case 1:
            aimedVolley(boss: boss, shots: enraged ? 5 : 3)
            boss.attackTimer = enraged ? 1.4 : 1.9
        default:
            spawnEscorts(from: boss)
            boss.attackTimer = enraged ? 2.6 : 3.4
        }
    }

    private func fanBarrage(boss: BossNode, count: Int) {
        let origin = CGPoint(x: boss.position.x, y: boss.position.y - boss.hullSize.height * 0.3)
        let spread: CGFloat = 1.1
        for i in 0..<count {
            let t = count == 1 ? 0.5 : CGFloat(i) / CGFloat(count - 1)
            spawnEnemyBullet(at: origin, angle: -spread / 2 + spread * t)
        }
    }

    private func aimedVolley(boss: BossNode, shots: Int) {
        guard let player else { return }
        for (index, muzzle) in boss.muzzles().enumerated() {
            for i in 0..<shots {
                let delay = Double(i) * 0.13 + Double(index) * 0.05
                run(.sequence([
                    .wait(forDuration: delay),
                    .run { [weak self] in
                        guard let self else { return }
                        let dx = player.position.x - muzzle.x
                        let dy = player.position.y - muzzle.y
                        let angle = atan2(dx, -dy) + CGFloat.random(in: -0.08...0.08)
                        self.spawnEnemyBullet(at: muzzle, angle: angle)
                    },
                ]))
            }
        }
    }

    private func spawnEscorts(from boss: BossNode) {
        let count = min(2 + boss.tier, 4)
        for i in 0..<count {
            let kind: EnemyKind = i % 2 == 0 ? .scout : .striker
            let slot = formationSlots.isEmpty ? 0 : Int.random(in: 0..<formationSlots.count)
            let enemy = EnemyNode(
                kind: kind,
                slotIndex: slot,
                bonusHP: WavePlanner.bonusHP(for: kind, wave: wave, challenge: challenge)
            )
            enemy.zPosition = 10
            enemy.state = .diving
            enemy.diveTargetX = player?.position.x ?? size.width / 2
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            enemy.position = CGPoint(
                x: boss.position.x + side * boss.hullSize.width * 0.42,
                y: boss.position.y - boss.hullSize.height * 0.1
            )
            battleLayer.addChild(enemy)
            enemies.append(enemy)

            let spawnFlash = FX.explosion(
                at: enemy.position,
                color: Theme.UI.amber,
                secondary: Theme.UI.green,
                power: 0.5
            )
            fxLayer.addChild(spawnFlash)
        }
    }

    // MARK: - Projectiles, power-ups, effects

    private func updateBullets(_ dt: TimeInterval) {
        let d = CGFloat(dt)
        bullets = bullets.filter { bullet in
            bullet.position.x += bullet.velocity.dx * d
            bullet.position.y += bullet.velocity.dy * d
            if bullet.position.y > size.height + 40 {
                bullet.removeFromParent()
                return false
            }
            return true
        }
        enemyBullets = enemyBullets.filter { bullet in
            bullet.position.x += bullet.velocity.dx * d
            bullet.position.y += bullet.velocity.dy * d
            if bullet.position.y < -40 || bullet.position.x < -40 || bullet.position.x > size.width + 40 {
                bullet.removeFromParent()
                return false
            }
            return true
        }
    }

    private func updatePowerUps(_ dt: TimeInterval) {
        powerUps = powerUps.filter { node in
            node.life -= dt
            node.position.y -= 92 * CGFloat(dt)
            node.position.x += sin(CGFloat(node.life) * 2.2) * node.drift * 34 * CGFloat(dt)
            if node.life < 3 { node.startExpiryWarning() }
            if node.life <= 0 || node.position.y < -50 {
                node.removeFromParent()
                return false
            }
            return true
        }
    }

    private func updateEffects(_ dt: TimeInterval) {
        guard !activeEffects.isEmpty else {
            if session?.activePowerUps.isEmpty == false { session?.activePowerUps = [] }
            return
        }
        var expired: [PowerUpKind] = []
        for (kind, remaining) in activeEffects {
            let next = remaining - dt
            if next <= 0 {
                expired.append(kind)
            } else {
                activeEffects[kind] = next
            }
        }
        for kind in expired {
            activeEffects.removeValue(forKey: kind)
            if kind == .invincible { player?.setInvincibleAura(false); player?.setShield(hasShield) }
        }
        session?.activePowerUps = activeEffects
            .map { GameSession.ActivePowerUp(kind: $0.key, remaining: $0.value, total: $0.key.duration) }
            .sorted { $0.kind.rawValue < $1.kind.rawValue }
    }

    private func updateCombo(_ dt: TimeInterval) {
        guard comboCount > 0 else { return }
        comboTimer -= dt
        session?.comboFraction = max(0, comboTimer / Tune.comboWindow)
        if comboTimer <= 0 {
            comboCount = 0
            session?.comboMultiplier = 1
            session?.comboFraction = 0
        }
    }

    // MARK: - Collisions

    private func handleCollisions() {
        // Player bullets vs enemies
        var survivingBullets: [BulletNode] = []
        for bullet in bullets {
            var consumed = false
            for enemy in enemies where !consumed {
                if distanceSquared(bullet.position, enemy.position) < pow(enemy.hitRadius + bullet.radius, 2) {
                    damage(enemy: enemy, amount: bullet.damage)
                    consumed = true
                }
            }
            if !consumed, let boss, boss.entryComplete,
               abs(bullet.position.x - boss.position.x) < boss.hullSize.width * 0.42,
               abs(bullet.position.y - boss.position.y) < boss.hullSize.height * 0.42 {
                damage(boss: boss, amount: bullet.damage)
                consumed = true
            }
            if consumed {
                bullet.removeFromParent()
            } else {
                survivingBullets.append(bullet)
            }
        }
        bullets = survivingBullets

        guard let player, !isAwaitingRespawn else { return }

        // Power-up pickups
        powerUps = powerUps.filter { node in
            guard distanceSquared(node.position, player.position) < pow(node.hitRadius + 22, 2) else { return true }
            collect(node.kind, at: node.position)
            node.removeFromParent()
            return false
        }

        let isImmune = invulnTimer > 0 || activeEffects[.invincible] != nil

        // Enemy fire vs player
        var survivingEnemyBullets: [BulletNode] = []
        for bullet in enemyBullets {
            if !isImmune, distanceSquared(bullet.position, player.position) < pow(player.hitRadius + bullet.radius, 2) {
                bullet.removeFromParent()
                hitPlayer()
                return
            }
            survivingEnemyBullets.append(bullet)
        }
        enemyBullets = survivingEnemyBullets

        guard !isImmune else { return }

        // Ramming enemies
        for enemy in enemies where enemy.state == .diving {
            if distanceSquared(enemy.position, player.position) < pow(enemy.hitRadius + player.hitRadius, 2) {
                destroy(enemy: enemy, byPlayer: false)
                hitPlayer()
                return
            }
        }

        if let boss, boss.entryComplete,
           abs(boss.position.x - player.position.x) < boss.hullSize.width * 0.4,
           abs(boss.position.y - player.position.y) < boss.hullSize.height * 0.4 {
            hitPlayer()
        }
    }

    private func distanceSquared(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return dx * dx + dy * dy
    }

    // MARK: - Damage & scoring

    private func damage(enemy: EnemyNode, amount: Int) {
        enemy.hp -= amount
        enemy.flashHit()
        if enemy.hp <= 0 {
            destroy(enemy: enemy, byPlayer: true)
        } else {
            Haptics.light()
            let spark = FX.burst(color: EnemyNode.accentColor(enemy.kind), count: 6, speed: 90, scale: 0.16, lifetime: 0.3)
            spark.position = enemy.position
            fxLayer.addChild(spark)
            spark.run(.sequence([.wait(forDuration: 0.7), .removeFromParent()]))
        }
    }

    private func destroy(enemy: EnemyNode, byPlayer: Bool) {
        guard let index = enemies.firstIndex(where: { $0 === enemy }) else { return }
        enemies.remove(at: index)

        let explosion = FX.explosion(
            at: enemy.position,
            color: EnemyNode.accentColor(enemy.kind),
            secondary: EnemyNode.burstColor(enemy.kind),
            power: enemy.kind == .elite ? 1.5 : 1.0
        )
        fxLayer.addChild(explosion)
        enemy.removeFromParent()
        AudioEngine.shared.play(.enemyExplode, pitchVariation: true)

        guard byPlayer else { return }

        enemiesDestroyed += 1
        bumpCombo()

        let wasDiving = enemy.state == .diving
        var points = enemy.kind.points
        var label = "+"
        if wasDiving {
            points *= 2
            label = "DIVE! +"
        }
        addScore(points, at: enemy.position, label: label, color: EnemyNode.accentColor(enemy.kind))
        if enemy.kind == .elite {
            shake(intensity: 14, duration: 0.28)
            hitStop(duration: 0.06)
        } else {
            shake(intensity: 3.5, duration: 0.16)
        }
        Haptics.medium()
        maybeDropPowerUp(from: enemy)
        if comboCount >= 5 {
            comboRing(at: enemy.position)
            if Double.random(in: 0...1) < 0.65 {
                dropPowerUp(at: enemy.position)
            }
        }
    }

    private func damage(boss: BossNode, amount: Int) {
        boss.hp -= amount
        boss.flashHit()
        AudioEngine.shared.play(.bossHit, pitchVariation: true)
        session?.bossHealthFraction = max(0, Double(boss.hp) / Double(boss.maxHP))

        if boss.hp <= 0 {
            destroyBoss(boss)
        } else {
            let spark = FX.burst(color: Theme.UI.amber, count: 8, speed: 120, scale: 0.2, lifetime: 0.35)
            spark.position = CGPoint(x: boss.position.x, y: boss.position.y - boss.hullSize.height * 0.2)
            fxLayer.addChild(spark)
            spark.run(.sequence([.wait(forDuration: 0.8), .removeFromParent()]))
        }
    }

    private func destroyBoss(_ boss: BossNode) {
        self.boss = nil
        session?.bossActive = false
        AudioEngine.shared.play(.bossDestroy)
        Haptics.heavy()
        shake(intensity: 22, duration: 0.8)
        hitStop(duration: 0.12)

        let center = boss.position
        boss.removeFromParent()

        for i in 0..<9 {
            let delay = Double(i) * 0.09
            let offset = CGPoint(
                x: center.x + CGFloat.random(in: -110...110),
                y: center.y + CGFloat.random(in: -70...70)
            )
            run(.sequence([
                .wait(forDuration: delay),
                .run { [weak self] in
                    guard let self else { return }
                    let blast = FX.explosion(
                        at: offset,
                        color: Theme.UI.amber,
                        secondary: Theme.UI.ember,
                        power: CGFloat.random(in: 1.2...2.2)
                    )
                    self.fxLayer.addChild(blast)
                },
            ]))
        }

        let bonus = 5000 * max(boss.tier, 1)
        addScore(bonus, at: CGPoint(x: center.x, y: center.y - 40), label: "COMMAND SHIP +", color: Theme.UI.amber, applyMultipliers: false)
        showBanner(title: "COMMAND SHIP DOWN", subtitle: "+\(bonus)", tone: .amber, duration: 2.0)

        for _ in 0..<2 {
            dropPowerUp(at: CGPoint(x: center.x + CGFloat.random(in: -70...70), y: center.y))
        }
        for enemy in enemies { destroy(enemy: enemy, byPlayer: false) }
        enemies.removeAll()
    }

    private func bumpCombo() {
        comboCount += 1
        comboTimer = Tune.comboWindow
        let multiplier = min(1 + comboCount / 3, 10)
        if multiplier > (session?.comboMultiplier ?? 1) {
            AudioEngine.shared.play(.combo)
        }
        session?.comboMultiplier = multiplier
        session?.comboFraction = 1
        highestCombo = max(highestCombo, multiplier)
    }

    private func addScore(
        _ base: Int,
        at point: CGPoint,
        label: String,
        color: UIColor,
        applyMultipliers: Bool = true
    ) {
        var total = base
        if applyMultipliers {
            total *= min(1 + comboCount / 3, 10)
            if activeEffects[.multiplier] != nil { total *= 2 }
        }
        total *= modifier?.scoreScale ?? 1
        score += total
        session?.score = score

        let popup = FX.scorePopup("\(label)\(total)", color: color, at: point)
        fxLayer.addChild(popup)
    }

    // MARK: - Power-ups

    private func maybeDropPowerUp(from enemy: EnemyNode) {
        let chance = enemy.kind.dropChance * (modifier?.dropScale ?? 1)
        guard Double.random(in: 0...1) < chance else { return }
        dropPowerUp(at: enemy.position)
    }

    private func dropPowerUp(at point: CGPoint) {
        var pool = PowerUpKind.allCases
        if lives >= 5 { pool.removeAll { $0 == .extraLife } }
        if hasShield { pool.removeAll { $0 == .shield } }
        let total = pool.reduce(0.0) { $0 + $1.weight }
        var roll = Double.random(in: 0..<max(total, 0.001))
        var chosen = pool.first ?? .rapidFire
        for kind in pool {
            roll -= kind.weight
            if roll <= 0 {
                chosen = kind
                break
            }
        }

        let node = PowerUpNode(kind: chosen)
        node.position = point
        node.zPosition = 16
        node.attachTrail(to: battleLayer)
        battleLayer.addChild(node)
        powerUps.append(node)
    }

    private func collect(_ kind: PowerUpKind, at point: CGPoint) {
        AudioEngine.shared.play(.powerUp)
        Haptics.success()

        switch kind {
        case .shield:
            hasShield = true
            player?.setShield(true)
            session?.shieldCharged = true
        case .extraLife:
            lives = min(lives + 1, 5)
            session?.lives = lives
        default:
            activeEffects[kind] = kind.duration
            if kind == .invincible { player?.setInvincibleAura(true) }
        }

        addScore(150, at: point, label: "+", color: Theme.UI.amber, applyMultipliers: false)
        let popup = FX.scorePopup(kind.title, color: Theme.UI.green, at: CGPoint(x: point.x, y: point.y + 26))
        fxLayer.addChild(popup)

        let ring = SKShapeNode(circleOfRadius: 16)
        ring.strokeColor = Theme.UI.green
        ring.fillColor = .clear
        ring.lineWidth = 3
        ring.glowWidth = 5
        ring.blendMode = .add
        ring.position = point
        fxLayer.addChild(ring)
        ring.run(.sequence([
            .group([.scale(to: 3.2, duration: 0.35), .fadeOut(withDuration: 0.35)]),
            .removeFromParent(),
        ]))
    }

    // MARK: - Player damage & game over

    private func hitPlayer() {
        guard let player, !isAwaitingRespawn else { return }

        if hasShield {
            hasShield = false
            player.setShield(false)
            session?.shieldCharged = false
            invulnTimer = 1.2
            AudioEngine.shared.play(.bossHit)
            Haptics.heavy()
            shake(intensity: 9, duration: 0.25)
            let ring = SKShapeNode(circleOfRadius: 30)
            ring.strokeColor = Theme.UI.green
            ring.fillColor = .clear
            ring.lineWidth = 4
            ring.glowWidth = 8
            ring.blendMode = .add
            ring.position = player.position
            fxLayer.addChild(ring)
            ring.run(.sequence([
                .group([.scale(to: 2.4, duration: 0.3), .fadeOut(withDuration: 0.3)]),
                .removeFromParent(),
            ]))
            player.blinkRespawn()
            return
        }

        let explosion = FX.explosion(
            at: player.position,
            color: Theme.UI.green,
            secondary: Theme.UI.bone,
            power: 2.0
        )
        fxLayer.addChild(explosion)
        AudioEngine.shared.play(.playerExplode)
        Haptics.heavy()
        shake(intensity: 18, duration: 0.55)

        player.removeFromParent()
        self.player = nil
        clearLaser()
        activeEffects = [:]
        session?.activePowerUps = []
        comboCount = 0
        session?.comboMultiplier = 1
        session?.comboFraction = 0

        lives -= 1
        session?.lives = lives

        if lives <= 0 {
            endRun()
        } else {
            isAwaitingRespawn = true
            respawnTimer = Tune.respawnDelay
            enemyBullets.forEach { $0.removeFromParent() }
            enemyBullets.removeAll()
        }
    }

    private func endRun(cleared: Bool = false) {
        guard !isRunOver else { return }
        isRunOver = true

        let isRecord: Bool
        if let challenge {
            // Daily runs keep their own per-day board, separate from classic scores.
            isRecord = store?.submitDaily(
                dayIndex: challenge.dayIndex,
                score: score,
                wave: wave,
                cleared: cleared
            ) ?? false
        } else {
            isRecord = store?.submit(score: score, wave: wave) ?? false
        }

        // The hangar's soft currency: a cut of the score plus a wave bonus.
        // Wave bonus applies only after wave 1 is cleared or the run reaches 1000 points.
        let waveBonus = (wave > 1 || score >= 1_000) ? wave * 20 : 0
        let creditsEarned = max(0, score / 40 + waveBonus)
        store?.addCredits(creditsEarned)

        let stats = RunStats(
            score: score,
            enemiesDestroyed: enemiesDestroyed,
            highestCombo: highestCombo,
            waveReached: wave,
            isNewRecord: isRecord,
            mode: mode,
            didClear: cleared,
            totalWaves: challenge?.waveCount ?? 0,
            challengeCodename: challenge?.codename ?? "",
            creditsEarned: creditsEarned
        )
        session?.stats = stats
        session?.phase = .gameOver
        if isRecord {
            AudioEngine.shared.play(.highScore)
        }
        onGameOver?(stats)
    }

    // MARK: - Presentation helpers

    private func showBanner(title: String, subtitle: String?, tone: GameSession.Banner.Tone, duration: TimeInterval) {
        session?.banner = GameSession.Banner(title: title, subtitle: subtitle, tone: tone)
        let token = session?.banner?.id
        run(.sequence([
            .wait(forDuration: duration),
            .run { [weak self] in
                guard let self, self.session?.banner?.id == token else { return }
                self.session?.banner = nil
            },
        ]))
    }

    private func shake(intensity: CGFloat, duration: TimeInterval) {
        let steps = max(Int(duration / 0.035), 2)
        var actions: [SKAction] = []
        for i in 0..<steps {
            let decay = 1 - CGFloat(i) / CGFloat(steps)
            let dx = CGFloat.random(in: -intensity...intensity) * decay
            let dy = CGFloat.random(in: -intensity...intensity) * decay
            actions.append(.move(to: CGPoint(x: dx, y: dy), duration: 0.035))
        }
        actions.append(.move(to: .zero, duration: 0.04))
        battleLayer.removeAction(forKey: "shake")
        battleLayer.run(.sequence(actions), withKey: "shake")
    }

    /// Freezes the simulation for a beat to sell heavy impacts (capped at 0.15s).
    private func hitStop(duration: TimeInterval) {
        let clamped = min(duration, 0.15)
        guard clamped > 0, !isPaused else { return }
        isPaused = true
        DispatchQueue.main.asyncAfter(deadline: .now() + clamped) { [weak self] in
            guard let self, self.session?.phase != .paused else { return }
            self.isPaused = false
        }
    }

    /// Amber ring marking a high-combo kill feeding the extra power-up chance.
    private func comboRing(at point: CGPoint) {
        let ring = SKShapeNode(circleOfRadius: 10)
        ring.strokeColor = Theme.UI.amber
        ring.fillColor = .clear
        ring.lineWidth = 2
        ring.alpha = 0.9
        ring.zPosition = 20
        ring.position = point
        fxLayer.addChild(ring)
        ring.run(.sequence([
            .group([
                .scale(to: 4.2, duration: 0.32),
                .fadeAlpha(to: 0, duration: 0.32),
            ]),
            .removeFromParent(),
        ]))
    }

    private func publishState() {
        session?.score = score
        session?.lives = lives
        session?.wave = wave
    }

    private func quadBezier(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ t: CGFloat) -> CGPoint {
        let mt = 1 - t
        let x = mt * mt * p0.x + 2 * mt * t * p1.x + t * t * p2.x
        let y = mt * mt * p0.y + 2 * mt * t * p1.y + t * t * p2.y
        return CGPoint(x: x, y: y)
    }

    // MARK: - Public control

    func restart() {
        enemies.forEach { $0.removeFromParent() }
        enemies.removeAll()
        bullets.forEach { $0.removeFromParent() }
        bullets.removeAll()
        enemyBullets.forEach { $0.removeFromParent() }
        enemyBullets.removeAll()
        powerUps.forEach { $0.removeFromParent() }
        powerUps.removeAll()
        boss?.removeFromParent()
        boss = nil
        fxLayer.removeAllChildren()
        clearLaser()
        removeAllActions()
        waveIntermission = 0
        bossSpawnDelay = 0
        isAwaitingRespawn = false
        startRun()
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        lastUpdate = 0
    }

    /// HUD hook: forwards the ability button tap through the guarded activation.
    func requestAbility() {
        tryActivateAbility()
    }

    // MARK: - Touch controls

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, session?.phase == .playing else { return }
        let location = touch.location(in: self)
        isFiringHeld = true
        let abilityZone = CGRect(x: size.width - 100, y: 20, width: 80, height: 80)
        if abilityZone.contains(location) && ship.hasAbility {
            tryActivateAbility()
            return
        }
        if let player {
            dragOffset = player.position.x - location.x
            dragOffsetY = player.position.y - location.y
            let dx = abs(location.x - player.position.x)
            let dy = abs(location.y - player.position.y)
            if dx > 90 || dy > 90 {
                dragOffset = 0
                dragOffsetY = 0
            }
        } else {
            dragOffset = 0
            dragOffsetY = 0
        }
        targetX = location.x + (dragOffset ?? 0)
        targetY = location.y + (dragOffsetY ?? 0)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, session?.phase == .playing else { return }
        let location = touch.location(in: self)
        targetX = location.x + (dragOffset ?? 0)
        targetY = location.y + (dragOffsetY ?? 0)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        isFiringHeld = false
        dragOffset = nil
        dragOffsetY = nil
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        isFiringHeld = false
        dragOffset = nil
        dragOffsetY = nil
    }
}
