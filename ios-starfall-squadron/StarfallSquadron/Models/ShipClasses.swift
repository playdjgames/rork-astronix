import SwiftUI
import UIKit

/// One stat pill shown under a hull in the hangar.
struct ShipStatChip: Equatable {
    let label: String
    let value: String
    /// True when this stat exceeds the baseline hull (rendered amber).
    let isBoosted: Bool
}

/// A purchasable starfighter hull. Unlike paint schemes (pure cosmetics),
/// every hull flies differently: fire rate, volley size, bolt damage,
/// handling, and survivability all scale with price. Bought with credits
/// earned from completed runs.
struct ShipClass: Identifiable, Equatable {
    let id: String
    let name: String
    let blurb: String
    /// Credit cost. 0 = owned from the start.
    let price: Int
    /// Accent used for the card, purchase glow, and the hull's bolts in battle.
    let accent: Color
    /// Multiplier on the base fire cooldown (lower = faster).
    let fireScale: Double
    /// Projectiles per volley.
    let boltCount: Int
    /// Damage per bolt.
    let boltDamage: Int
    /// Bullet width multiplier.
    let bulletScale: CGFloat
    /// Movement responsiveness multiplier.
    let speedScale: CGFloat
    /// Extra lives on top of the mode's standard complement.
    let bonusLives: Int
    /// Deploys with the shield power-up already charged.
    let startsShielded: Bool
    /// Slight visual bulk for heavy hulls.
    let hullScale: CGFloat
    /// Seconds the hull's active ability takes to recharge. 0 = no ability.
    let abilityCooldown: TimeInterval
    /// HUD label for the hull's active ability (empty when the hull has none).
    let abilityName: String

    var uiAccent: UIColor { UIColor(accent) }

    var statChips: [ShipStatChip] {
        var chips: [ShipStatChip] = []
        if fireScale < 1 {
            chips.append(ShipStatChip(label: "FIRE", value: String(format: "×%.2f", 1 / fireScale), isBoosted: true))
        } else if fireScale > 1 {
            chips.append(ShipStatChip(label: "FIRE", value: String(format: "×%.2f", 1 / fireScale), isBoosted: false))
        } else {
            chips.append(ShipStatChip(label: "FIRE", value: "×1", isBoosted: false))
        }
        chips.append(ShipStatChip(label: "DMG", value: boltCount > 1 ? "\(boltCount)×\(boltDamage)" : "\(boltDamage)", isBoosted: boltDamage > 1 || boltCount > 1))
        if bonusLives > 0 || startsShielded {
            chips.append(ShipStatChip(label: "HULL", value: bonusLives > 0 ? "+\(bonusLives)" : "SHIELD", isBoosted: true))
        }
        if speedScale != 1 {
            chips.append(ShipStatChip(label: "SPD", value: String(format: "×%.2f", speedScale), isBoosted: speedScale > 1))
        }
        return chips
    }

    /// True when the hull has a usable active ability.
    var hasAbility: Bool { abilityCooldown > 0 && !abilityName.isEmpty }
}

/// The purchasable roster, ordered from the free starter to the flagship.
enum ShipClasses {
    static let all: [ShipClass] = [
        ShipClass(
            id: "vanguard",
            name: "VANGUARD",
            blurb: "Standard-issue interceptor. Balanced, reliable, yours.",
            price: 0,
            accent: Theme.green,
            fireScale: 1.0,
            boltCount: 1,
            boltDamage: 1,
            bulletScale: 1.0,
            speedScale: 1.0,
            bonusLives: 0,
            startsShielded: false,
            hullScale: 1.0,
            abilityCooldown: 0,
            abilityName: ""
        ),
        ShipClass(
            id: "tempest",
            name: "TEMPEST",
            blurb: "Twin afterburners and a hair-trigger cannon. Paper-thin, lightning-fast.",
            price: 2_500,
            accent: Color(red: 0.35, green: 0.85, blue: 1.0),
            fireScale: 0.65,
            boltCount: 1,
            boltDamage: 1,
            bulletScale: 1.0,
            speedScale: 1.2,
            bonusLives: 0,
            startsShielded: false,
            hullScale: 0.96,
            abilityCooldown: 8.0,
            abilityName: "DASH"
        ),
        ShipClass(
            id: "aegis",
            name: "AEGIS",
            blurb: "Armoured bulwark that deploys shielded with a reserve pilot.",
            price: 6_000,
            accent: Color(red: 0.55, green: 0.78, blue: 0.72),
            fireScale: 1.05,
            boltCount: 1,
            boltDamage: 1,
            bulletScale: 1.0,
            speedScale: 0.95,
            bonusLives: 1,
            startsShielded: true,
            hullScale: 1.04,
            abilityCooldown: 12.0,
            abilityName: "FORTIFY"
        ),
        ShipClass(
            id: "nova",
            name: "NOVA",
            blurb: "Twin-linked bolt cannons rake two lanes at once.",
            price: 11_000,
            accent: Theme.amber,
            fireScale: 0.85,
            boltCount: 2,
            boltDamage: 1,
            bulletScale: 1.0,
            speedScale: 1.0,
            bonusLives: 0,
            startsShielded: false,
            hullScale: 1.0,
            abilityCooldown: 10.0,
            abilityName: "BURST"
        ),
        ShipClass(
            id: "hellion",
            name: "HELLION",
            blurb: "Heavy plasma lance that burns straight through armour.",
            price: 18_000,
            accent: Theme.ember,
            fireScale: 1.1,
            boltCount: 1,
            boltDamage: 2,
            bulletScale: 1.6,
            speedScale: 0.9,
            bonusLives: 0,
            startsShielded: false,
            hullScale: 1.07,
            abilityCooldown: 9.0,
            abilityName: "LANCE"
        ),
        ShipClass(
            id: "solaris",
            name: "SOLARIS PRIME",
            blurb: "Flagship of the fleet. Twin lances, golden shielding, everything at once.",
            price: 30_000,
            accent: Color(red: 1.0, green: 0.93, blue: 0.55),
            fireScale: 0.8,
            boltCount: 2,
            boltDamage: 2,
            bulletScale: 1.3,
            speedScale: 1.05,
            bonusLives: 1,
            startsShielded: true,
            hullScale: 1.08,
            abilityCooldown: 14.0,
            abilityName: "OVERDRIVE"
        ),
    ]

    static let defaultShip = all[0]

    static func ship(id: String) -> ShipClass? {
        all.first { $0.id == id }
    }
}
