import SwiftUI

/// Briefing sheet covering controls, the bestiary, and power-ups.
struct HowToPlayView: View {
    var onClose: () -> Void

    var body: some View {
        ZStack {
            StarfieldBackdrop(showSwarm: false, dimmed: true)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("FLIGHT BRIEFING")
                            .font(Theme.display(34))
                            .tracking(2)
                            .foregroundStyle(Theme.green)
                            .neonGlow(Theme.green, radius: 12)
                        Text("Hold the line above the outer colonies.")
                            .font(Theme.label(14, weight: .semibold))
                            .foregroundStyle(Theme.green.opacity(0.7))
                    }

                    section("CONTROLS", tone: Theme.green) {
                        bullet("hand.draw.fill", "Drag anywhere", "Your fighter tracks your thumb in every direction — fly up, back, and side to side.")
                        bullet("hand.tap.fill", "Tap and hold", "Fires your cannon. Turn on Auto Fire in Settings to shoot hands-free.")
                        bullet("pause.circle.fill", "Pause", "Tap the button in the top-left corner mid-run.")
                    }

                    section("SCORING", tone: Theme.amber) {
                        bullet("scope", "Dive kills", "Destroying an enemy mid-dive is worth double points.")
                        bullet("flame.fill", "Combos", "Chain kills within two seconds to stack a multiplier up to x10.")
                        bullet("checkmark.seal.fill", "Wave bonus", "Clear a wave for a bonus that grows every level.")
                    }

                    section("THE SWARM", tone: Theme.green) {
                        ForEach(EnemyKind.allCases, id: \.self) { kind in
                            enemyRow(kind)
                        }
                    }

                    section("POWER-UPS", tone: Theme.amber) {
                        ForEach(PowerUpKind.allCases, id: \.self) { kind in
                            bullet(kind.symbol, kind.title, kind.blurb)
                        }
                    }

                    Text("Every fifth wave a command ship arrives. Break its core before it breaks you.")
                        .font(Theme.label(14, weight: .semibold))
                        .foregroundStyle(Theme.amber)
                        .padding(.vertical, 6)
                }
                .screenColumn()
                .padding(.top, 74)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity)
            }
        }
        .overlay(alignment: .topLeading) {
            CloseChip(action: onClose)
                .padding(.leading, Theme.margin - 6)
                .padding(.top, 12)
        }
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, tone: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(Theme.label(13))
                .tracking(2.4)
                .foregroundStyle(tone.opacity(0.85))

            GlowPanel(tint: tone) {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(16)
            }
        }
    }

    private func bullet(_ symbol: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.amber)
                .frame(width: 24, height: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.label(14))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                Text(body)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.green.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func enemyRow(_ kind: EnemyKind) -> some View {
        HStack(alignment: .top, spacing: 12) {
            EnemyGlyph(kind: kind)
                .frame(width: 26, height: 24)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(kind.displayName.uppercased())
                        .font(Theme.label(14))
                        .tracking(0.8)
                        .foregroundStyle(.white)
                    Text("\(kind.points) PTS")
                        .font(Theme.mono(11, weight: .bold))
                        .foregroundStyle(Theme.amber)
                }
                Text(kind.blurb)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.green.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Miniature vector rendering of an enemy silhouette for the briefing list.
struct EnemyGlyph: View {
    let kind: EnemyKind

    var body: some View {
        Canvas { ctx, size in
            let path = Path(ShipArt.path(for: kind, size: CGSize(width: size.width, height: size.height)))
            let centered = path.applying(CGAffineTransform(translationX: size.width / 2, y: size.height / 2))
            ctx.fill(centered, with: .color(Theme.surface))
            ctx.stroke(centered, with: .color(tint), lineWidth: 1.3)
        }
        .accessibilityHidden(true)
    }

    private var tint: Color {
        switch kind {
        case .scout: Theme.green
        case .striker: Theme.amber
        case .phantom: Color(red: 0.55, green: 0.78, blue: 0.72)
        case .guardian: Color(red: 0.85, green: 1.0, blue: 0.82)
        case .elite: Theme.ember
        }
    }
}
