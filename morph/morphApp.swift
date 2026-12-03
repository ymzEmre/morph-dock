//
//  morphApp.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI
import SwiftData
import AppKit

// MARK: - AppKit Status Bar Controller (replaces SwiftUI MenuBarExtra to avoid macOS 26 / AppStorage loops)
@MainActor
final class StatusBarController: NSObject {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var morphEngine: MorphEngine?
    private var modelContainer: ModelContainer?
    private var openMainWindow: (() -> Void)?

    func configure(
        morphEngine: MorphEngine,
        modelContainer: ModelContainer,
        isVisible: Bool,
        openMainWindow: @escaping () -> Void
    ) {
        self.morphEngine = morphEngine
        self.modelContainer = modelContainer
        self.openMainWindow = openMainWindow
        setVisible(isVisible)
    }

    func setVisible(_ visible: Bool) {
        if visible {
            if statusItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
                if let button = item.button {
                    let image = NSImage(systemSymbolName: "sparkle", accessibilityDescription: "Morph Dock")
                    image?.isTemplate = true
                    button.image = image
                    button.target = self
                    button.action = #selector(togglePopover(_:))
                }
                statusItem = item
            } else {
                statusItem?.isVisible = true
            }
        } else {
            closePopover()
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }

        if let popover, popover.isShown {
            popover.performClose(sender)
            return
        }

        guard let morphEngine, let modelContainer else { return }

        let activePopover: NSPopover
        if let existing = popover {
            activePopover = existing
        } else {
            let newPopover = NSPopover()
            newPopover.behavior = .transient
            newPopover.animates = true
            let rootView = MenuBarView(
                morphEngine: morphEngine,
                onOpenMainWindow: { [weak self] in
                    self?.openMainWindow?()
                },
                onClose: { [weak self] in
                    self?.closePopover()
                }
            )
            .modelContainer(modelContainer)
            newPopover.contentViewController = NSHostingController(rootView: rootView)
            popover = newPopover
            activePopover = newPopover
        }

        activePopover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        activePopover.contentViewController?.view.window?.makeKey()
    }

    func closePopover() {
        if let popover, popover.isShown {
            popover.performClose(nil)
        }
    }
}

// MARK: - App Delegate for termination event
final class MorphAppDelegate: NSObject, NSApplicationDelegate {
    
    var morphEngine: MorphEngine?
    var appSettings: AppSettings?
    let statusBarController = StatusBarController()
    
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

private struct MainWindowRoot: View {
    let morphEngine: MorphEngine
    let appSettings: AppSettings
    let appDelegate: MorphAppDelegate
    let modelContainer: ModelContainer

    @Environment(\.openWindow) private var openWindow
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ContentView(morphEngine: morphEngine, appSettings: appSettings)
            .frame(minWidth: 820, minHeight: 490)
            .onAppear {
                appSettings.applyAllSettings()

                // Wire up delegate for safe termination backup
                appDelegate.morphEngine = morphEngine
                appDelegate.appSettings = appSettings

                // Configure AppKit status bar item
                appDelegate.statusBarController.configure(
                    morphEngine: morphEngine,
                    modelContainer: modelContainer,
                    isVisible: appSettings.showInMenuBar,
                    openMainWindow: {
                        NSApp.activate(ignoringOtherApps: true)
                        openWindow(id: "main")
                    }
                )

                // Backup dock on app launch (if safe)
                // Slight delay to ensure modelContext is ready in ContentView
                Task {
                    try? await Task.sleep(for: .seconds(0.5))
                    await morphEngine.syncDefaultProfile()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    // Refresh location permission & network state when returning to app
                    morphEngine.wifiMonitor.refreshAuthorizationAndNetwork()
                    // Check for backup update when app becomes active
                    Task {
                        await morphEngine.syncDefaultProfile()
                    }
                }
            }
            .onChange(of: appSettings.delayDuration) { _, newValue in
                morphEngine.morphDelay = newValue.id
            }
            .onChange(of: appSettings.showInMenuBar) { _, newValue in
                appDelegate.statusBarController.setVisible(newValue)
            }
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
        Window("Dock Morph", id: "main") {
            MainWindowRoot(
                morphEngine: morphEngine,
                appSettings: appSettings,
                appDelegate: appDelegate,
                modelContainer: sharedModelContainer
            )
        }
        .modelContainer(sharedModelContainer)
        .windowStyle(.automatic)
    }
}
