//
//  morphApp.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI
import SwiftData

@main
struct morphApp: App {
    
    @State private var morphEngine = MorphEngine()
    @State private var appSettings = AppSettings()
    
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            DockProfile.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        // Main Window
        WindowGroup(id: "main") {
            ContentView(morphEngine: morphEngine, appSettings: appSettings)
                .frame(minWidth: 760, minHeight: 520)
                .onAppear {
                    appSettings.applyAllSettings()
                }
        }
        .modelContainer(sharedModelContainer)
        .windowStyle(.automatic)
        .defaultSize(width: 900, height: 620)
        
        // Menu Bar Extra
        MenuBarExtra(isInserted: Binding(
            get: { appSettings.showInMenuBar },
            set: { appSettings.showInMenuBar = $0 }
        )) {
            MenuBarView(morphEngine: morphEngine)
                .modelContainer(sharedModelContainer)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "sparkle")
            }
        }
        .menuBarExtraStyle(.window)
    }
}
