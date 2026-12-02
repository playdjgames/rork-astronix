import SwiftUI

/// Mid-run pause overlay.
struct PauseView: View {
    @Environment(GameStore.self) private var store

    let session: GameSession
    var onResume: () -> Void
    var onRestart: () -> Void
    var onMainMenu: () -> Void

    var body: some View {
        @Bindable var store = store

        ZStack {
            Theme.void.opacity(0.82).ignoresSafeArea()

            VStack(spacing: 22) {
                VStack(spacing: 6) {
                    Text("PAUSED")
                        .font(Theme.display(42))
                        .tracking(4)
                        .foregroundStyle(Theme.green)
                        .neonGlow(Theme.green, radius: 16)
                    Text("WAVE \(session.wave)  •  \(session.score.formatted()) PTS")
                        .font(Theme.mono(14, weight: .semibold))
                        .foregroundStyle(Theme.green.opacity(0.75))
                }

                GlowPanel {
                    VStack(spacing: 0) {
                        toggleRow("bolt.fill", "AUTO FIRE", isOn: $store.autoFire)
                        Rectangle().fill(Theme.green.opacity(0.16)).frame(height: 1).padding(.horizontal, 16)
                        toggleRow("music.note", "MUSIC", isOn: $store.musicEnabled)
                        Rectangle().fill(Theme.green.opacity(0.16)).frame(height: 1).padding(.horizontal, 16)
                        toggleRow("speaker.wave.2.fill", "SOUND FX", isOn: $store.sfxEnabled)
                    }
                    .padding(.vertical, 4)
                }

                VStack(spacing: 12) {
                    ArcadeButton(title: "RESUME", systemImage: "play.fill", action: onResume)
                    HStack(spacing: 12) {
                        GhostButton(title: "RESTART", systemImage: "arrow.counterclockwise", compact: true, action: onRestart)
                        GhostButton(title: "MAIN MENU", systemImage: "house.fill", compact: true, action: onMainMenu)
                    }
                }
            }
            .screenColumn(margin: Theme.margin + 6)
        }
    }

    private func toggleRow(_ symbol: String, _ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.green)
                    .frame(width: 24)
                Text(title)
                    .font(Theme.label(15))
                    .tracking(1.2)
                    .foregroundStyle(Theme.green)
            }
        }
        .tint(Theme.green)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}
