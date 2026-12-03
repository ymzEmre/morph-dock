//
//  DockManager.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import Foundation
import AppKit

// MARK: - Dock Manager
/// Manages macOS Dock configuration by editing com.apple.dock plist
@Observable
final class DockManager {
    
    // MARK: - Properties
    var isApplying: Bool = false
    var lastAppliedProfile: String?

    var morphCount: Int = 0
    var hasOriginalBackup: Bool = false
    var lastBackupDate: Date?
    
    private let dockPlistPath: String
    private let backupFileURL: URL
    
    private var dockPlistMonitor: DispatchSourceFileSystemObject?
    
    // MARK: - Initialization
    init() {
        let homeDir = FileManager.default.homeDirectoryForCurrentUser.path
        dockPlistPath = "\(homeDir)/Library/Preferences/com.apple.dock.plist"
        
        // Store backup in Application Support
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let morphDir = appSupport.appendingPathComponent("Morph", isDirectory: true)
        try? FileManager.default.createDirectory(at: morphDir, withIntermediateDirectories: true)
        backupFileURL = morphDir.appendingPathComponent("original_dock_backup.plist")
        
        // Check if backup already exists
        hasOriginalBackup = FileManager.default.fileExists(atPath: backupFileURL.path)
        
        // Load last backup date from file modification date
        if hasOriginalBackup,
           let attrs = try? FileManager.default.attributesOfItem(atPath: backupFileURL.path),
           let modDate = attrs[.modificationDate] as? Date {
            lastBackupDate = modDate
        }
    }
    
    // MARK: - Dock Manipulation
    
    /// Apply a Dock profile - replaces persistent apps in Dock
    func applyProfile(_ profile: DockProfile) async throws {
        isApplying = true
        defer { isApplying = false }
        
        // Auto-backup original Dock before first morph
        if !hasOriginalBackup {
            saveOriginalBackup()
        }
        
        // Build the new persistent-apps array
        let dockApps = profile.apps.compactMap { app -> [String: Any]? in
            // Verify the app actually exists on disk
            let appPath = app.path
            guard FileManager.default.fileExists(atPath: appPath) else {
                return nil
            }
            
            return createDockEntry(for: app)
        }
        
        // Read current dock plist
        guard var dockPlist = readDockPlist() else {
            throw DockError.cannotReadPlist
        }
        
        // Replace the persistent-apps array
        dockPlist["persistent-apps"] = dockApps
        
        // Write back the modified plist
        try writeDockPlist(dockPlist)
        
        // Restart the Dock
        restartDock()
        
        // Update state
        lastAppliedProfile = profile.name

        morphCount += 1
        
        // Small delay for the dock animation
        try await Task.sleep(for: .seconds(1))
    }
    
    /// Creates a dock entry dictionary for an app
    private func createDockEntry(for app: DockAppEntry) -> [String: Any] {
        let tileData: [String: Any] = [
            "file-data": [
                "_CFURLString": app.path,
                "_CFURLStringType": 0
            ] as [String: Any],
            "file-label": app.name,
            "file-type": 169
        ]
        
        return [
            "GUID": UInt64.random(in: 1000000000...9999999999),
            "tile-data": tileData,
            "tile-type": "file-tile"
        ]
    }
    
    /// Read the current Dock plist
    private func readDockPlist() -> [String: Any]? {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("morph_dock_export_\(UUID().uuidString).plist")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = ["export", "com.apple.dock", tempURL.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            
            let data = try Data(contentsOf: tempURL)
            guard let plist = try PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves, format: nil) as? [String: Any] else {
                return nil
            }
            
            return plist
        } catch {
            print("Error reading dock plist: \(error)")
            return nil
        }
    }
    
    /// Write the modified Dock plist
    private func writeDockPlist(_ plist: [String: Any]) throws {
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("morph_dock_import_\(UUID().uuidString).plist")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        
        try data.write(to: tempURL, options: .atomic)
        
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = ["import", "com.apple.dock", tempURL.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        
        try process.run()
        process.waitUntilExit()
        
        guard process.terminationStatus == 0 else {
            throw DockError.cannotWritePlist
        }
    }
    
    /// Restart the Dock to apply changes or flush state
    func restartDock(force: Bool = true) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        if force {
            process.arguments = ["-KILL", "Dock"]
        } else {
            process.arguments = ["Dock"]
        }
        process.standardError = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            print("Error restarting dock: \(error)")
        }
    }
    
    /// Backup current Dock configuration
    func backupCurrentDock() -> Data? {
        guard let plist = readDockPlist() else { return nil }
        return try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    }
    
    /// Save the current Dock state to disk
    func saveOriginalBackup() {
        guard let data = backupCurrentDock() else {
            print("🦎 [Backup] Failed to read current dock state")
            return
        }
        do {
            try data.write(to: backupFileURL, options: .atomic)
            hasOriginalBackup = true
            lastBackupDate = Date()
            print("✅ Dock backup saved to \(backupFileURL.path)")
        } catch {
            print("❌ Failed to save Dock backup: \(error)")
        }
    }
    
    /// Backup dock state — called on app launch and termination
    func backupDockOnLifecycle() {
        saveOriginalBackup()
    }
    
    /// Restore Dock to its original state (before any morph was applied)
    func restoreOriginalDock() async throws {
        isApplying = true
        defer { isApplying = false }
        
        guard hasOriginalBackup else {
            throw DockError.noOriginalBackup
        }
        
        let data = try Data(contentsOf: backupFileURL)
        guard let plist = try PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves, format: nil) as? [String: Any] else {
            throw DockError.invalidBackup
        }
        
        try writeDockPlist(plist)
        restartDock()
        
        lastAppliedProfile = nil
        
        try await Task.sleep(for: .seconds(1))
    }
    
    /// Synchronous restore for app termination
    func restoreOriginalDockSync() {
        guard hasOriginalBackup else { return }
        
        do {
            let data = try Data(contentsOf: backupFileURL)
            if let plist = try PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves, format: nil) as? [String: Any] {
                try writeDockPlist(plist)
                restartDock()
            }
        } catch {
            print("❌ [DockManager] Failed to sync-restore dock: \(error)")
        }
    }
    
    /// Delete the original backup (e.g. user wants to set current state as new "original")
    func resetOriginalBackup() {
        try? FileManager.default.removeItem(at: backupFileURL)
        hasOriginalBackup = false
    }
    
    /// Restore Dock from arbitrary backup data
    func restoreFromBackup(_ backupData: Data) throws {
        guard let plist = try PropertyListSerialization.propertyList(from: backupData, options: .mutableContainersAndLeaves, format: nil) as? [String: Any] else {
            throw DockError.invalidBackup
        }
        
        try writeDockPlist(plist)
        restartDock()
    }
    
    /// Get list of currently installed applications
    func getInstalledApps() -> [DockAppEntry] {
        let fileManager = FileManager.default
        var apps: [DockAppEntry] = []
        
        let searchPaths = [
            "/Applications",
            "/Applications/Utilities",
            "/System/Applications",
            "/System/Applications/Utilities"
        ]
        
        for searchPath in searchPaths {
            guard let contents = try? fileManager.contentsOfDirectory(atPath: searchPath) else { continue }
            
            for item in contents where item.hasSuffix(".app") {
                let fullPath = "\(searchPath)/\(item)"
                let appName = item.replacingOccurrences(of: ".app", with: "")
                
                // Try to get the bundle identifier
                if let bundle = Bundle(path: fullPath),
                   let bundleID = bundle.bundleIdentifier {
                    apps.append(DockAppEntry(
                        name: appName,
                        bundleIdentifier: bundleID,
                        path: fullPath
                    ))
                }
            }
        }
        
        return apps.sorted { $0.name < $1.name }
    }
    
    /// Get the currently persisted apps in the Dock (bundle identifiers)
    func getCurrentPersistentApps() -> [String] {
        guard let plist = readDockPlist(),
              let persistentApps = plist["persistent-apps"] as? [[String: Any]] else {
            return []
        }
        
        var bundleIDs: [String] = []
        
        for appDict in persistentApps {
            if let tileData = appDict["tile-data"] as? [String: Any],
               let bundleID = tileData["bundle-identifier"] as? String {
                bundleIDs.append(bundleID)
            }
        }
        
        return bundleIDs
    }
    
    /// Start monitoring the Dock plist for changes
    func startMonitoringDock(onChange: @escaping () -> Void) {
        let fileURL = URL(fileURLWithPath: dockPlistPath)
        let descriptor = open(fileURL.path, O_EVTONLY)
        
        guard descriptor != -1 else { return }
        
        // Monitor for writes/replacements
        let monitor = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .delete, .rename, .extend, .attrib],
            queue: DispatchQueue.main
        )
        
        monitor.setEventHandler { [weak self] in
            // Add slight debounce
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                print("🦎 [Dock Monitor] Dock plist changed!")
                onChange()
            }
            
            // If file was deleted/renamed (atomic save), we might need to restart monitor?
            // Usually not needed for simple plist edits unless inode changes.
        }
        
        monitor.setCancelHandler {
            close(descriptor)
        }
        
        monitor.resume()
        dockPlistMonitor = monitor
        print("🦎 [Dock Monitor] Started monitoring \(dockPlistPath)")
    }
    
    /// Stop monitoring
    func stopMonitoringDock() {
        dockPlistMonitor?.cancel()
        dockPlistMonitor = nil
        print("🦎 [Dock Monitor] Stopped")
    }
}

// MARK: - Dock Errors
enum DockError: Error, LocalizedError {
    case cannotReadPlist
    case cannotWritePlist
    case invalidBackup
    case noOriginalBackup
    case appNotFound(String)
    
    var errorDescription: String? {
        switch self {
        case .cannotReadPlist: return "Cannot read Dock preferences"
        case .cannotWritePlist: return "Cannot write Dock preferences"
        case .invalidBackup: return "Invalid backup data"
        case .noOriginalBackup: return "No original Dock backup found"
        case .appNotFound(let name): return "App not found: \(name)"
        }
    }
}
