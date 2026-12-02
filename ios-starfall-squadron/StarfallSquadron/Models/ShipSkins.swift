import SwiftUI
import UIKit

/// A paint scheme for the player's starfighter. Skins are cosmetic only —
/// they are unlocked permanently by reaching lifetime "fleet score" milestones
/// (the running total of every score ever posted, classic and daily alike).
struct ShipSkin: Identifiable, Equatable {
    let id: String
    let name: String
    let blurb: String
    /// Fleet score required to fly this hull. 0 = available from the start.
    let unlockScore: Int
    /// Hull outline, glow, and shield tint.
    let accent: Color
    /// Engine plume and exhaust particles.
    let thruster: Color
    /// Cockpit core dot.
    let core: Color
    /// Dark interior fill of the hull silhouette.
    let hullFill: Color

    var uiAccent: UIColor { UIColor(accent) }
    var uiThruster: UIColor { UIColor(thruster) }
    var uiCore: UIColor { UIColor(core) }
    var uiHullFill: UIColor { UIColor(hullFill) }
}

/// The full roster, ordered from most veteran to newest recruit.
enum ShipSkins {
    static let all: [ShipSkin] = [
        ShipSkin(
            id: "vanguard",
            name: "VANGUARD",
            blurb: "Standard-issue interceptor of the squadron line.",
            unlockScore: 0,
            accent: Theme.green,
            thruster: Theme.green,
            core: Theme.amber,
            hullFill: Color(red: 0.04, green: 0.12, blue: 0.06)
        ),
        ShipSkin(
            id: "emberline",
            name: "EMBERLINE",
            blurb: "Afterburn trim salvaged from the first stellar war.",
            unlockScore: 20_000,
            accent: Theme.amber,
            thruster: Theme.amber,
            core: Theme.ember,
            hullFill: Color(red: 0.12, green: 0.09, blue: 0.03)
        ),
        ShipSkin(
            id: "spectre",
            name: "SPECTRE",
            blurb: "Prototype stealth coat that drinks the dark between stars.",
            unlockScore: 60_000,
            accent: Color(red: 0.82, green: 1.0, blue: 0.9),
            thruster: Color(red: 0.55, green: 0.78, blue: 0.72),
            core: Color(red: 0.85, green: 1.0, blue: 0.82),
            hullFill: Color(red: 0.07, green: 0.09, blue: 0.09)
        ),
        ShipSkin(
            id: "bloodmoon",
            name: "BLOODMOON",
            blurb: "War-painted hull of the squadron's most reckless ace.",
            unlockScore: 120_000,
            accent: Theme.ember,
            thruster: Theme.ember,
            core: Theme.amber,
            hullFill: Color(red: 0.13, green: 0.04, blue: 0.03)
        ),
        ShipSkin(
            id: "solarflare",
            name: "SOLARFLARE",
            blurb: "Ceremonial gold plating worn by fleet champions.",
            unlockScore: 200_000,
            accent: Color(red: 1.0, green: 0.93, blue: 0.55),
            thruster: Color(red: 1.0, green: 0.72, blue: 0.0),
            core: Color.white,
            hullFill: Color(red: 0.14, green: 0.11, blue: 0.02)
        ),
        ShipSkin(
            id: "glacier",
            name: "GLACIER",
            blurb: "Cryo-cored hull flown only in the deepest cold of space.",
            unlockScore: 350_000,
            accent: Color(red: 0.35, green: 0.85, blue: 1.0),
            thruster: Color(red: 0.35, green: 0.85, blue: 1.0),
            core: Color.white,
            hullFill: Color(red: 0.03, green: 0.09, blue: 0.12)
        ),
    ]

    static let vanguard = all[0]

    static func skin(id: String) -> ShipSkin? {
        all.first { $0.id == id }
    }

    /// The next skin the pilot has not yet earned, if any.
    static func nextLocked(careerScore: Int) -> ShipSkin? {
        all.first { careerScore < $0.unlockScore }
    }
}
