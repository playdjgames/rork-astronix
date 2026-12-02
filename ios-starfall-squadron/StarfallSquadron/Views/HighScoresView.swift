import GameKit
import SwiftUI

/// Global rankings powered by Game Center, with the device's own runs as an offline fallback.
struct HighScoresView: View {
    @Environment(GameStore.self) private var store
    var onClose: () -> Void

    @State private var service = GameCenterService.shared
    @State private var board: LeaderboardBoard = .classic
    @State private var scope: GKLeaderboard.PlayerScope = .global
    @State private var rows: [LeaderboardRow] = []
    @State private var localRow: LeaderboardRow?
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var isShowingDashboard = false

    var body: some View {
        ZStack {
            StarfieldBackdrop(showSwarm: false, dimmed: true)

            ScrollView {
                VStack(spacing: 18) {
                    header
                    boardPicker
                    scopePicker
                    content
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
        .fullScreenCover(isPresented: $isShowingDashboard) {
            GameCenterDashboard(leaderboardID: board.identifier) {
                isShowingDashboard = false
            }
            .ignoresSafeArea()
        }
        .task { await load() }
        .onChange(of: board) { _, _ in Task { await load() } }
        .onChange(of: scope) { _, _ in Task { await load() } }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 8) {
            SquadronCrest(scale: 0.8)
            Text("RANKINGS")
                .font(Theme.display(36))
                .tracking(2.5)
                .foregroundStyle(Theme.green)
                .neonGlow(Theme.green, radius: 14)

            if service.isAuthenticated {
                HStack(spacing: 6) {
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 11, weight: .black))
                    Text(service.localPlayerName.uppercased())
                        .font(Theme.label(12))
                        .tracking(1.6)
                }
                .foregroundStyle(Theme.amber.opacity(0.9))
                .lineLimit(1)
            }
        }
    }

    private var boardPicker: some View {
        HStack(spacing: 8) {
            ForEach(LeaderboardBoard.allCases) { option in
                segment(
                    title: option.title,
                    isSelected: board == option,
                    tone: option == .daily ? Theme.amber : Theme.green
                ) {
                    guard board != option else { return }
                    Haptics.light()
                    board = option
                }
            }
        }
    }

    private var scopePicker: some View {
        HStack(spacing: 8) {
            segment(title: "GLOBAL", isSelected: scope == .global, tone: Theme.green) {
                guard scope != .global else { return }
                Haptics.light()
                scope = .global
            }
            segment(title: "FRIENDS", isSelected: scope == .friendsOnly, tone: Theme.green) {
                guard scope != .friendsOnly else { return }
                Haptics.light()
                scope = .friendsOnly
            }
        }
    }

    private func segment(title: String, isSelected: Bool, tone: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.label(13))
                .tracking(1.8)
                .foregroundStyle(isSelected ? Theme.void : tone)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background {
                    Capsule(style: .continuous)
                        .fill(isSelected ? tone : Theme.surface.opacity(0.7))
                }
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(tone.opacity(isSelected ? 0 : 0.45), lineWidth: 1.2)
                }
                .shadow(color: isSelected ? tone.opacity(0.5) : .clear, radius: 10)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.2), value: isSelected)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if isLoading && rows.isEmpty {
            loadingState
        } else if !service.isAuthenticated {
            signedOutState
        } else if let loadError, rows.isEmpty {
            messageState(symbol: "antenna.radiowaves.left.and.right.slash", title: "NO SIGNAL", body: loadError)
        } else if rows.isEmpty {
            messageState(
                symbol: "trophy",
                title: scope == .friendsOnly ? "NO FRIENDS RANKED" : "BOARD EMPTY",
                body: scope == .friendsOnly
                    ? "None of your Game Center friends have flown this board yet."
                    : "Be the first pilot to post a score here."
            )
        } else {
            GlowPanel(tint: board == .daily ? Theme.amber : Theme.green) {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { divider }
                        entryRow(row)
                    }
                }
                .padding(.vertical, 6)
            }

            // Pin the pilot's own standing when they sit outside the visible top slice.
            if let localRow, !rows.contains(where: { $0.isLocalPlayer }) {
                VStack(spacing: 8) {
                    Text("YOUR STANDING")
                        .font(Theme.label(11))
                        .tracking(2)
                        .foregroundStyle(Theme.green.opacity(0.6))
                    GlowPanel(tint: Theme.amber) {
                        entryRow(localRow)
                            .padding(.vertical, 4)
                    }
                }
            }

            Button {
                Haptics.light()
                isShowingDashboard = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "rosette")
                        .font(.system(size: 12, weight: .black))
                    Text("OPEN GAME CENTER")
                        .font(Theme.label(13))
                        .tracking(1.6)
                }
                .foregroundStyle(Theme.green.opacity(0.85))
            }
            .buttonStyle(.plain)
            .padding(.top, 2)

            localRunsPanel
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.green.opacity(0.14))
            .frame(height: 1)
            .padding(.horizontal, 16)
    }

    private func entryRow(_ row: LeaderboardRow) -> some View {
        HStack(spacing: 13) {
            Text("\(row.rank)")
                .font(Theme.mono(17, weight: .heavy))
                .foregroundStyle(rankColor(row.rank))
                .frame(width: 30, alignment: .leading)

            ZStack {
                Circle()
                    .fill(row.isLocalPlayer ? Theme.amber.opacity(0.2) : Theme.green.opacity(0.12))
                Text(row.initials)
                    .font(Theme.label(13))
                    .foregroundStyle(row.isLocalPlayer ? Theme.amber : Theme.green.opacity(0.9))
            }
            .frame(width: 34, height: 34)
            .overlay {
                Circle().strokeBorder(
                    (row.isLocalPlayer ? Theme.amber : Theme.green).opacity(0.45),
                    lineWidth: 1.1
                )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(row.name)
                    .font(Theme.label(15))
                    .tracking(0.8)
                    .foregroundStyle(row.isLocalPlayer ? Theme.amber : .white)
                    .lineLimit(1)
                if row.isLocalPlayer {
                    Text("YOU")
                        .font(Theme.label(10))
                        .tracking(1.8)
                        .foregroundStyle(Theme.amber.opacity(0.7))
                }
            }

            Spacer(minLength: 8)

            Text(row.formattedScore)
                .font(Theme.mono(18, weight: .heavy))
                .foregroundStyle(row.isLocalPlayer ? Theme.amber : .white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rank \(row.rank), \(row.name), \(row.score) points")
    }

    private func rankColor(_ rank: Int) -> Color {
        switch rank {
        case 1: Theme.amber
        case 2, 3: Theme.green
        default: Theme.green.opacity(0.6)
        }
    }

    // MARK: - States

    private var loadingState: some View {
        GlowPanel {
            VStack(spacing: 12) {
                ProgressView()
                    .tint(Theme.green)
                Text("SCANNING THE FLEET")
                    .font(Theme.label(14))
                    .tracking(1.8)
                    .foregroundStyle(Theme.green.opacity(0.8))
            }
            .padding(34)
            .frame(maxWidth: .infinity)
        }
    }

    private var signedOutState: some View {
        VStack(spacing: 14) {
            GlowPanel(tint: Theme.amber) {
                VStack(spacing: 10) {
                    Image(systemName: "person.crop.circle.badge.exclamationmark")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(Theme.amber.opacity(0.8))
                    Text("GAME CENTER OFFLINE")
                        .font(Theme.label(16))
                        .tracking(1.6)
                        .foregroundStyle(Theme.amber)
                    Text("Sign in to Game Center in Settings to rank globally and carry your scores between devices. Runs you fly now are saved and uploaded automatically once you sign in.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.green.opacity(0.7))
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }

            localRunsPanel
        }
    }

    private func messageState(symbol: String, title: String, body: String) -> some View {
        GlowPanel {
            VStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(Theme.green.opacity(0.6))
                Text(title)
                    .font(Theme.label(16))
                    .tracking(1.6)
                    .foregroundStyle(Theme.green)
                Text(body)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.green.opacity(0.65))
                    .multilineTextAlignment(.center)
            }
            .padding(26)
            .frame(maxWidth: .infinity)
        }
    }

    /// This device's own recent runs — always available, even with no connection.
    @ViewBuilder
    private var localRunsPanel: some View {
        if !store.highScores.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("THIS DEVICE")
                    .font(Theme.label(11))
                    .tracking(2)
                    .foregroundStyle(Theme.green.opacity(0.55))

                GlowPanel {
                    VStack(spacing: 0) {
                        ForEach(Array(store.highScores.prefix(5).enumerated()), id: \.element.id) { index, entry in
                            if index > 0 { divider }
                            HStack(spacing: 12) {
                                Text("\(index + 1)")
                                    .font(Theme.mono(14, weight: .heavy))
                                    .foregroundStyle(Theme.green.opacity(0.6))
                                    .frame(width: 20, alignment: .leading)
                                Text(entry.score.formatted())
                                    .font(Theme.mono(16, weight: .heavy))
                                    .foregroundStyle(.white.opacity(0.9))
                                Spacer(minLength: 8)
                                Text("WAVE \(entry.wave)")
                                    .font(Theme.label(12))
                                    .tracking(1.2)
                                    .foregroundStyle(Theme.amber.opacity(0.8))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Loading

    private func load() async {
        guard service.isAuthenticated else {
            rows = []
            localRow = nil
            return
        }

        isLoading = true
        loadError = nil
        defer { isLoading = false }

        do {
            let result = try await service.loadEntries(board: board, scope: scope)
            rows = result.rows
            localRow = result.local
        } catch {
            rows = []
            localRow = nil
            loadError = error.localizedDescription
        }
    }
}
