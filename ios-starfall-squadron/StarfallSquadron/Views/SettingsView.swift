import SwiftUI

/// Control, audio, and haptic preferences.
struct SettingsView: View {
    @Environment(GameStore.self) private var store
    var onClose: () -> Void

    @State private var service = GameCenterService.shared

    var body: some View {
        @Bindable var store = store

        ZStack {
            StarfieldBackdrop(showSwarm: false, dimmed: true)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("SETTINGS")
                        .font(Theme.display(36))
                        .tracking(2.5)
                        .foregroundStyle(Theme.green)
                        .neonGlow(Theme.green, radius: 14)
                        .frame(maxWidth: .infinity)

                    group("FLIGHT") {
                        toggleRow("bolt.fill", "AUTO FIRE", "Your cannon fires continuously.", isOn: $store.autoFire)
                    }

                    group("AUDIO") {
                        toggleRow("music.note", "MUSIC", "Synthwave battle soundtrack.", isOn: $store.musicEnabled)
                        divider
                        toggleRow("speaker.wave.2.fill", "SOUND FX", "Lasers, explosions, and pickups.", isOn: $store.sfxEnabled)
                    }

                    group("FEEDBACK") {
                        toggleRow("iphone.radiowaves.left.and.right", "HAPTICS", "Rumble on hits and explosions.", isOn: $store.hapticsEnabled)
                    }

                    group("GAME CENTER") {
                        gameCenterRow
                    }

                    Text("ASTRONIX  •  An original arcade shooter.")
                        .font(Theme.label(11, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(Theme.green.opacity(0.4))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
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
        .onChange(of: store.hapticsEnabled) { _, newValue in
            Haptics.isEnabled = newValue
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.green.opacity(0.14))
            .frame(height: 1)
            .padding(.horizontal, 16)
    }

    /// Shows the signed-in pilot, or explains why global ranking is unavailable.
    private var gameCenterRow: some View {
        HStack(spacing: 12) {
            Image(systemName: service.isAuthenticated ? "person.crop.circle.badge.checkmark" : "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(service.isAuthenticated ? Theme.green : Theme.amber)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(service.isAuthenticated ? service.localPlayerName.uppercased() : "NOT SIGNED IN")
                    .font(Theme.label(15))
                    .tracking(1.2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(statusCaption)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.green.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if service.isAuthenticated, let rank = service.localRank {
                Text("#\(rank.formatted())")
                    .font(Theme.mono(15, weight: .heavy))
                    .foregroundStyle(Theme.amber)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }

    private var statusCaption: String {
        if service.isAuthenticated {
            return "Scores sync across your devices and rank globally."
        }
        return "Sign in via Settings › Game Center. Runs are saved and uploaded when you do."
    }

    @ViewBuilder
    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(Theme.label(13))
                .tracking(2.4)
                .foregroundStyle(Theme.green.opacity(0.75))

            GlowPanel {
                VStack(spacing: 0) {
                    content()
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func toggleRow(_ symbol: String, _ title: String, _ caption: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.green)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.label(15))
                        .tracking(1.2)
                        .foregroundStyle(.white)
                    Text(caption)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.green.opacity(0.6))
                }
            }
        }
        .tint(Theme.green)
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
    }
}
