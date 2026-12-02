import SwiftUI

/// In-battle heads-up display: score, lives, wave, combo, power-up timers, boss bar.
struct HUDView: View {
    @Environment(GameStore.self) private var store

    let session: GameSession
    var onAbility: () -> Void = {}
    var onPause: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                CloseChip(action: onPause)
                    .accessibilityLabel("Pause")

                Text(scoreText)
                    .font(Theme.mono(26, weight: .heavy))
                    .foregroundStyle(Theme.green)
                    .neonGlow(Theme.green, radius: 12)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityLabel("Score \(session.score)")

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 5) {
                        ForEach(0..<max(session.lives, 0), id: \.self) { _ in
                            Image(systemName: "airplane")
                                .font(.system(size: 13, weight: .black))
                                .rotationEffect(.degrees(-45))
                                .foregroundStyle(Theme.green)
                        }
                        Text("x\(max(session.lives, 0))")
                            .font(Theme.mono(15, weight: .heavy))
                            .foregroundStyle(Theme.green)
                    }
                    .neonGlow(Theme.green, radius: 8, intensity: 0.6)
                    .accessibilityLabel("\(session.lives) lives remaining")

                    Text(waveText)
                        .font(Theme.label(15))
                        .tracking(1.6)
                        .foregroundStyle(session.mode == .daily ? Theme.amber.opacity(0.95) : Theme.green.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 6)

            powerUpRail
                .padding(.horizontal, Theme.margin)
                .padding(.top, 10)

            comboBar
                .padding(.top, 8)

            if session.bossActive {
                bossBar
                    .padding(.horizontal, Theme.margin)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            if let banner = session.banner {
                BannerView(banner: banner)
                    .padding(.horizontal, Theme.margin)
                    .padding(.top, 14)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                    .id(banner.id)
            }

            Spacer()
        }
        .overlay(alignment: .bottomTrailing) {
            abilityButton
                .padding(.trailing, 16)
                .padding(.bottom, 10)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: session.bossActive)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: session.banner)
        .animation(.easeOut(duration: 0.2), value: session.comboMultiplier)
        .animation(.easeOut(duration: 0.25), value: session.activePowerUps)
    }

    private var scoreText: String {
        if session.score < 1_000_000 {
            return String(format: "%06d", session.score)
        }
        return session.score.formatted()
    }

    /// Bottom-right hull-ability button: ring fills as the cooldown recharges,
    /// glows in the hull's accent when ready, dims while on cooldown. Hidden
    /// entirely for hulls without an ability (Vanguard).
    @ViewBuilder
    private var abilityButton: some View {
        let ship = store.equippedShip
        if ship.hasAbility {
            let isReady = session.abilityFraction >= 1
            Button {
                onAbility()
            } label: {
                ZStack {
                    Circle()
                        .stroke(ship.accent.opacity(0.22), lineWidth: 3.5)
                    Circle()
                        .trim(from: 0, to: session.abilityFraction)
                        .stroke(
                            ship.accent.opacity(isReady ? 1 : 0.55),
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    Text(ship.abilityName)
                        .font(Theme.label(11))
                        .tracking(1.4)
                        .foregroundStyle(isReady ? ship.accent : ship.accent.opacity(0.45))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 7)
                }
                .frame(width: 62, height: 62)
                .background {
                    Circle().fill(Theme.void.opacity(0.72))
                }
                .neonGlow(ship.accent, radius: isReady ? 12 : 4, intensity: isReady ? 0.8 : 0.35)
            }
            .buttonStyle(.plain)
            .disabled(!isReady)
            .animation(.easeOut(duration: 0.18), value: isReady)
            .accessibilityLabel("Activate \(ship.abilityName)")
        }
    }

    /// Daily runs are a fixed-length set, so the HUD counts sorties instead of endless waves.
    private var waveText: String {
        if session.mode == .daily, session.totalWaves > 0 {
            return "SORTIE \(min(session.wave, session.totalWaves))/\(session.totalWaves)"
        }
        return "WAVE \(session.wave)"
    }

    @ViewBuilder
    private var comboBar: some View {
        if session.comboMultiplier > 1 {
            VStack(spacing: 4) {
                HStack(spacing: 8) {
                    Rectangle()
                        .fill(
                            LinearGradient(colors: [Theme.amber.opacity(0), Theme.amber], startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: 36, height: 1.5)
                    Text("COMBO x\(session.comboMultiplier)")
                        .font(Theme.display(21))
                        .tracking(1.5)
                        .foregroundStyle(Theme.amber)
                        .neonGlow(Theme.amber, radius: 12)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Rectangle()
                        .fill(
                            LinearGradient(colors: [Theme.amber, Theme.amber.opacity(0)], startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: 36, height: 1.5)
                }
                Capsule()
                    .fill(Theme.amber.opacity(0.25))
                    .frame(width: 118, height: 3)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Theme.amber)
                            .frame(width: 118 * session.comboFraction, height: 3)
                    }
            }
            .transition(.scale(scale: 0.85).combined(with: .opacity))
            .accessibilityLabel("Combo multiplier \(session.comboMultiplier)")
        }
    }

    private var bossBar: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("BOSS HP")
                .font(Theme.label(13))
                .tracking(2)
                .foregroundStyle(Theme.amber)

            GeometryReader { geo in
                let segments = 18
                let spacing: CGFloat = 3
                let segWidth = (geo.size.width - spacing * CGFloat(segments - 1)) / CGFloat(segments)
                let filled = Int((Double(segments) * session.bossHealthFraction).rounded(.up))

                HStack(spacing: spacing) {
                    ForEach(0..<segments, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(i < filled ? segmentColor(i, segments) : Theme.surface)
                            .frame(width: segWidth)
                            .shadow(color: i < filled ? segmentColor(i, segments).opacity(0.7) : .clear, radius: 4)
                    }
                }
            }
            .frame(height: 18)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.void.opacity(0.7))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.amber.opacity(0.6), lineWidth: 1.4)
                }
        }
        .accessibilityLabel("Boss health \(Int(session.bossHealthFraction * 100)) percent")
    }

    private func segmentColor(_ index: Int, _ total: Int) -> Color {
        let t = Double(index) / Double(max(total - 1, 1))
        return Color(
            red: 1.0,
            green: 0.72 - t * 0.55,
            blue: 0.0 + t * 0.08
        )
    }

    @ViewBuilder
    private var powerUpRail: some View {
        let items = session.activePowerUps
        if !items.isEmpty || session.shieldCharged {
            HStack(spacing: 8) {
                if session.shieldCharged {
                    powerChip(symbol: PowerUpKind.shield.symbol, title: "SHIELD", fraction: 1, tone: Theme.green)
                }
                ForEach(items) { item in
                    powerChip(
                        symbol: item.kind.symbol,
                        title: item.kind.title,
                        fraction: item.fraction,
                        tone: Theme.amber
                    )
                }
                Spacer(minLength: 0)
            }
            .transition(.opacity)
        }
    }

    private func powerChip(symbol: String, title: String, fraction: Double, tone: Color) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .black))
                Text(title)
                    .font(Theme.label(11))
                    .tracking(0.8)
            }
            .foregroundStyle(tone)

            Capsule()
                .fill(tone.opacity(0.22))
                .frame(height: 2.5)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule()
                            .fill(tone)
                            .frame(width: geo.size.width * fraction)
                    }
                }
                .frame(height: 2.5)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Theme.surface.opacity(0.8))
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(tone.opacity(0.45), lineWidth: 1)
                }
        }
    }
}

/// Wave / boss announcement chevron banner.
struct BannerView: View {
    let banner: GameSession.Banner

    private var tint: Color {
        banner.tone == .amber ? Theme.amber : Theme.green
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(banner.title)
                .font(Theme.display(19))
                .tracking(1.6)
                .foregroundStyle(tint)
                .neonGlow(tint, radius: 12)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let subtitle = banner.subtitle {
                Text(subtitle)
                    .font(Theme.label(13))
                    .tracking(2)
                    .foregroundStyle(tint.opacity(0.8))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 18)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.void.opacity(0.78))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(tint.opacity(0.75), lineWidth: 1.5)
                }
        }
        .shadow(color: tint.opacity(0.4), radius: 14)
        .accessibilityElement(children: .combine)
    }
}
