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
    var appSettings: AppSettings?
    
    func applicationWillTerminate(_ notification: Notification) {
        if let settings = appSettings, settings.quitBehavior == .restoreDefault {
             print("🦎 [App] Quit Behavior: Restore Default Profile")
             morphEngine?.syncRestoreOriginalDock()
             // Give time for synchronous file operations and killall command
             Thread.sleep(forTimeInterval: 0.5)
        } else {
            // Default: Keep selected (Backup current state)
            Task { @MainActor in
                morphEngine?.dockManager.saveOriginalBackup()
            }
            print("🦎 [App] Quit Behavior: Keep Selected (Backup saved)")
            Thread.sleep(forTimeInterval: 0.2)
        }
    }
}

@main
struct morphApp: App {
    
    @NSApplicationDelegateAdaptor(MorphAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var morphEngine = MorphEngine()
    @State private var appSettings = AppSettings()
    @State private var dockWindowController = DockWindowController()
    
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
        Window("Dock Morph", id: "main") {
            ContentView(morphEngine: morphEngine, appSettings: appSettings, dockWindowController: dockWindowController)
                .frame(minWidth: 820, minHeight: 490)
                .onAppear {
                    appSettings.applyAllSettings()
                    
                    // Wire up delegate for safe termination backup
                    appDelegate.morphEngine = morphEngine
                    appDelegate.appSettings = appSettings
                    
                    // Wire dock window controller to morph engine
                    morphEngine.dockWindowController = dockWindowController
                    
                    // Backup dock on app launch (if safe)
                    // We need a slight delay to ensure modelContext is ready in ContentView
                    Task {
                        try? await Task.sleep(for: .seconds(0.5))
                        await morphEngine.syncDefaultProfile()
                        
                        // Initialize native dock if enabled
                        if dockWindowController.isNativeDockEnabled {
                            await MainActor.run {
                                dockWindowController.updateWithDefaultDock()
                                dockWindowController.createAndShowDock()
                            }
                        }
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
                .onChange(of: appSettings.delayDuration) { _, newValue in
                     morphEngine.morphDelay = newValue.id 
                }
        }
        .modelContainer(sharedModelContainer)
        .windowStyle(.automatic)
        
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

