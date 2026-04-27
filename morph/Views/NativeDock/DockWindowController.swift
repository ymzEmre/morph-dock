//
//  DockWindowController.swift
//  morph
//
//  Created by ymzEmre on 27.04.2026.
//

import AppKit
import SwiftUI

// MARK: - Dock Panel (non-activating, always-on-top)
final class DockPanel: NSPanel {
    
    // Must be true for SwiftUI taps, context menus, and gestures to work
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    
    override func animationResizeTime(_ newFrame: NSRect) -> TimeInterval {
        return 0.15
    }
}

// MARK: - Dock Window Controller
@Observable
final class DockWindowController {
    
    // MARK: - Properties
    private var panel: DockPanel?
    private var edgeTrackingMonitor: Any?
    private var mouseMovedMonitor: Any?
    
    var isVisible: Bool = false
    var isAutoHideEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(isAutoHideEnabled, forKey: "dock.autoHide")
            if isAutoHideEnabled {
                hideDock()
                startEdgeTracking()
            } else {
                stopEdgeTracking()
                showDock()
            }
        }
    }
    
    var iconSize: CGFloat = 48 {
        didSet {
            UserDefaults.standard.set(iconSize, forKey: "dock.iconSize")
            updateDockFrame()
        }
    }
    
    var magnificationEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(magnificationEnabled, forKey: "dock.magnification")
        }
    }
    
    var magnificationSize: CGFloat = 72 {
        didSet {
            UserDefaults.standard.set(magnificationSize, forKey: "dock.magnificationSize")
        }
    }
    
    var isNativeDockEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(isNativeDockEnabled, forKey: "dock.nativeEnabled")
            if isNativeDockEnabled {
                createAndShowDock()
            } else {
                destroyDock()
            }
        }
    }
    
    // Items to display
    var dockItems: [DockItem] = [] {
        didSet {
            updateDockFrame()
        }
    }
    
    // MARK: - Initialization
    init() {
        self.isAutoHideEnabled = UserDefaults.standard.bool(forKey: "dock.autoHide")
        self.iconSize = UserDefaults.standard.object(forKey: "dock.iconSize") as? CGFloat ?? 48
        self.magnificationEnabled = UserDefaults.standard.object(forKey: "dock.magnification") as? Bool ?? true
        self.magnificationSize = UserDefaults.standard.object(forKey: "dock.magnificationSize") as? CGFloat ?? 72
        self.isNativeDockEnabled = UserDefaults.standard.bool(forKey: "dock.nativeEnabled")
    }
    
    // MARK: - Create Dock Window
    func createAndShowDock() {
        guard panel == nil else {
            showDock()
            return
        }
        
        guard let screen = NSScreen.main else { return }
        
        // Use full screen width so the dock content can center itself naturally
        let dockHeight: CGFloat = magnificationSize + 40
        let frame = NSRect(x: 0, y: 0, width: screen.frame.width, height: dockHeight)
        
        let panel = DockPanel(
            contentRect: frame,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false  // SwiftUI handles the shadow
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.acceptsMouseMovedEvents = true
        panel.ignoresMouseEvents = false
        
        let hostingView = NSHostingView(
            rootView: NativeDockView(controller: self)
        )
        hostingView.frame = panel.contentView?.bounds ?? frame
        hostingView.autoresizingMask = [.width, .height]
        
        panel.contentView = hostingView
        
        self.panel = panel
        
        if !isAutoHideEnabled {
            showDock()
        } else {
            startEdgeTracking()
        }
    }
    
    // MARK: - Show / Hide
    func showDock() {
        guard let panel, let screen = NSScreen.main else { return }
        
        let dockHeight: CGFloat = magnificationSize + 40
        let targetFrame = NSRect(x: 0, y: 0, width: screen.frame.width, height: dockHeight)
        
        if !panel.isVisible {
            let hiddenFrame = NSRect(x: 0, y: -dockHeight, width: screen.frame.width, height: dockHeight)
            panel.setFrame(hiddenFrame, display: false)
            panel.orderFrontRegardless()
        }
        
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.3
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(targetFrame, display: true)
            panel.animator().alphaValue = 1.0
        }
        
        isVisible = true
    }
    
    func hideDock() {
        guard let panel, let screen = NSScreen.main else { return }
        
        let dockHeight: CGFloat = magnificationSize + 40
        let hiddenFrame = NSRect(x: 0, y: -dockHeight, width: screen.frame.width, height: dockHeight)
        
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.3
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(hiddenFrame, display: true)
            panel.animator().alphaValue = 0.0
        }) {
            panel.orderOut(nil)
        }
        
        isVisible = false
    }
    
    func destroyDock() {
        stopEdgeTracking()
        panel?.orderOut(nil)
        panel = nil
        isVisible = false
    }
    
    // MARK: - Frame Updates
    func updateDockFrame() {
        guard let panel, let screen = NSScreen.main else { return }
        
        let dockHeight: CGFloat = magnificationSize + 40
        let yOrigin: CGFloat = isVisible ? 0 : -dockHeight
        
        let frame = NSRect(x: 0, y: yOrigin, width: screen.frame.width, height: dockHeight)
        panel.setFrame(frame, display: true, animate: true)
    }
    
    // MARK: - Edge Tracking (Auto-Hide)
    private func startEdgeTracking() {
        stopEdgeTracking()
        
        edgeTrackingMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            guard let self, self.isAutoHideEnabled else { return }
            
            let mouseLocation = NSEvent.mouseLocation
            guard NSScreen.main != nil else { return }
            
            // Show dock when mouse is near the bottom edge
            if mouseLocation.y <= 2 {
                if !self.isVisible {
                    DispatchQueue.main.async {
                        self.showDock()
                    }
                }
            }
            // Hide when mouse moves far from dock
            else if mouseLocation.y > (self.iconSize + 40) {
                if self.isVisible {
                    DispatchQueue.main.async {
                        self.hideDock()
                    }
                }
            }
        }
    }
    
    private func stopEdgeTracking() {
        if let monitor = edgeTrackingMonitor {
            NSEvent.removeMonitor(monitor)
            edgeTrackingMonitor = nil
        }
    }
    
    // MARK: - App Launching
    func launchApp(_ item: DockItem) {
        if item.id == "com.apple.finder" {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"))
            return
        }
        
        guard let url = item.appURL else { return }
        
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        
        NSWorkspace.shared.openApplication(at: url, configuration: config) { app, error in
            if let error {
                print("🦎 [Dock] Failed to launch \(item.name): \(error)")
                // Fallback for sandboxed apps
                DispatchQueue.main.async {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
    
    // MARK: - Reordering
    func moveItem(from source: IndexSet, to destination: Int) {
        dockItems.move(fromOffsets: source, toOffset: destination)
    }
    
    // MARK: - Update from Profile
    func updateFromProfile(_ profile: DockProfile?) {
        var items: [DockItem] = []
        
        if let profile {
            for app in profile.apps {
                items.append(DockItem(
                    id: app.bundleIdentifier,
                    name: app.name,
                    bundleIdentifier: app.bundleIdentifier,
                    path: app.path,
                    isSeparator: false
                ))
            }
        } else {
            let runningApps = NSWorkspace.shared.runningApplications.filter {
                $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier
            }
            
            for app in runningApps {
                items.append(DockItem(
                    id: app.bundleIdentifier ?? UUID().uuidString,
                    name: app.localizedName ?? "Unknown",
                    bundleIdentifier: app.bundleIdentifier ?? "",
                    path: app.bundleURL?.path ?? "",
                    isSeparator: false
                ))
            }
        }
        
        // Add separator before right-side items
        items.append(DockItem.separator)
        
        // Add Finder
        items.append(DockItem(
            id: "com.apple.finder",
            name: "Finder",
            bundleIdentifier: "com.apple.finder",
            path: "/System/Library/CoreServices/Finder.app",
            isSeparator: false
        ))
        
        // Add Trash
        items.append(DockItem(
            id: "com.apple.trash",
            name: "Trash",
            bundleIdentifier: "",
            path: "",
            isSeparator: false,
            isTrash: true
        ))
        
        self.dockItems = items
    }
    
    // MARK: - Update from Installed Apps (Default)
    func updateWithDefaultDock() {
        var items: [DockItem] = []
        
        let defaultBundleIDs: [(String, String, String)] = [
            ("com.apple.finder", "Finder", "/System/Library/CoreServices/Finder.app"),
            ("com.apple.launchpad.launcher", "Launchpad", "/System/Applications/Launchpad.app"),
            ("com.apple.Safari", "Safari", "/Applications/Safari.app"),
            ("com.apple.mail", "Mail", "/System/Applications/Mail.app"),
            ("com.apple.MobileSMS", "Messages", "/System/Applications/Messages.app"),
            ("com.apple.Maps", "Maps", "/System/Applications/Maps.app"),
            ("com.apple.Photos", "Photos", "/System/Applications/Photos.app"),
            ("com.apple.iCal", "Calendar", "/System/Applications/Calendar.app"),
            ("com.apple.Notes", "Notes", "/System/Applications/Notes.app"),
            ("com.apple.Music", "Music", "/System/Applications/Music.app"),
            ("com.apple.systempreferences", "System Settings", "/System/Applications/System Settings.app"),
        ]
        
        for (bundleID, name, path) in defaultBundleIDs {
            if FileManager.default.fileExists(atPath: path) {
                items.append(DockItem(
                    id: bundleID,
                    name: name,
                    bundleIdentifier: bundleID,
                    path: path,
                    isSeparator: false
                ))
            }
        }
        
        // Separator
        items.append(DockItem.separator)
        
        // Downloads folder
        items.append(DockItem(
            id: "downloads-folder",
            name: "Downloads",
            bundleIdentifier: "",
            path: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads").path,
            isSeparator: false,
            isFolder: true
        ))
        
        // Trash
        items.append(DockItem(
            id: "com.apple.trash",
            name: "Trash",
            bundleIdentifier: "",
            path: "",
            isSeparator: false,
            isTrash: true
        ))
        
        self.dockItems = items
    }
}

// MARK: - Dock Item Model
struct DockItem: Identifiable, Equatable {
    let id: String
    let name: String
    let bundleIdentifier: String
    let path: String
    let isSeparator: Bool
    var isTrash: Bool = false
    var isFolder: Bool = false
    
    var appURL: URL? {
        if !bundleIdentifier.isEmpty, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            return url
        }
        guard !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path)
    }
    
    static let separator = DockItem(
        id: "separator-\(UUID().uuidString)",
        name: "",
        bundleIdentifier: "",
        path: "",
        isSeparator: true
    )
}
