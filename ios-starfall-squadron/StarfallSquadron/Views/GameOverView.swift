import SwiftUI

/// Run summary with the "NEW HIGH SCORE!" celebration.
struct GameOverView: View {
    let stats: RunStats
    let bestScore: Int
    var onPlayAgain: () -> Void
    var onMainMenu: () -> Void

    @State private var service = GameCenterService.shared
    @State private var revealed = false
    @State private var burstScale: CGFloat = 0.6

    var body: some View {
        ZStack {
            StarfieldBackdrop(showSwarm: false, dimmed: true)

            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 70)

                    header
                        .screenColumn()

                    statPanel
                        .screenColumn()
                        .padding(.top, 30)
                        .opacity(revealed ? 1 : 0)
                        .offset(y: revealed ? 0 : 20)

                    VStack(spacing: 14) {
                        ArcadeButton(title: "PLAY AGAIN", systemImage: "play.fill", action: onPlayAgain)
                        GhostButton(title: "MAIN MENU", systemImage: "house.fill", action: onMainMenu)
                    }
                    .screenColumn()
                    .padding(.top, 28)
                    .opacity(revealed ? 1 : 0)
                    .offset(y: revealed ? 0 : 24)

                    Spacer(minLength: 40)
                }
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.15)) {
                revealed = true
            }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) {
                burstScale = 1
            }
            if stats.isNewRecord || stats.didClear { Haptics.success() }
            // The score was just submitted; pull the updated global placement.
            Task { await service.refreshLocalStanding() }
        }
    }

    @ViewBuilder
    private var header: some View {
        VStack(spacing: 12) {
            SquadronCrest(scale: 1.0)
            if stats.didClear {
                ArcadeTitle(top: "SORTIE", bottom: "COMPLETE!", size: 44)
            } else if stats.isNewRecord {
                ArcadeTitle(top: "NEW", bottom: stats.mode == .daily ? "DAILY BEST!" : "HIGH SCORE!", size: 44)
            } else {
                ArcadeTitle(top: "RUN", bottom: "COMPLETE", size: 44)
            }

            if stats.mode == .daily, !stats.challengeCodename.isEmpty {
                Text("DAILY  ·  \(stats.challengeCodename)")
                    .font(Theme.label(12))
                    .tracking(2)
                    .foregroundStyle(Theme.amber.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .scaleEffect(burstScale)
        .background {
            if stats.isNewRecord || stats.didClear {
                RadialGradient(
                    colors: [Theme.amber.opacity(0.35), .clear],
                    center: .center,
                    startRadius: 10,
                    endRadius: 190
                )
                .scaleEffect(burstScale * 1.2)
                .blur(radius: 12)
            }
        }
    }

    private var statPanel: some View {
        GlowPanel {
            VStack(spacing: 0) {
                statRow("star.fill", "FINAL SCORE", stats.score.formatted(), highlight: true)
                divider
                if stats.mode == .classic {
                    statRow("trophy.fill", "HIGHEST SCORE", max(bestScore, stats.score).formatted())
                    divider
                }
                if let rank = service.localRank, stats.mode == .classic {
                    statRow("globe", "GLOBAL RANK", "#\(rank.formatted())")
                    divider
                }
                statRow("scope", "ENEMIES DESTROYED", "\(stats.enemiesDestroyed)")
                divider
                statRow("bolt.fill", "HIGHEST COMBO", "x\(stats.highestCombo)")
                divider
                if stats.mode == .daily, stats.totalWaves > 0 {
                    statRow(
                        "flag.checkered",
                        "SORTIES FLOWN",
                        "\(min(stats.waveReached, stats.totalWaves))/\(stats.totalWaves)"
                    )
                } else {
                    statRow("chevron.up.chevron.down", "WAVE REACHED", "\(stats.waveReached)")
                }
                divider
                statRow("coins", "CREDITS EARNED", "+\(stats.creditsEarned.formatted())")
            }
            .padding(.vertical, 6)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.green.opacity(0.16))
            .frame(height: 1)
            .padding(.horizontal, 16)
    }

    private func statRow(_ symbol: String, _ title: String, _ value: String, highlight: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.green)
                .frame(width: 26)
            Text(title)
                .font(Theme.label(15))
                .tracking(1.1)
                .foregroundStyle(Theme.green)
            Spacer(minLength: 8)
            Text(value)
                .font(Theme.mono(highlight ? 24 : 21, weight: .heavy))
                .foregroundStyle(.white)
                .neonGlow(highlight ? Theme.amber : Theme.green, radius: highlight ? 10 : 6, intensity: 0.5)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value)")
    }
}
