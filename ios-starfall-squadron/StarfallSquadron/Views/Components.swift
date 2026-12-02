import SwiftUI

/// Large glowing arcade call-to-action.
struct ArcadeButton: View {
    let title: String
    var systemImage: String?
    var tone: Color = Theme.green
    var compact: Bool = false
    var action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button {
            Haptics.medium()
            action()
        } label: {
            HStack(spacing: 12) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: compact ? 19 : 22, weight: .black))
                }
                Text(title)
                    .font(Theme.display(compact ? 25 : 28))
                    .tracking(2.5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: compact ? 56 : 64)
            .background {
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tone.opacity(0.95), tone.opacity(0.55)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.5), lineWidth: 1.5)
            }
            .shadow(color: tone.opacity(0.65), radius: isPressed ? 8 : 22)
            .scaleEffect(isPressed ? 0.96 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isPressed = false }
                }
        )
        .accessibilityLabel(title)
    }
}

/// Outlined secondary action used across menus.
struct GhostButton: View {
    let title: String
    var systemImage: String?
    var tone: Color = Theme.green
    var compact: Bool = false
    var action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            VStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: compact ? 17 : 19, weight: .bold))
                }
                Text(title)
                    .font(Theme.label(compact ? 13 : 15))
                    .tracking(1.2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(tone)
            .frame(maxWidth: .infinity, minHeight: compact ? 54 : 66)
            .padding(.horizontal, 10)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.surface.opacity(0.75))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(tone.opacity(0.6), lineWidth: 1.4)
            }
            .shadow(color: tone.opacity(0.3), radius: isPressed ? 4 : 12)
            .scaleEffect(isPressed ? 0.96 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.12)) { isPressed = true } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { isPressed = false } }
        )
    }
}

/// Menu entry point for the shared daily sortie: codename, modifier, live countdown.
struct DailyChallengeCard: View {
    let challenge: DailyChallenge
    let hasFlown: Bool
    let remaining: TimeInterval
    var action: () -> Void

    @State private var isPressed = false
    @State private var pulse = false

    var body: some View {
        Button {
            Haptics.medium()
            action()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.amber.opacity(0.16))
                        .frame(width: 42, height: 42)
                    Image(systemName: challenge.modifier.symbol)
                        .font(.system(size: 17, weight: .black))
                        .foregroundStyle(Theme.amber)
                }
                .overlay {
                    Circle()
                        .strokeBorder(Theme.amber.opacity(hasFlown ? 0.35 : 0.75), lineWidth: 1.4)
                        .scaleEffect(pulse && !hasFlown ? 1.22 : 1)
                        .opacity(pulse && !hasFlown ? 0 : 1)
                        .frame(width: 42, height: 42)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("DAILY CHALLENGE")
                            .font(Theme.label(11))
                            .tracking(1.8)
                            .foregroundStyle(Theme.amber.opacity(0.9))
                        if hasFlown {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(Theme.green)
                        }
                    }
                    Text(challenge.codename)
                        .font(Theme.display(18))
                        .tracking(1.1)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(formatCountdown(remaining))
                        .font(Theme.mono(12.5, weight: .heavy))
                        .foregroundStyle(Theme.green.opacity(0.85))
                        .lineLimit(1)
                        .fixedSize()
                    HStack(spacing: 2.5) {
                        ForEach(0..<5, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 1, style: .continuous)
                                .fill(i < challenge.threatRating ? Theme.amber : Theme.green.opacity(0.2))
                                .frame(width: 6, height: 9)
                        }
                    }
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.surface.opacity(0.82))
                    .background(
                        LinearGradient(
                            colors: [Theme.amber.opacity(0.14), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.amber.opacity(0.55), lineWidth: 1.4)
            }
            .shadow(color: Theme.amber.opacity(0.3), radius: isPressed ? 5 : 14)
            .scaleEffect(isPressed ? 0.97 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.12)) { isPressed = true } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { isPressed = false } }
        )
        .onAppear {
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                pulse = true
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Daily challenge \(challenge.codename), threat \(challenge.threatRating) of 5")
    }
}

/// The winged-star wordmark used on the menu and the game-over celebration.
struct SquadronCrest: View {
    var scale: CGFloat = 1

    var body: some View {
        HStack(spacing: 10 * scale) {
            wing(flip: false)
            Image(systemName: "star.fill")
                .font(.system(size: 30 * scale, weight: .black))
                .foregroundStyle(Theme.green)
                .neonGlow(Theme.green, radius: 16 * scale)
            wing(flip: true)
        }
        .accessibilityHidden(true)
    }

    private func wing(flip: Bool) -> some View {
        VStack(alignment: flip ? .leading : .trailing, spacing: 4 * scale) {
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(Theme.green.opacity(0.9 - Double(i) * 0.22))
                    .frame(width: (54 - CGFloat(i) * 14) * scale, height: 4 * scale)
            }
        }
        .neonGlow(Theme.green, radius: 8 * scale, intensity: 0.6)
    }
}

/// Green-to-amber title treatment shared by the menu and celebration screens.
/// Pass only `top` for a single-line wordmark; pass both lines for the stacked
/// two-tone treatment used by the game-over banners.
struct ArcadeTitle: View {
    let top: String
    var bottom: String = ""
    var size: CGFloat = 46
    /// Overrides the spoken label when the two lines form one split word (e.g. ASTRO / NIX).
    var spokenName: String? = nil

    var body: some View {
        if bottom.isEmpty {
            singleLine
        } else {
            stacked
        }
    }

    /// One-line wordmark: a horizontal green→amber sweep keeps both brand hues
    /// from the old stacked mark, so ASTRONIX reads as a single word.
    private var singleLine: some View {
        Text(top)
            .font(Theme.display(size))
            .tracking(size * 0.05)
            .foregroundStyle(
                LinearGradient(
                    colors: [Theme.green, Theme.amber],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .neonGlow(Theme.green, radius: 18, intensity: 0.7)
            .neonGlow(Theme.amber, radius: 12, intensity: 0.45)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityLabel(spokenName ?? top)
    }

    private var stacked: some View {
        VStack(spacing: -size * 0.12) {
            Text(top)
                .font(Theme.display(size))
                .tracking(size * 0.05)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.white, Theme.green],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .neonGlow(Theme.green, radius: 18)
            Text(bottom)
                .font(Theme.display(size))
                .tracking(size * 0.05)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(red: 1, green: 0.93, blue: 0.55), Theme.amber],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .neonGlow(Theme.amber, radius: 18)
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.5)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spokenName ?? "\(top) \(bottom)")
    }
}

/// Small circular dismiss control matching the design's top-left close button.
struct CloseChip: View {
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.92))
                .frame(width: 44, height: 44)
                .background {
                    Circle().fill(Theme.surface.opacity(0.85))
                }
                .overlay {
                    Circle().strokeBorder(Theme.green.opacity(0.45), lineWidth: 1.2)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
}

/// Compact chip under the menu hero ship: tap to cycle through unlocked paint
/// schemes without opening the hangar. Shows the hull's name in its own accent.
struct SkinCycleChip: View {
    @Environment(GameStore.self) private var store

    let skin: ShipSkin

    @State private var isPressed = false

    private var unlocked: [ShipSkin] {
        ShipSkins.all.filter { store.isUnlocked($0) }
    }

    var body: some View {
        Button {
            Haptics.light()
            cycleSkin()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 10.5, weight: .black))
                Text(skin.name)
                    .font(Theme.label(11.5))
                    .tracking(1.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.right")
                    .font(.system(size: 8.5, weight: .black))
                    .opacity(0.7)
            }
            .foregroundStyle(skin.accent)
            .padding(.horizontal, 13)
            .frame(minHeight: 32)
            .background {
                Capsule(style: .continuous)
                    .fill(Theme.surface.opacity(0.75))
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(skin.accent.opacity(0.55), lineWidth: 1.2)
            }
            .shadow(color: skin.accent.opacity(isPressed ? 0.3 : 0.55), radius: isPressed ? 5 : 12)
            .scaleEffect(isPressed ? 0.94 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.1)) { isPressed = true } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { isPressed = false } }
        )
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: skin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Equipped ship \(skin.name). Activates the next unlocked ship.")
        .accessibilityAddTraits(.isButton)
    }

    /// Wraps around the roster of earned hulls; harmless no-op when only one is owned.
    private func cycleSkin() {
        let roster = unlocked
        guard let index = roster.firstIndex(where: { $0.id == skin.id }) else {
            store.equip(roster.first ?? ShipSkins.vanguard)
            return
        }
        store.equip(roster[(index + 1) % roster.count])
    }
}
