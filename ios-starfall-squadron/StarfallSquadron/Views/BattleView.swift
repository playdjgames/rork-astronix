import SpriteKit
import SwiftUI

/// Hosts the SpriteKit simulation plus the HUD, pause, and game-over surfaces.
struct BattleView: View {
    @Environment(GameStore.self) private var store

    var mode: GameMode = .classic
    var challenge: DailyChallenge?
    var onExit: () -> Void

    @State private var session = GameSession()
    @State private var scene: GameScene?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.void.ignoresSafeArea()

                if let scene {
                    SpriteView(
                        scene: scene,
                        options: [.ignoresSiblingOrder, .shouldCullNonVisibleNodes]
                    )
                    .ignoresSafeArea()
                }

                if session.phase != .gameOver {
                    HUDView(session: session, onAbility: {
                        scene?.requestAbility()
                    }) {
                        pause()
                    }
                    .allowsHitTesting(session.phase == .playing)
                }

                if session.phase == .paused {
                    PauseView(
                        session: session,
                        onResume: resume,
                        onRestart: restart,
                        onMainMenu: onExit
                    )
                    .transition(.opacity)
                }

                if session.phase == .gameOver {
                    GameOverView(
                        stats: session.stats,
                        bestScore: store.bestScore,
                        onPlayAgain: restart,
                        onMainMenu: onExit
                    )
                    .transition(.opacity.combined(with: .scale(scale: 1.03)))
                }
            }
            .onAppear { bootIfNeeded(size: geo.size) }
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.28), value: session.phase)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onDisappear {
            AudioEngine.shared.playMusic(.menu)
        }
    }

    private func bootIfNeeded(size: CGSize) {
        guard scene == nil, size.width > 10 else { return }
        let newScene = GameScene(size: size)
        newScene.scaleMode = .resizeFill
        newScene.session = session
        newScene.store = store
        newScene.mode = mode
        newScene.challenge = challenge
        newScene.onGameOver = { _ in
            AudioEngine.shared.setMusicPaused(true)
        }
        scene = newScene
    }

    private func pause() {
        guard session.phase == .playing else { return }
        session.phase = .paused
        scene?.setPaused(true)
        AudioEngine.shared.setMusicPaused(true)
    }

    private func resume() {
        guard session.phase == .paused else { return }
        session.phase = .playing
        scene?.setPaused(false)
        AudioEngine.shared.setMusicPaused(false)
    }

    private func restart() {
        session.phase = .playing
        scene?.setPaused(false)
        AudioEngine.shared.playMusic(.battle)
        AudioEngine.shared.setMusicPaused(false)
        scene?.restart()
    }
}
