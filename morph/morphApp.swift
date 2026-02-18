//
//  morphApp.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI
import SwiftData

// MARK: - App Delegate for termination event
final class MorphAppDelegate: NSObject, NSApplicationDelegate {
    
    var morphEngine: MorphEngine?
    
    func applicationWillTerminate(_ notification: Notification) {
        // Backup dock on app close (safely via MorphEngine)
        Task { @MainActor in
            await morphEngine?.syncDefaultProfile()
        }
        print("🦎 [App] Termination backup requested via MorphEngine")
        // Give a tiny bit of time for the sync (though it's synchronous logic mostly)
        Thread.sleep(forTimeInterval: 0.1)
    }
}

@main
struct morphApp: App {
    
    @NSApplicationDelegateAdaptor(MorphAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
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
                    
                    // Wire up delegate for safe termination backup
                    appDelegate.morphEngine = morphEngine
                    
                    // Backup dock on app launch (if safe)
                    // We need a slight delay to ensure modelContext is ready in ContentView
                    Task {
                        try? await Task.sleep(for: .seconds(0.5))
                        await morphEngine.syncDefaultProfile()
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        // Check for backup update when app becomes active
                        Task {
                            await morphEngine.syncDefaultProfile()
                        }
                    }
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

