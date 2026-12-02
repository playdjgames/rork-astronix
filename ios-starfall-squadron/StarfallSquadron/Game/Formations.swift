import CoreGraphics
import Foundation

/// Normalized formation slot layouts. `x` spans -1...1, `y` spans 0 (top row) ...1 (bottom row).
enum Formations {
    static func slots(for kind: FormationKind, count: Int) -> [CGPoint] {
        let n = max(count, 1)
        let raw: [CGPoint]
        switch kind {
        case .spiral: raw = spiral(n)
        case .vee: raw = vee(n)
        case .diamond: raw = diamond(n)
        case .crescent: raw = crescent(n)
        case .split: raw = split(n)
        case .lattice: raw = lattice(n)
        }
        return raw.map { CGPoint(x: clamp($0.x, -0.98, 0.98), y: clamp($0.y, 0.02, 0.98)) }
    }

    private static func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        min(max(v, lo), hi)
    }

    /// Organic galactic spiral — the signature swarm of Starfall Squadron.
    private static func spiral(_ n: Int) -> [CGPoint] {
        (0..<n).map { i in
            let t = CGFloat(i) / CGFloat(max(n - 1, 1))
            let angle = t * .pi * 3.1 - .pi / 2
            let r = 0.2 + 0.78 * t
            return CGPoint(x: cos(angle) * r * 0.9, y: 0.5 + sin(angle) * r * 0.45)
        }
    }

    private static func vee(_ n: Int) -> [CGPoint] {
        let perArm = 8
        return (0..<n).map { i in
            let layer = CGFloat(i / (perArm * 2))
            let j = i % (perArm * 2)
            let k = CGFloat(j / 2)
            let side: CGFloat = j % 2 == 0 ? -1 : 1
            let x = side * (0.1 + k * 0.115 + layer * 0.045)
            let y = 0.05 + k * 0.1 + layer * 0.17
            return CGPoint(x: x, y: y)
        }
    }

    private static func diamond(_ n: Int) -> [CGPoint] {
        var counts: [Int] = []
        var total = 0
        var k = 1
        var growing = true
        while total < n {
            counts.append(k)
            total += k
            if growing {
                k += 2
                if k > 7 {
                    growing = false
                    k = 5
                }
            } else {
                k = max(1, k - 2)
            }
        }
        var points: [CGPoint] = []
        let rows = max(counts.count, 1)
        for (rowIndex, rowCount) in counts.enumerated() {
            let y = rows == 1 ? 0.5 : 0.06 + CGFloat(rowIndex) / CGFloat(rows - 1) * 0.86
            for c in 0..<rowCount where points.count < n {
                let offset = CGFloat(c) - CGFloat(rowCount - 1) / 2
                points.append(CGPoint(x: offset * 0.24, y: y))
            }
        }
        return points
    }

    private static func crescent(_ n: Int) -> [CGPoint] {
        let arcCount = min(n, 13)
        var points: [CGPoint] = []
        for i in 0..<n {
            let indexInArc = i % arcCount
            let arc = CGFloat(i / arcCount)
            let t = CGFloat(indexInArc) / CGFloat(max(arcCount - 1, 1))
            let angle = CGFloat.pi * (0.1 + 0.8 * t)
            let x = -cos(angle) * (0.94 - arc * 0.16)
            let y = 0.1 + (1 - sin(angle)) * 0.72 + arc * 0.16
            points.append(CGPoint(x: x, y: y))
        }
        return points
    }

    private static func split(_ n: Int) -> [CGPoint] {
        let half = (n + 1) / 2
        var points: [CGPoint] = []
        for i in 0..<n {
            let isLeft = i < half
            let indexInCluster = isLeft ? i : i - half
            let col = CGFloat(indexInCluster % 3)
            let row = CGFloat(indexInCluster / 3)
            let baseX: CGFloat = isLeft ? -0.92 : 0.38
            let x = baseX + col * 0.27
            let y = 0.08 + row * 0.2
            points.append(CGPoint(x: x, y: y))
        }
        return points
    }

    private static func lattice(_ n: Int) -> [CGPoint] {
        let cols = n <= 12 ? 5 : 7
        return (0..<n).map { i in
            let col = CGFloat(i % cols)
            let row = CGFloat(i / cols)
            let stagger = row.truncatingRemainder(dividingBy: 2) == 0 ? 0 : 0.09
            let x = (col - CGFloat(cols - 1) / 2) * 0.31 + stagger
            let y = 0.07 + row * 0.19
            return CGPoint(x: x, y: y)
        }
    }
}

/// A single wave's composition.
struct WavePlan {
    var formation: FormationKind
    var kinds: [EnemyKind]
    var isBoss: Bool
    var bossTier: Int
}

/// Builds progressively harder waves: more ships, tougher classes, boss every fifth wave.
enum WavePlanner {
    private static let rotation: [FormationKind] = [.spiral, .vee, .crescent, .lattice, .diamond, .spiral, .split]

    static func plan(for wave: Int) -> WavePlan {
        if wave % 5 == 0 {
            let tier = wave / 5
            let escortCount = min(4 + tier * 2, 10)
            var kinds: [EnemyKind] = []
            for i in 0..<escortCount {
                if tier >= 2 && i % 4 == 3 {
                    kinds.append(.guardian)
                } else if i % 2 == 0 {
                    kinds.append(.scout)
                } else {
                    kinds.append(.striker)
                }
            }
            return WavePlan(formation: .split, kinds: kinds, isBoss: true, bossTier: tier)
        }

        let formation = rotation[(wave - 1) % rotation.count]
        let count = min(12 + wave * 2, 26)
        var pool: [(kind: EnemyKind, weight: Double)] = [(.scout, 1.0)]
        if wave >= 2 { pool.append((.striker, 0.5 + Double(wave) * 0.03)) }
        if wave >= 3 { pool.append((.phantom, 0.3 + Double(wave) * 0.02)) }
        if wave >= 4 { pool.append((.guardian, 0.26)) }
        if wave >= 6 { pool.append((.elite, 0.12)) }

        var elites = 0
        var guardians = 0
        var kinds: [EnemyKind] = []
        for _ in 0..<count {
            var candidate = weightedPick(pool)
            if candidate == .elite && elites >= 2 { candidate = .phantom }
            if candidate == .guardian && guardians >= 4 { candidate = .striker }
            if candidate == .elite { elites += 1 }
            if candidate == .guardian { guardians += 1 }
            kinds.append(candidate)
        }
        return WavePlan(formation: formation, kinds: kinds, isBoss: false, bossTier: 0)
    }

    /// Extra hull plating granted to tougher classes as waves climb.
    static func bonusHP(for kind: EnemyKind, wave: Int, challenge: DailyChallenge? = nil) -> Int {
        var base: Int
        switch kind {
        case .scout: base = wave >= 12 ? 1 : 0
        case .striker, .phantom: base = (wave - 1) / 7
        case .guardian, .elite: base = (wave - 1) / 5
        }
        if let challenge {
            // Daily runs are short, so plating scales with the day's threat instead.
            base = (wave - 1) / 4 + challenge.modifier.bonusHP
            if kind == .scout { base = min(base, 1) }
        }
        return base
    }

    /// Builds one sortie of the shared daily challenge. Purely a function of the
    /// day's seed and the wave number, so every device generates identical waves.
    static func dailyPlan(for wave: Int, challenge: DailyChallenge) -> WavePlan {
        var rng = SeededGenerator(seed: challenge.seed &+ UInt64(wave) &* 0x100_0000_01B3)

        let isFinale = wave >= challenge.waveCount
        let isMidBoss = wave % 4 == 0 && !isFinale

        if isFinale || isMidBoss {
            let tier = isFinale ? max(2, challenge.threatRating) : max(1, wave / 4)
            let escortCount = min(4 + tier * 2, 12) + challenge.modifier.extraEnemies / 2
            var kinds: [EnemyKind] = []
            for i in 0..<escortCount {
                if i % 4 == 3 {
                    kinds.append(.guardian)
                } else if challenge.modifier == .ghostFleet && i % 2 == 0 {
                    kinds.append(.phantom)
                } else if i % 2 == 0 {
                    kinds.append(.scout)
                } else {
                    kinds.append(.striker)
                }
            }
            let formation: FormationKind = isFinale ? .crescent : .split
            return WavePlan(formation: formation, kinds: kinds, isBoss: true, bossTier: tier)
        }

        // Every day draws its own formation order rather than the fixed rotation.
        let shapes = FormationKind.allCases
        let formation = shapes[Int(rng.next() % UInt64(shapes.count))]

        let ramp = Double(wave) / Double(max(challenge.waveCount - 1, 1))
        var count = 14 + Int((Double(wave) * 1.6).rounded()) + challenge.modifier.extraEnemies
        count = min(count, 30)

        // Each sortie gets a flavour so the day reads as a designed set, not noise.
        var pool: [(kind: EnemyKind, weight: Double)] = [(.scout, 1.0)]
        switch rng.next() % 4 {
        case 0:
            pool.append((.striker, 0.85 + ramp))
            pool.append((.phantom, 0.25))
        case 1:
            pool.append((.phantom, 0.9 + ramp))
            pool.append((.guardian, 0.3))
        case 2:
            pool.append((.guardian, 0.65 + ramp * 0.6))
            pool.append((.striker, 0.5))
        default:
            pool.append((.striker, 0.55))
            pool.append((.phantom, 0.45))
            pool.append((.guardian, 0.35))
        }
        if challenge.modifier == .ghostFleet {
            pool.append((.phantom, 1.4))
        }
        if wave >= 3 {
            pool.append((.elite, 0.1 + ramp * 0.2))
        }

        var elites = 0
        var guardians = 0
        var kinds: [EnemyKind] = []
        for _ in 0..<count {
            var candidate = weightedPick(pool, using: &rng)
            if candidate == .elite && elites >= 1 + challenge.threatRating / 2 { candidate = .phantom }
            if candidate == .guardian && guardians >= 5 { candidate = .striker }
            if candidate == .elite { elites += 1 }
            if candidate == .guardian { guardians += 1 }
            kinds.append(candidate)
        }
        return WavePlan(formation: formation, kinds: kinds, isBoss: false, bossTier: 0)
    }

    private static func weightedPick(
        _ pool: [(kind: EnemyKind, weight: Double)],
        using rng: inout SeededGenerator
    ) -> EnemyKind {
        let total = pool.reduce(0) { $0 + $1.weight }
        var roll = Double.random(in: 0..<max(total, 0.0001), using: &rng)
        for entry in pool {
            roll -= entry.weight
            if roll <= 0 { return entry.kind }
        }
        return pool.first?.kind ?? .scout
    }

    private static func weightedPick(_ pool: [(kind: EnemyKind, weight: Double)]) -> EnemyKind {
        let total = pool.reduce(0) { $0 + $1.weight }
        var roll = Double.random(in: 0..<max(total, 0.0001))
        for entry in pool {
            roll -= entry.weight
            if roll <= 0 { return entry.kind }
        }
        return pool.first?.kind ?? .scout
    }
}
