//
//  StarfallSquadronApp.swift
//  StarfallSquadron
//
//  Created by Rork on September 13, 2026.
//

import SwiftUI

@main
struct StarfallSquadronApp: App {
    init() {
        // Game Center must be authenticated once, at launch.
        GameCenterService.shared.authenticate()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
