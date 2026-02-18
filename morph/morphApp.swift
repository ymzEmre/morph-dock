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
    
    var dockManager: DockManager?
    
    func applicationWillTerminate(_ notification: Notification) {
        // Backup dock on app close
        dockManager?.backupDockOnLifecycle()
        print("🦎 [App] Dock backed up on termination")
    }
}

@main
struct morphApp: App {
    
    @NSApplicationDelegateAdaptor(MorphAppDelegate.self) private var appDelegate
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
                    
                    // Wire up delegate for termination backup
                    appDelegate.dockManager = morphEngine.dockManager
                    
                    // Backup dock on app launch
                    morphEngine.dockManager.backupDockOnLifecycle()
                    print("🦎 [App] Dock backed up on launch")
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

