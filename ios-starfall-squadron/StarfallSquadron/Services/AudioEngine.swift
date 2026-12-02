import AVFoundation
import Foundation

/// Preloaded SFX pools and looping music for the arcade soundtrack.
final class AudioEngine {
    static let shared = AudioEngine()

    enum Sfx: String, CaseIterable {
        case shoot = "arcade_laser_zap"
        case enemyExplode = "arcade_enemy_explosion"
        case playerExplode = "arcade_spaceship_explosion"
        case powerUp = "arcade_powerup_chime"
        case combo = "combo_streak_blip"
        case bossWarning = "boss_alarm_klaxon"
        case bossHit = "armor_impact_clank"
        case bossDestroy = "spaceship_destruction_explosion"
        case highScore = "arcade_victory_fanfare"
        case waveClear = "wave_cleared_shimmer"

        /// Number of overlapping voices reserved for this effect.
        var voices: Int {
            switch self {
            case .shoot: 6
            case .enemyExplode, .bossHit: 4
            default: 2
            }
        }

        var volume: Float {
            switch self {
            case .shoot: 0.28
            case .enemyExplode: 0.5
            case .bossHit: 0.4
            case .combo: 0.45
            case .playerExplode, .bossDestroy: 0.85
            default: 0.7
            }
        }
    }

    enum Track: String {
        case menu = "arcade_space_menu_theme"
        case battle = "arcade_synthwave_battle"
    }

    var isMusicEnabled: Bool = true {
        didSet { applyMusicSetting() }
    }

    var isSfxEnabled: Bool = true

    private var pools: [Sfx: [AVAudioPlayer]] = [:]
    private var cursors: [Sfx: Int] = [:]
    private var musicPlayer: AVAudioPlayer?
    private var currentTrack: Track?
    private var isPrepared = false

    private init() {}

    /// Loads every bundled clip once. Safe to call repeatedly.
    func prepare() {
        guard !isPrepared else { return }
        isPrepared = true

        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("[Audio] session setup failed: \(error.localizedDescription)")
        }

        for sfx in Sfx.allCases {
            guard let url = Bundle.main.url(forResource: sfx.rawValue, withExtension: "mp3") else { continue }
            var players: [AVAudioPlayer] = []
            for _ in 0..<sfx.voices {
                guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
                player.volume = sfx.volume
                player.prepareToPlay()
                players.append(player)
            }
            if !players.isEmpty {
                pools[sfx] = players
                cursors[sfx] = 0
            }
        }
    }

    func play(_ sfx: Sfx, pitchVariation: Bool = false) {
        guard isSfxEnabled, let players = pools[sfx], !players.isEmpty else { return }
        let index = (cursors[sfx] ?? 0) % players.count
        cursors[sfx] = index + 1
        let player = players[index]
        player.currentTime = 0
        player.rate = pitchVariation ? Float.random(in: 0.94...1.08) : 1.0
        player.enableRate = pitchVariation
        player.play()
    }

    func playMusic(_ track: Track) {
        guard currentTrack != track || musicPlayer?.isPlaying != true else { return }
        currentTrack = track
        guard isMusicEnabled else { return }
        startCurrentTrack()
    }

    func stopMusic() {
        musicPlayer?.stop()
        musicPlayer = nil
        currentTrack = nil
    }

    func setMusicPaused(_ paused: Bool) {
        guard let musicPlayer else { return }
        if paused {
            musicPlayer.pause()
        } else if isMusicEnabled {
            musicPlayer.play()
        }
    }

    private func startCurrentTrack() {
        guard let currentTrack,
              let url = Bundle.main.url(forResource: currentTrack.rawValue, withExtension: "mp3") else { return }
        musicPlayer?.stop()
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = currentTrack == .battle ? 0.38 : 0.3
        player.prepareToPlay()
        player.play()
        musicPlayer = player
    }

    private func applyMusicSetting() {
        if isMusicEnabled {
            if musicPlayer == nil {
                startCurrentTrack()
            } else {
                musicPlayer?.play()
            }
        } else {
            musicPlayer?.pause()
        }
    }
}
