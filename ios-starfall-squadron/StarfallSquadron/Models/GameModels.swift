import CoreGraphics
import Foundation

/// The five original enemy classes of the Starfall Squadron bestiary.
enum EnemyKind: String, CaseIterable, Codable, Sendable {
    case scout
    case striker
    case phantom
    case guardian
    case elite

    var displayName: String {
        switch self {
        case .scout: "Scout"
        case .striker: "Striker"
        case .phantom: "Phantom"
        case .guardian: "Guardian"
        case .elite: "Elite Commander"
        }
    }

    var baseHP: Int {
        switch self {
        case .scout: 1
        case .striker: 2
        case .phantom: 2
        case .guardian: 4
        case .elite: 6
        }
    }

    var points: Int {
        switch self {
        case .scout: 60
        case .striker: 140
        case .phantom: 220
        case .guardian: 180
        case .elite: 600
        }
    }

    var size: CGSize {
        switch self {
        case .scout: CGSize(width: 34, height: 30)
        case .striker: CGSize(width: 44, height: 40)
        case .phantom: CGSize(width: 40, height: 38)
        case .guardian: CGSize(width: 46, height: 44)
        case .elite: CGSize(width: 58, height: 52)
        }
    }

    var hitRadius: CGFloat { size.width * 0.42 }

    /// Relative dive speed multiplier — Strikers are the fastest attackers.
    var diveSpeed: CGFloat {
        switch self {
        case .scout: 360
        case .striker: 470
        case .phantom: 400
        case .guardian: 290
        case .elite: 340
        }
    }

    /// Likelihood this class breaks formation when a dive slot opens.
    var diveWeight: Double {
        switch self {
        case .scout: 1.0
        case .striker: 1.4
        case .phantom: 1.1
        case .guardian: 0.45
        case .elite: 0.8
        }
    }

    var dropChance: Double {
        switch self {
        case .scout: 0.025
        case .striker: 0.045
        case .phantom: 0.06
        case .guardian: 0.09
        case .elite: 0.25
        }
    }

    var blurb: String {
        switch self {
        case .scout: "Fast, fragile, dives in loose swooping arcs."
        case .striker: "Heavier hull, brutal straight-line attack runs."
        case .phantom: "Cloaks mid-dive and jinks unpredictably."
        case .guardian: "Armoured escort that shields high-value ships."
        case .elite: "Rare command unit with spread fire. Huge bounty."
        }
    }
}

/// Collectible power-ups dropped by destroyed enemies.
enum PowerUpKind: String, CaseIterable, Codable, Sendable {
    case rapidFire
    case tripleShot
    case shield
    case laser
    case invincible
    case multiplier
    case extraLife

    var title: String {
        switch self {
        case .rapidFire: "RAPID FIRE"
        case .tripleShot: "TRIPLE SHOT"
        case .shield: "SHIELD"
        case .laser: "LASER"
        case .invincible: "INVINCIBLE"
        case .multiplier: "SCORE x2"
        case .extraLife: "EXTRA LIFE"
        }
    }

    var symbol: String {
        switch self {
        case .rapidFire: "chevron.up.chevron.down"
        case .tripleShot: "line.3.horizontal.decrease"
        case .shield: "shield.lefthalf.filled"
        case .laser: "bolt.horizontal.fill"
        case .invincible: "sparkles"
        case .multiplier: "multiply.circle.fill"
        case .extraLife: "heart.fill"
        }
    }

    /// Seconds the effect stays active. Zero means instant or until-consumed.
    var duration: TimeInterval {
        switch self {
        case .rapidFire: 10
        case .tripleShot: 12
        case .laser: 8
        case .invincible: 6
        case .multiplier: 12
        case .shield, .extraLife: 0
        }
    }

    var isTimed: Bool { duration > 0 }

    /// Relative spawn weighting — extra lives stay rare.
    var weight: Double {
        switch self {
        case .rapidFire: 1.0
        case .tripleShot: 0.9
        case .shield: 0.85
        case .laser: 0.6
        case .invincible: 0.5
        case .multiplier: 0.7
        case .extraLife: 0.16
        }
    }

    var blurb: String {
        switch self {
        case .rapidFire: "Cuts your weapon cooldown in half."
        case .tripleShot: "Fires a three-bolt spread."
        case .shield: "Absorbs the next hit that lands."
        case .laser: "Continuous piercing beam."
        case .invincible: "Nothing can touch you for six seconds."
        case .multiplier: "Doubles every point you earn."
        case .extraLife: "One more starfighter in reserve."
        }
    }
}

/// Formation shapes the swarm assembles into between waves.
enum FormationKind: String, CaseIterable, Sendable {
    case spiral
    case vee
    case diamond
    case crescent
    case split
    case lattice

    var displayName: String {
        switch self {
        case .spiral: "SPIRAL"
        case .vee: "V-WING"
        case .diamond: "DIAMOND"
        case .crescent: "CRESCENT"
        case .split: "SPLIT"
        case .lattice: "LATTICE"
        }
    }
}

/// Snapshot of a finished run, shown on the game-over summary.
struct RunStats: Equatable, Sendable {
    var score: Int = 0
    var enemiesDestroyed: Int = 0
    var highestCombo: Int = 0
    var waveReached: Int = 1
    var isNewRecord: Bool = false
    var mode: GameMode = .classic
    /// True when a daily sortie was flown to completion.
    var didClear: Bool = false
    /// Total sorties in the daily run; zero for endless classic play.
    var totalWaves: Int = 0
    var challengeCodename: String = ""
    /// Credits banked from this run for the hangar.
    var creditsEarned: Int = 0
}

/// A persisted leaderboard row.
struct HighScoreEntry: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var score: Int
    var wave: Int
    var date: Date
}
