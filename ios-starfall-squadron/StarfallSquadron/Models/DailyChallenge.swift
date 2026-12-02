import Foundation

/// Which ruleset a run is flown under.
nonisolated enum GameMode: String, Identifiable, Codable, Equatable, Sendable {
    case classic
    case daily

    var id: String { rawValue }
}

/// Deterministic SplitMix64 generator. Identical seeds produce identical
/// sequences on every device, which is what makes the daily sortie shared.
nonisolated struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x4D595DF4D0F33173 : seed
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A daily rule twist that reshapes the whole sortie.
nonisolated enum DailyModifier: String, CaseIterable, Codable, Equatable, Sendable {
    case swarmSurge
    case ironHulls
    case ghostFleet
    case hairTrigger
    case lastStand
    case overdrive

    var title: String {
        switch self {
        case .swarmSurge: "SWARM SURGE"
        case .ironHulls: "IRON HULLS"
        case .ghostFleet: "GHOST FLEET"
        case .hairTrigger: "HAIR TRIGGER"
        case .lastStand: "LAST STAND"
        case .overdrive: "OVERDRIVE"
        }
    }

    var blurb: String {
        switch self {
        case .swarmSurge: "Oversized formations that break rank constantly."
        case .ironHulls: "Every hostile carries extra plating. Slower, tougher."
        case .ghostFleet: "Phantom-heavy waves that cloak and jink mid-dive."
        case .hairTrigger: "The swarm fires far more often, and faster."
        case .lastStand: "One starfighter. No reserves. Double points."
        case .overdrive: "Everything moves quicker — including the drops."
        }
    }

    var symbol: String {
        switch self {
        case .swarmSurge: "aqi.high"
        case .ironHulls: "shield.lefthalf.filled"
        case .ghostFleet: "eye.slash.fill"
        case .hairTrigger: "flame.fill"
        case .lastStand: "heart.slash.fill"
        case .overdrive: "bolt.fill"
        }
    }

    /// Extra ships added to every non-boss formation.
    var extraEnemies: Int { self == .swarmSurge ? 6 : 0 }

    /// Extra hull plating granted to every hostile.
    var bonusHP: Int { self == .ironHulls ? 1 : 0 }

    /// Multiplies formation break-off frequency.
    var diveRateScale: Double {
        switch self {
        case .swarmSurge: 1.35
        case .overdrive: 1.2
        case .ironHulls: 0.85
        default: 1.0
        }
    }

    /// Multiplies how fast enemy weapons recharge.
    var fireRateScale: Double {
        switch self {
        case .hairTrigger: 1.75
        case .ghostFleet: 1.15
        case .ironHulls: 0.85
        default: 1.0
        }
    }

    /// Multiplies hostile movement speed.
    var speedScale: Double {
        switch self {
        case .overdrive: 1.18
        case .ironHulls: 0.92
        case .ghostFleet: 1.08
        default: 1.0
        }
    }

    /// Multiplies power-up drop odds.
    var dropScale: Double {
        switch self {
        case .overdrive: 1.35
        case .lastStand: 1.5
        case .hairTrigger: 1.2
        default: 1.0
        }
    }

    /// Multiplies every point earned.
    var scoreScale: Int { self == .lastStand ? 2 : 1 }

    var livesDelta: Int { self == .lastStand ? -2 : 0 }
}

/// The globally shared daily sortie. Every pilot on the planet flies the exact
/// same waves, modifier, and difficulty for a given UTC day; it rolls over at
/// 00:00 UTC, 24 hours after the previous one.
nonisolated struct DailyChallenge: Equatable, Identifiable, Sendable {
    /// Whole days elapsed since 1970-01-01 UTC — the shared global seed source.
    let dayIndex: Int
    let seed: UInt64
    let codename: String
    let modifier: DailyModifier
    /// 1...5 threat rating shown on the briefing.
    let threatRating: Int
    /// Global hostile speed/aggression multiplier for the day.
    let speedScale: Double
    let startingLives: Int
    /// Number of sorties (waves) that make up a complete run.
    let waveCount: Int

    var id: Int { dayIndex }

    private static let prefixes = [
        "CRIMSON", "HOLLOW", "VOID", "NEON", "IRON", "SILENT", "EMBER",
        "FRACTAL", "OBSIDIAN", "PALE", "SOLAR", "GLASS", "COBALT", "ASH",
    ]

    private static let suffixes = [
        "VIGIL", "CASCADE", "GAUNTLET", "REQUIEM", "MERIDIAN", "BASTION",
        "ECLIPSE", "HARVEST", "TITHE", "LANTERN", "RECKONING", "DRIFT",
    ]

    static func dayIndex(for date: Date) -> Int {
        Int(floor(date.timeIntervalSince1970 / 86_400))
    }

    /// The instant the current sortie expires and the next one unlocks.
    static func resetDate(forDayIndex index: Int) -> Date {
        Date(timeIntervalSince1970: Double(index + 1) * 86_400)
    }

    static func current(now: Date = Date()) -> DailyChallenge {
        make(dayIndex: dayIndex(for: now))
    }

    static func make(dayIndex: Int) -> DailyChallenge {
        // Salted so the seed does not look like a plain day counter.
        var seeder = SeededGenerator(seed: UInt64(bitPattern: Int64(dayIndex)) &* 0x9E37_79B9 &+ 0x5741_4C4C)
        let seed = seeder.next()

        let modifier = DailyModifier.allCases[Int(seeder.next() % UInt64(DailyModifier.allCases.count))]
        let prefix = prefixes[Int(seeder.next() % UInt64(prefixes.count))]
        let suffix = suffixes[Int(seeder.next() % UInt64(suffixes.count))]
        let speed = 0.95 + Double(seeder.next() % 36) / 100.0
        let waves = 10 + Int(seeder.next() % 4)

        var rating = Int((speed - 0.95) / 0.09) + 2
        if modifier == .lastStand || modifier == .hairTrigger { rating += 1 }
        if modifier == .ironHulls { rating -= 1 }

        return DailyChallenge(
            dayIndex: dayIndex,
            seed: seed,
            codename: "\(prefix) \(suffix)",
            modifier: modifier,
            threatRating: min(max(rating, 1), 5),
            speedScale: speed,
            startingLives: max(1, 3 + modifier.livesDelta),
            waveCount: waves
        )
    }

    /// Seconds until this sortie is replaced by tomorrow's.
    func secondsUntilReset(now: Date = Date()) -> TimeInterval {
        max(0, Self.resetDate(forDayIndex: dayIndex).timeIntervalSince(now))
    }

    /// Human-readable UTC date the sortie belongs to.
    var dateLabel: String {
        let date = Date(timeIntervalSince1970: Double(dayIndex) * 86_400)
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: date).uppercased()
    }

    /// Short seed fingerprint pilots can compare with each other.
    var seedTag: String {
        String(format: "%08X", UInt32(truncatingIfNeeded: seed))
    }
}

/// A stored result for one day's sortie.
nonisolated struct DailyResult: Codable, Equatable, Identifiable, Sendable {
    var dayIndex: Int
    var score: Int
    var wave: Int
    var cleared: Bool
    var attempts: Int
    var date: Date

    var id: Int { dayIndex }
}

/// Formats a countdown as HH:MM:SS.
nonisolated func formatCountdown(_ seconds: TimeInterval) -> String {
    let total = Int(max(0, seconds))
    return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
}
