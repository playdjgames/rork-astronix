import Foundation
import Observation

/// Observable bridge between the SpriteKit engine and the SwiftUI HUD/overlays.
@Observable
final class GameSession {
    enum Phase: Equatable {
        case playing
        case paused
        case gameOver
    }

    struct Banner: Identifiable, Equatable {
        enum Tone: Equatable { case green, amber }

        let id: UUID = UUID()
        var title: String
        var subtitle: String?
        var tone: Tone
    }

    struct ActivePowerUp: Identifiable, Equatable {
        var kind: PowerUpKind
        var remaining: TimeInterval
        var total: TimeInterval

        var id: String { kind.rawValue }
        var fraction: Double { total > 0 ? max(0, min(1, remaining / total)) : 1 }
    }

    var score: Int = 0
    var lives: Int = 3
    var wave: Int = 1
    var comboMultiplier: Int = 1
    var comboFraction: Double = 0
    var bossActive: Bool = false
    var bossHealthFraction: Double = 1
    var banner: Banner?
    var activePowerUps: [ActivePowerUp] = []
    var shieldCharged: Bool = false
    /// Hull-ability readiness for the HUD ring: 1 = ready, 0 = just activated.
    var abilityFraction: Double = 1
    /// True while a timed hull ability (FORTIFY, OVERDRIVE) is running.
    var abilityActive: Bool = false
    var phase: Phase = .playing
    var stats: RunStats = RunStats()

    /// Ruleset context used by the HUD. Set by the scene when a run boots.
    var mode: GameMode = .classic
    /// Total sorties in a daily run; zero means endless classic play.
    var totalWaves: Int = 0
    var challengeCodename: String = ""

    func resetForNewRun(lives startingLives: Int) {
        score = 0
        lives = startingLives
        wave = 1
        comboMultiplier = 1
        comboFraction = 0
        bossActive = false
        bossHealthFraction = 1
        banner = nil
        activePowerUps = []
        shieldCharged = false
        abilityFraction = 1
        abilityActive = false
        phase = .playing
        stats = RunStats()
    }
}
