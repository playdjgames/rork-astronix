import Combine
import SwiftUI

/// Briefing room for the shared daily sortie: codename, seed, modifier, threat
/// rating, live reset countdown, and the pilot's result for the day.
struct DailyChallengeView: View {
    @Environment(GameStore.self) private var store

    let challenge: DailyChallenge
    var onLaunch: () -> Void
    var onClose: () -> Void

    @State private var now = Date()
    @State private var revealed = false

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var result: DailyResult? { store.dailyResult(for: challenge.dayIndex) }
    private var streak: Int { store.dailyStreak(today: challenge.dayIndex) }

    var body: some View {
        ZStack {
            StarfieldBackdrop(showSwarm: false, dimmed: true)

            ScrollView {
                VStack(spacing: 18) {
                    header
                    countdownStrip
                    modifierPanel
                    intelPanel

                    if let result {
                        resultPanel(result)
                    }

                    ArcadeButton(
                        title: result == nil ? "LAUNCH SORTIE" : "FLY AGAIN",
                        systemImage: "paperplane.fill",
                        tone: Theme.amber,
                        action: onLaunch
                    )
                    .padding(.top, 4)

                    Text("Every pilot flies this exact sortie until reset.")
                        .font(Theme.label(12, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Theme.green.opacity(0.55))
                        .multilineTextAlignment(.center)
                }
                .screenColumn()
                .padding(.top, 72)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 18)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .overlay(alignment: .topLeading) {
            CloseChip(action: onClose)
                .padding(.leading, Theme.margin - 6)
                .padding(.top, 12)
        }
        .onReceive(ticker) { now = $0 }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) { revealed = true }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 13, weight: .black))
                Text("DAILY CHALLENGE")
                    .font(Theme.label(13))
                    .tracking(2.4)
            }
            .foregroundStyle(Theme.amber)
            .neonGlow(Theme.amber, radius: 10, intensity: 0.6)

            Text(challenge.codename)
                .font(Theme.display(40))
                .tracking(2)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(red: 1, green: 0.93, blue: 0.55), Theme.amber],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .neonGlow(Theme.amber, radius: 18)
                .lineLimit(2)
                .minimumScaleFactor(0.55)
                .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                tag("\(challenge.dateLabel) UTC", tone: Theme.green)
                tag("SEED \(challenge.seedTag)", tone: Theme.green)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func tag(_ text: String, tone: Color) -> some View {
        Text(text)
            .font(Theme.mono(11, weight: .heavy))
            .tracking(0.8)
            .foregroundStyle(tone.opacity(0.85))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background {
                Capsule().fill(Theme.surface.opacity(0.8))
            }
            .overlay {
                Capsule().strokeBorder(tone.opacity(0.35), lineWidth: 1)
            }
    }

    private var countdownStrip: some View {
        let remaining = challenge.secondsUntilReset(now: now)
        let fraction = remaining / 86_400

        return GlowPanel(tint: Theme.amber) {
            VStack(spacing: 8) {
                HStack {
                    Text("RESETS IN")
                        .font(Theme.label(12))
                        .tracking(2)
                        .foregroundStyle(Theme.amber.opacity(0.85))
                    Spacer()
                    Text(formatCountdown(remaining))
                        .font(Theme.mono(22, weight: .heavy))
                        .foregroundStyle(.white)
                        .neonGlow(Theme.amber, radius: 8, intensity: 0.5)
                        .contentTransition(.numericText())
                }

                Capsule()
                    .fill(Theme.amber.opacity(0.2))
                    .frame(height: 4)
                    .overlay(alignment: .leading) {
                        GeometryReader { geo in
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Theme.amber, Theme.ember],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * fraction)
                        }
                    }
                    .frame(height: 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .accessibilityLabel("Resets in \(formatCountdown(remaining))")
    }

    private var modifierPanel: some View {
        GlowPanel {
            HStack(spacing: 14) {
                Image(systemName: challenge.modifier.symbol)
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(Theme.amber)
                    .neonGlow(Theme.amber, radius: 10, intensity: 0.6)
                    .frame(width: 38)

                VStack(alignment: .leading, spacing: 4) {
                    Text(challenge.modifier.title)
                        .font(Theme.display(21))
                        .tracking(1.4)
                        .foregroundStyle(.white)
                    Text(challenge.modifier.blurb)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.green.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .accessibilityElement(children: .combine)
    }

    private var intelPanel: some View {
        GlowPanel {
            VStack(spacing: 0) {
                threatRow
                divider
                intelRow("flag.checkered", "SORTIES", "\(challenge.waveCount)")
                divider
                intelRow("airplane", "STARFIGHTERS", "\(challenge.startingLives)")
                divider
                intelRow("gauge.with.dots.needle.67percent", "SPEED", String(format: "%.0f%%", challenge.speedScale * 100))
                if streak > 0 {
                    divider
                    intelRow("flame.fill", "STREAK", "\(streak) DAY\(streak == 1 ? "" : "S")", tone: Theme.amber)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var threatRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.amber)
                .frame(width: 26)
            Text("THREAT")
                .font(Theme.label(14))
                .tracking(1.2)
                .foregroundStyle(Theme.green)
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                ForEach(0..<5, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(i < challenge.threatRating ? Theme.amber : Theme.surface)
                        .frame(width: 13, height: 16)
                        .shadow(color: i < challenge.threatRating ? Theme.amber.opacity(0.7) : .clear, radius: 4)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Threat rating \(challenge.threatRating) of 5")
    }

    private func intelRow(_ symbol: String, _ title: String, _ value: String, tone: Color = Theme.green) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tone)
                .frame(width: 26)
            Text(title)
                .font(Theme.label(14))
                .tracking(1.2)
                .foregroundStyle(Theme.green)
            Spacer(minLength: 8)
            Text(value)
                .font(Theme.mono(17, weight: .heavy))
                .foregroundStyle(.white)
                .neonGlow(tone, radius: 6, intensity: 0.45)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value)")
    }

    private func resultPanel(_ result: DailyResult) -> some View {
        GlowPanel(tint: result.cleared ? Theme.amber : Theme.green) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: result.cleared ? "checkmark.seal.fill" : "hourglass")
                        .font(.system(size: 14, weight: .black))
                    Text(result.cleared ? "SORTIE COMPLETE" : "BEST ATTEMPT")
                        .font(Theme.label(13))
                        .tracking(2)
                }
                .foregroundStyle(result.cleared ? Theme.amber : Theme.green)

                Text(result.score.formatted())
                    .font(Theme.mono(32, weight: .heavy))
                    .foregroundStyle(.white)
                    .neonGlow(result.cleared ? Theme.amber : Theme.green, radius: 12, intensity: 0.6)

                HStack(spacing: 18) {
                    Text("SORTIE \(result.wave)/\(challenge.waveCount)")
                    Text("\(result.attempts) RUN\(result.attempts == 1 ? "" : "S")")
                }
                .font(Theme.label(12))
                .tracking(1.2)
                .foregroundStyle(Theme.green.opacity(0.65))
            }
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.green.opacity(0.14))
            .frame(height: 1)
            .padding(.horizontal, 16)
    }
}
