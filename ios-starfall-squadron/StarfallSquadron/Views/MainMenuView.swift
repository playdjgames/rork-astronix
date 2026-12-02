import Combine
import SwiftUI

/// Root surface: hero ship flying through the starfield with the swarm looming above.
struct MainMenuView: View {
    @Environment(GameStore.self) private var store

    let challenge: DailyChallenge
    let hasFlownDaily: Bool

    var onPlay: () -> Void
    var onDaily: () -> Void
    var onHangar: () -> Void
    var onHowToPlay: () -> Void
    var onHighScores: () -> Void
    var onSettings: () -> Void

    @State private var service = GameCenterService.shared
    @State private var hasAppeared = false
    @State private var hasHeroArrived = false
    @State private var now = Date()

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            StarfieldBackdrop(showSwarm: true)

            GeometryReader { geo in
                let size = geo.size
                // Short devices (SE, mini) drop a tier of scale so nothing clips.
                let compact = size.height < 720
                let columnWidth = min(size.width - Theme.margin * 2, Theme.maxContentWidth)
                let heroHeight = max(64, min(size.height * 0.19, 180))

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        Spacer(minLength: compact ? 6 : 14)

                        VStack(spacing: compact ? 9 : 14) {
                            SquadronCrest(scale: min(compact ? 0.88 : 1.12, columnWidth / 320))
                            ArcadeTitle(
                                top: "ASTRONIX",
                                size: min(compact ? 52 : 62, columnWidth * 0.175)
                            )
                        }
                        .opacity(hasAppeared ? 1 : 0)
                        .offset(y: hasAppeared ? 0 : -18)

                        standings
                            .padding(.top, compact ? 10 : 16)
                            .opacity(hasAppeared ? 1 : 0)

                        Spacer(minLength: compact ? 12 : 20)

                        VStack(spacing: compact ? 11 : 14) {
                            ArcadeButton(title: "PLAY", systemImage: "play.fill", compact: compact) {
                                onPlay()
                            }

                            DailyChallengeCard(
                                challenge: challenge,
                                hasFlown: hasFlownDaily,
                                remaining: challenge.secondsUntilReset(now: now),
                                action: onDaily
                            )

                            VStack(spacing: compact ? 10 : 12) {
                                HStack(spacing: 12) {
                                    GhostButton(title: "HANGAR", systemImage: "airplane", compact: true, action: onHangar)
                                    GhostButton(title: "HOW TO PLAY", systemImage: "book.fill", compact: true, action: onHowToPlay)
                                }
                                HStack(spacing: 12) {
                                    GhostButton(title: "RANKINGS", systemImage: "trophy.fill", compact: true, action: onHighScores)
                                    GhostButton(title: "SETTINGS", systemImage: "gearshape.fill", compact: true, action: onSettings)
                                }
                            }
                        }
                        .opacity(hasAppeared ? 1 : 0)
                        .offset(y: hasAppeared ? 0 : 22)

                        Spacer(minLength: compact ? 6 : 12)

                        // Hero ship rides in the layout flow so it can never sit under the buttons.
                        // It docks last: fading up into position after the menu settles.
                        HeroShip(skin: store.equippedSkin)
                            .frame(width: min(columnWidth * 0.56, 200), height: heroHeight)
                            .allowsHitTesting(false)
                            .opacity(hasHeroArrived ? 1 : 0)
                            .offset(y: hasHeroArrived ? 0 : heroHeight * 0.55)

                        SkinCycleChip(skin: store.equippedSkin)
                            .padding(.bottom, 4)
                            .opacity(hasHeroArrived ? 1 : 0)
                            .offset(y: hasHeroArrived ? 0 : 10)
                    }
                    .screenColumn()
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onReceive(ticker) { now = $0 }
        .task { await service.refreshLocalStanding() }
        .onAppear {
            AudioEngine.shared.playMusic(.menu)
            withAnimation(.spring(response: 0.75, dampingFraction: 0.8).delay(0.05)) {
                hasAppeared = true
            }
            withAnimation(.spring(response: 0.9, dampingFraction: 0.72).delay(0.28)) {
                hasHeroArrived = true
            }
        }
    }

    /// Personal best plus the pilot's live global placing.
    @ViewBuilder
    private var standings: some View {
        VStack(spacing: 5) {
            if store.bestScore > 0 {
                Text("BEST  \(store.bestScore.formatted())")
                    .font(Theme.mono(15, weight: .heavy))
                    .tracking(1.6)
                    .foregroundStyle(Theme.amber)
                    .neonGlow(Theme.amber, radius: 8, intensity: 0.55)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if let rank = service.localRank {
                HStack(spacing: 5) {
                    Image(systemName: "globe")
                        .font(.system(size: 10, weight: .black))
                    Text("GLOBAL RANK #\(rank.formatted())")
                        .font(Theme.label(12))
                        .tracking(1.6)
                }
                .foregroundStyle(Theme.green.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
        }
    }
}
