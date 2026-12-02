import Foundation
import Observation
import SwiftUI

/// Persisted player preferences and the local leaderboard.
@Observable
final class GameStore {
    private enum Keys {
        static let scores = "starfall.highscores"
        static let autoFire = "starfall.autofire"
        static let music = "starfall.music"
        static let sfx = "starfall.sfx"
        static let haptics = "starfall.haptics"
        static let seenTutorial = "starfall.seenTutorial"
        static let dailyResults = "starfall.dailyResults"
        static let careerScore = "starfall.careerScore"
        static let equippedSkin = "starfall.equippedSkin"
        static let credits = "starfall.credits"
        static let ownedShips = "starfall.ownedShips"
        static let equippedShip = "starfall.equippedShip"
        static let upgradeFire = "starfall.upgrade.fire"
        static let upgradeDamage = "starfall.upgrade.damage"
        static let upgradeLives = "starfall.upgrade.lives"
    }

    private let defaults = UserDefaults.standard

    var highScores: [HighScoreEntry] = []
    /// Daily sortie results, newest day first.
    var dailyResults: [DailyResult] = []

    /// Lifetime total of every score ever posted — the currency for ship unlocks.
    /// Persists independently of the leaderboard, so clearing scores never resets the hangar.
    private(set) var careerScore: Int = 0
    private(set) var equippedSkinID: String = ShipSkins.vanguard.id

    /// Soft currency earned from completed runs, spent in the hangar on hulls.
    private(set) var credits: Int = 0
    /// Hulls bought with credits; the free starter is always flyable.
    private(set) var ownedShipIDs: Set<String> = []
    private(set) var equippedShipID: String = ShipClasses.defaultShip.id

    /// Permanent hangar upgrades, bought with credits. They persist across
    /// runs and stack with every hull. Hard-capped: 8 fire, 6 damage, 3 lives.
    private(set) var fireUpgradeLevel: Int = 0
    private(set) var damageUpgradeLevel: Int = 0
    private(set) var livesUpgradeLevel: Int = 0

    var autoFire: Bool {
        didSet { defaults.set(autoFire, forKey: Keys.autoFire) }
    }

    var musicEnabled: Bool {
        didSet {
            defaults.set(musicEnabled, forKey: Keys.music)
            AudioEngine.shared.isMusicEnabled = musicEnabled
        }
    }

    var sfxEnabled: Bool {
        didSet {
            defaults.set(sfxEnabled, forKey: Keys.sfx)
            AudioEngine.shared.isSfxEnabled = sfxEnabled
        }
    }

    var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics) }
    }

    var hasSeenTutorial: Bool {
        didSet { defaults.set(hasSeenTutorial, forKey: Keys.seenTutorial) }
    }

    var bestScore: Int { highScores.first?.score ?? 0 }

    var equippedSkin: ShipSkin {
        ShipSkins.skin(id: equippedSkinID) ?? ShipSkins.vanguard
    }

    var equippedShip: ShipClass {
        ShipClasses.ship(id: equippedShipID) ?? ShipClasses.defaultShip
    }

    func isUnlocked(_ skin: ShipSkin) -> Bool {
        careerScore >= skin.unlockScore
    }

    /// Swaps the active paint scheme; ignored for hulls the pilot has not earned.
    func equip(_ skin: ShipSkin) {
        guard isUnlocked(skin) else { return }
        equippedSkinID = skin.id
        defaults.set(skin.id, forKey: Keys.equippedSkin)
    }

    // MARK: - Ships & credits

    func isOwned(_ ship: ShipClass) -> Bool {
        ship.price == 0 || ownedShipIDs.contains(ship.id)
    }

    func canAfford(_ ship: ShipClass) -> Bool {
        credits >= ship.price
    }

    /// Buys a hull with credits and equips it immediately. Returns false when
    /// the pilot already owns it or cannot afford it.
    @discardableResult
    func purchase(_ ship: ShipClass) -> Bool {
        guard !isOwned(ship), canAfford(ship) else { return false }
        credits -= ship.price
        ownedShipIDs.insert(ship.id)
        defaults.set(credits, forKey: Keys.credits)
        defaults.set(Array(ownedShipIDs), forKey: Keys.ownedShips)
        equipShip(ship)
        return true
    }

    /// Swaps the active hull; ignored for ships the pilot does not own.
    func equipShip(_ ship: ShipClass) {
        guard isOwned(ship) else { return }
        equippedShipID = ship.id
        defaults.set(ship.id, forKey: Keys.equippedShip)
    }

    /// Credits earned by a finished run — the hangar's soft currency.
    func addCredits(_ amount: Int) {
        guard amount > 0 else { return }
        credits += amount
        defaults.set(credits, forKey: Keys.credits)
    }

    // MARK: - Permanent upgrades

    func fireUpgradeCost() -> Int { 800 + fireUpgradeLevel * 600 }
    func damageUpgradeCost() -> Int { 1200 + damageUpgradeLevel * 900 }
    func livesUpgradeCost() -> Int { 2000 + livesUpgradeLevel * 1500 }

    /// Buys the next Fire Rate level. Returns false when maxed or unaffordable.
    @discardableResult
    func purchaseFireUpgrade() -> Bool {
        let cost = fireUpgradeCost()
        guard credits >= cost, fireUpgradeLevel < 8 else { return false }
        credits -= cost
        fireUpgradeLevel += 1
        defaults.set(credits, forKey: Keys.credits)
        defaults.set(fireUpgradeLevel, forKey: Keys.upgradeFire)
        return true
    }

    /// Buys the next Bolt Damage level. Returns false when maxed or unaffordable.
    @discardableResult
    func purchaseDamageUpgrade() -> Bool {
        let cost = damageUpgradeCost()
        guard credits >= cost, damageUpgradeLevel < 6 else { return false }
        credits -= cost
        damageUpgradeLevel += 1
        defaults.set(credits, forKey: Keys.credits)
        defaults.set(damageUpgradeLevel, forKey: Keys.upgradeDamage)
        return true
    }

    /// Buys the next Bonus Lives level. Returns false when maxed or unaffordable.
    @discardableResult
    func purchaseLivesUpgrade() -> Bool {
        let cost = livesUpgradeCost()
        guard credits >= cost, livesUpgradeLevel < 3 else { return false }
        credits -= cost
        livesUpgradeLevel += 1
        defaults.set(credits, forKey: Keys.credits)
        defaults.set(livesUpgradeLevel, forKey: Keys.upgradeLives)
        return true
    }

    init() {
        autoFire = defaults.object(forKey: Keys.autoFire) as? Bool ?? true
        musicEnabled = defaults.object(forKey: Keys.music) as? Bool ?? true
        sfxEnabled = defaults.object(forKey: Keys.sfx) as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        hasSeenTutorial = defaults.bool(forKey: Keys.seenTutorial)

        if let data = defaults.data(forKey: Keys.scores),
           let decoded = try? JSONDecoder().decode([HighScoreEntry].self, from: data) {
            highScores = decoded
        }

        if let data = defaults.data(forKey: Keys.dailyResults),
           let decoded = try? JSONDecoder().decode([DailyResult].self, from: data) {
            dailyResults = decoded.sorted { $0.dayIndex > $1.dayIndex }
        }

        careerScore = defaults.object(forKey: Keys.careerScore) as? Int ?? 0
        if let savedSkin = defaults.string(forKey: Keys.equippedSkin),
           ShipSkins.skin(id: savedSkin) != nil {
            equippedSkinID = savedSkin
        }

        credits = defaults.object(forKey: Keys.credits) as? Int ?? 0
        fireUpgradeLevel = defaults.integer(forKey: Keys.upgradeFire)
        damageUpgradeLevel = defaults.integer(forKey: Keys.upgradeDamage)
        livesUpgradeLevel = defaults.integer(forKey: Keys.upgradeLives)
        if let savedIDs = defaults.array(forKey: Keys.ownedShips) as? [String] {
            ownedShipIDs = Set(savedIDs)
        }
        if let savedShip = defaults.string(forKey: Keys.equippedShip),
           ShipClasses.ship(id: savedShip) != nil {
            equippedShipID = savedShip
        }

        AudioEngine.shared.isMusicEnabled = musicEnabled
        AudioEngine.shared.isSfxEnabled = sfxEnabled
    }

    /// Records a finished run and reports whether it set a new record.
    /// The score also goes to Game Center, which owns global ranking and cross-device sync;
    /// the local list remains as an offline mirror of this device's runs.
    @discardableResult
    func submit(score: Int, wave: Int) -> Bool {
        addCareerScore(score)
        GameCenterService.shared.submit(score: score, board: .classic)
        let previousBest = bestScore
        let entry = HighScoreEntry(score: score, wave: wave, date: Date())
        highScores.append(entry)
        highScores.sort { $0.score > $1.score }
        if highScores.count > 10 {
            highScores = Array(highScores.prefix(10))
        }
        persistScores()
        return score > previousBest && score > 0
    }

    func clearScores() {
        highScores = []
        persistScores()
    }

    // MARK: - Daily challenge

    func dailyResult(for dayIndex: Int) -> DailyResult? {
        dailyResults.first { $0.dayIndex == dayIndex }
    }

    /// Records a daily attempt, keeping only the best score for that day.
    /// Returns true when the run beat the pilot's previous best for the day.
    @discardableResult
    func submitDaily(dayIndex: Int, score: Int, wave: Int, cleared: Bool) -> Bool {
        addCareerScore(score)
        GameCenterService.shared.submit(score: score, board: .daily)
        var isBest = true
        if let existing = dailyResult(for: dayIndex) {
            isBest = score > existing.score
            let merged = DailyResult(
                dayIndex: dayIndex,
                score: max(score, existing.score),
                wave: max(wave, existing.wave),
                cleared: cleared || existing.cleared,
                attempts: existing.attempts + 1,
                date: Date()
            )
            dailyResults.removeAll { $0.dayIndex == dayIndex }
            dailyResults.append(merged)
        } else {
            dailyResults.append(
                DailyResult(dayIndex: dayIndex, score: score, wave: wave, cleared: cleared, attempts: 1, date: Date())
            )
        }

        dailyResults.sort { $0.dayIndex > $1.dayIndex }
        if dailyResults.count > 30 {
            dailyResults = Array(dailyResults.prefix(30))
        }
        persistDaily()
        return isBest && score > 0
    }

    /// Consecutive days (ending today or yesterday) with a logged sortie.
    func dailyStreak(today: Int) -> Int {
        let played = Set(dailyResults.map(\.dayIndex))
        var cursor = played.contains(today) ? today : today - 1
        guard played.contains(cursor) else { return 0 }
        var streak = 0
        while played.contains(cursor) {
            streak += 1
            cursor -= 1
        }
        return streak
    }

    /// Every run feeds the fleet score, even losing attempts — progression never stalls.
    private func addCareerScore(_ score: Int) {
        guard score > 0 else { return }
        careerScore += score
        defaults.set(careerScore, forKey: Keys.careerScore)
    }

    private func persistDaily() {
        guard let data = try? JSONEncoder().encode(dailyResults) else { return }
        defaults.set(data, forKey: Keys.dailyResults)
    }

    private func persistScores() {
        guard let data = try? JSONEncoder().encode(highScores) else { return }
        defaults.set(data, forKey: Keys.scores)
    }
}
