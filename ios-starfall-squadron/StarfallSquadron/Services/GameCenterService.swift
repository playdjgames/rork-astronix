import GameKit
import Observation
import SwiftUI
import UIKit

/// One row of a Game Center leaderboard, flattened for SwiftUI rendering.
nonisolated struct LeaderboardRow: Identifiable, Equatable, Sendable {
    let id: String
    let rank: Int
    let name: String
    let score: Int
    let formattedScore: String
    let isLocalPlayer: Bool

    /// Up to two initials used for the arcade monogram badge.
    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }
        return letters.isEmpty ? "?" : letters.joined().uppercased()
    }
}

/// Which board a score belongs to.
nonisolated enum LeaderboardBoard: String, CaseIterable, Identifiable, Sendable {
    case classic
    case daily

    var id: String { rawValue }

    /// IDs must match the leaderboards configured in App Store Connect.
    var identifier: String {
        switch self {
        case .classic: "starfall.squadron.classic"
        case .daily: "starfall.squadron.daily"
        }
    }

    var title: String {
        switch self {
        case .classic: "CLASSIC"
        case .daily: "DAILY"
        }
    }
}

/// Game Center authentication, score submission, and leaderboard reads.
///
/// Scores are submitted to Apple's servers so they follow the player's Apple Account
/// across devices and rank globally. Submissions made while offline or signed out are
/// queued locally and flushed as soon as authentication succeeds.
@Observable
final class GameCenterService {
    enum AuthState: Equatable {
        case idle
        case authenticating
        case authenticated
        case unavailable(String)
    }

    static let shared = GameCenterService()

    private enum Keys {
        static let pendingClassic = "starfall.gc.pendingClassic"
        static let pendingDaily = "starfall.gc.pendingDaily"
    }

    private let defaults = UserDefaults.standard

    private(set) var authState: AuthState = .idle
    private(set) var localPlayerName: String = ""
    /// The player's all-time global rank on the classic board, when known.
    private(set) var localRank: Int?
    private(set) var localBestScore: Int?

    var isAuthenticated: Bool {
        if case .authenticated = authState { return true }
        return false
    }

    private init() {}

    // MARK: - Authentication

    /// Starts Game Center sign-in. Safe to call more than once; only the first call arms
    /// the handler, and Game Center re-invokes it whenever the account changes.
    func authenticate() {
        guard authState == .idle else { return }
        authState = .authenticating

        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            guard let self else { return }
            if let viewController {
                self.present(viewController)
                return
            }

            if GKLocalPlayer.local.isAuthenticated {
                self.authState = .authenticated
                self.localPlayerName = GKLocalPlayer.local.displayName
                Task { await self.flushPendingScores() }
                Task { await self.refreshLocalStanding() }
            } else {
                let reason = error?.localizedDescription ?? "Game Center is not signed in on this device."
                self.authState = .unavailable(reason)
            }
        }
    }

    private func present(_ viewController: UIViewController) {
        guard
            let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene
                ?? UIApplication.shared.connectedScenes.first as? UIWindowScene
        else { return }

        let root: UIViewController? = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
            ?? scene.windows.first?.rootViewController

        guard let root else { return }

        var presenter = root
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        presenter.present(viewController, animated: true)
    }

    // MARK: - Submitting

    /// Posts a finished run to Game Center, queueing it if the player is not signed in yet.
    func submit(score: Int, board: LeaderboardBoard) {
        guard score > 0 else { return }
        guard GKLocalPlayer.local.isAuthenticated else {
            queue(score: score, board: board)
            return
        }

        Task {
            do {
                try await GKLeaderboard.submitScore(
                    score,
                    context: 0,
                    player: GKLocalPlayer.local,
                    leaderboardIDs: [board.identifier]
                )
                if board == .classic { await refreshLocalStanding() }
            } catch {
                // Network hiccup or unconfigured board — keep it for the next launch.
                queue(score: score, board: board)
            }
        }
    }

    private func queue(score: Int, board: LeaderboardBoard) {
        let key = board == .classic ? Keys.pendingClassic : Keys.pendingDaily
        let existing = defaults.integer(forKey: key)
        if score > existing {
            defaults.set(score, forKey: key)
        }
    }

    /// Sends the best score recorded while signed out, then clears the queue.
    private func flushPendingScores() async {
        for board in LeaderboardBoard.allCases {
            let key = board == .classic ? Keys.pendingClassic : Keys.pendingDaily
            let pending = defaults.integer(forKey: key)
            guard pending > 0 else { continue }
            do {
                try await GKLeaderboard.submitScore(
                    pending,
                    context: 0,
                    player: GKLocalPlayer.local,
                    leaderboardIDs: [board.identifier]
                )
                defaults.removeObject(forKey: key)
            } catch {
                // Leave it queued; the next successful auth will retry.
            }
        }
    }

    // MARK: - Reading

    /// Refreshes the cached global rank shown on the menu and leaderboard header.
    func refreshLocalStanding() async {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        do {
            let boards = try await GKLeaderboard.loadLeaderboards(IDs: [LeaderboardBoard.classic.identifier])
            guard let board = boards.first else { return }
            let (local, _, _) = try await board.loadEntries(
                for: .global,
                timeScope: .allTime,
                range: NSRange(location: 1, length: 1)
            )
            localRank = local?.rank
            localBestScore = local?.score
        } catch {
            localRank = nil
        }
    }

    /// Loads the top slice of a board plus the local player's own entry.
    func loadEntries(
        board: LeaderboardBoard,
        scope: GKLeaderboard.PlayerScope,
        limit: Int = 25
    ) async throws -> (local: LeaderboardRow?, rows: [LeaderboardRow]) {
        guard GKLocalPlayer.local.isAuthenticated else {
            throw GameCenterError.notAuthenticated
        }

        let boards = try await GKLeaderboard.loadLeaderboards(IDs: [board.identifier])
        guard let leaderboard = boards.first else {
            throw GameCenterError.boardUnavailable
        }

        let (localEntry, entries, _) = try await leaderboard.loadEntries(
            for: scope,
            timeScope: .allTime,
            range: NSRange(location: 1, length: max(1, min(limit, 100)))
        )

        let localID = GKLocalPlayer.local.gamePlayerID
        return (
            local: localEntry.map { row(from: $0, localID: localID) },
            rows: entries.map { row(from: $0, localID: localID) }
        )
    }

    private func row(from entry: GKLeaderboard.Entry, localID: String) -> LeaderboardRow {
        LeaderboardRow(
            id: "\(entry.player.gamePlayerID)-\(entry.rank)",
            rank: entry.rank,
            name: entry.player.displayName,
            score: entry.score,
            formattedScore: entry.formattedScore ?? entry.score.formatted(),
            isLocalPlayer: entry.player.gamePlayerID == localID
        )
    }
}

nonisolated enum GameCenterError: LocalizedError {
    case notAuthenticated
    case boardUnavailable

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: "Sign in to Game Center to see global rankings."
        case .boardUnavailable: "This leaderboard isn't available yet."
        }
    }
}

/// Hosts the native Game Center dashboard so pilots can browse full rankings and friends.
struct GameCenterDashboard: UIViewControllerRepresentable {
    var state: GKGameCenterViewControllerState = .leaderboards
    var leaderboardID: String?
    var onFinish: () -> Void

    func makeUIViewController(context: Context) -> GKGameCenterViewController {
        let controller: GKGameCenterViewController
        if let leaderboardID {
            controller = GKGameCenterViewController(
                leaderboardID: leaderboardID,
                playerScope: .global,
                timeScope: .allTime
            )
        } else {
            controller = GKGameCenterViewController(state: state)
        }
        controller.gameCenterDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: GKGameCenterViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, GKGameCenterControllerDelegate {
        private let onFinish: () -> Void

        init(onFinish: @escaping () -> Void) {
            self.onFinish = onFinish
        }

        func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
            gameCenterViewController.dismiss(animated: true)
            onFinish()
        }
    }
}
