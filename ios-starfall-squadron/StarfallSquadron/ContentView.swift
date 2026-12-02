import SwiftUI
import UIKit

/// Root navigation surface: menu plus full-screen battle, briefing, scores, and settings.
struct ContentView: View {
    @State private var store = GameStore()
    @State private var isPlaying = false
    @State private var isShowingHowToPlay = false
    @State private var isShowingHighScores = false
    @State private var isShowingSettings = false
    @State private var isShowingHangar = false
    @State private var isShowingDaily = false
    @State private var runMode: GameMode = .classic
    @State private var challenge: DailyChallenge = DailyChallenge.current()

    var body: some View {
        MainMenuView(
            challenge: challenge,
            hasFlownDaily: store.dailyResult(for: challenge.dayIndex) != nil,
            onPlay: {
                runMode = .classic
                isPlaying = true
            },
            onDaily: { isShowingDaily = true },
            onHangar: { isShowingHangar = true },
            onHowToPlay: { isShowingHowToPlay = true },
            onHighScores: { isShowingHighScores = true },
            onSettings: { isShowingSettings = true }
        )
        .environment(store)
        .preferredColorScheme(.dark)
        .statusBarHidden(false)
        .fullScreenCover(isPresented: $isPlaying) {
            BattleView(
                mode: runMode,
                challenge: runMode == .daily ? challenge : nil
            ) {
                isPlaying = false
                refreshChallenge()
            }
            .environment(store)
            .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $isShowingDaily) {
            DailyChallengeView(
                challenge: challenge,
                onLaunch: {
                    runMode = .daily
                    isShowingDaily = false
                    // Let the briefing dismiss before the battle takes over.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        isPlaying = true
                    }
                },
                onClose: { isShowingDaily = false }
            )
            .environment(store)
            .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $isShowingHangar) {
            HangarView { isShowingHangar = false }
                .environment(store)
                .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $isShowingHowToPlay) {
            HowToPlayView { isShowingHowToPlay = false }
                .environment(store)
                .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $isShowingHighScores) {
            HighScoresView { isShowingHighScores = false }
                .environment(store)
                .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $isShowingSettings) {
            SettingsView { isShowingSettings = false }
                .environment(store)
                .preferredColorScheme(.dark)
        }
        .task {
            AudioEngine.shared.prepare()
            Haptics.prepare()
            Haptics.isEnabled = store.hapticsEnabled
            AudioEngine.shared.playMusic(.menu)
        }
        .onReceive(
            NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
        ) { _ in
            refreshChallenge()
        }
    }

    /// Rolls the briefing over when the 24-hour window elapses while the app is open.
    private func refreshChallenge() {
        let today = DailyChallenge.current()
        if today.dayIndex != challenge.dayIndex {
            challenge = today
        }
    }
}

#Preview {
    ContentView()
}
