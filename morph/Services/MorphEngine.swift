//
//  MorphEngine.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import Foundation
import SwiftData
import AppKit

// MARK: - Morph Engine
/// Orchestrates the Wi-Fi monitoring and Dock profile switching
@Observable
final class MorphEngine {
    
    // MARK: - Properties
    let wifiMonitor = WiFiMonitor()
    let dockManager = DockManager()
    let touchMonitor = TouchMonitor()
    var dockWindowController: DockWindowController?
    
    var isAutoMorphEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(isAutoMorphEnabled, forKey: "isAutoMorphEnabled")
        }
    }
    var currentProfileName: String?
    var statusMessage: String = "Ready"
    var isMorphing: Bool = false
    var morphHistory: [MorphHistoryEntry] = []
    var isOriginalState: Bool = true
    var morphDelay: TimeInterval = 0
    
    private var modelContext: ModelContext?
    private var currentMorphTask: Task<Void, Never>?
    
    // MARK: - Initialization
    init() {
        isAutoMorphEnabled = UserDefaults.standard.object(forKey: "isAutoMorphEnabled") as? Bool ?? true
        morphDelay = UserDefaults.standard.double(forKey: "app.delayDuration")
        
        // Touch Monitor bindings
        touchMonitor.onSwipeLeft = { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                await self.restoreOriginalDock()
            }
        }
        
        touchMonitor.onSwipeRight = { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                self.activateNextProfile()
            }
        }
        
        wifiMonitor.onNetworkChanged = { [weak self] newSSID in
            guard let self else { return }
            print("🦎 [Morph] Network changed to: \(newSSID) | Delay: \(self.morphDelay)s")
            guard self.isAutoMorphEnabled, self.modelContext != nil else { return }
            
            // Cancel previous pending task (debounce)
            self.currentMorphTask?.cancel()
            
            self.currentMorphTask = Task { @MainActor in
                // Wait for delay if configured
                if self.morphDelay > 0 {
                    self.statusMessage = "Waiting \(Int(self.morphDelay))s stability..."
                    try? await Task.sleep(for: .seconds(self.morphDelay))
                }
                
                guard !Task.isCancelled else {
                    print("🦎 [Morph] Task cancelled (network flap)")
                    return
                }
                
                await self.handleNetworkChange(to: newSSID)
            }
        }
    }
    
    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }
    
    // MARK: - Profile Matching
    
    /// Find the profile that matches the given Wi-Fi network
    func findMatchingProfile(for ssid: String) -> DockProfile? {
        guard let context = modelContext else { return nil }
        
        let descriptor = FetchDescriptor<DockProfile>()
        guard let profiles = try? context.fetch(descriptor) else { return nil }
        
        // First, try exact match on Wi-Fi network names
        if let match = profiles.first(where: { $0.wifiNetworkNames.contains(ssid) }) {
            return match
        }
        
        // Then try café/public profile as fallback (empty wifiNetworkNames = catch-all)
        if let catchAll = profiles.first(where: { $0.wifiNetworkNames.isEmpty && $0.environment == .cafe }) {
            return catchAll
        }
        
        return nil
    }
    
    /// Handle network change event
    @MainActor
    func handleNetworkChange(to ssid: String) async {
        guard !isMorphing else { return }
        
        statusMessage = "Detected: \(ssid)"
        
        if let profile = findMatchingProfile(for: ssid) {
            await applyProfile(profile)
        } else {
            statusMessage = "Connected to \(ssid) — No matching profile"
        }
    }
    
    /// Manually apply a specific profile
    @MainActor
    func applyProfile(_ profile: DockProfile) async {
        isMorphing = true
        statusMessage = "Morphing to \(profile.name)..."
        
        // Deactivate all profiles
        if let context = modelContext {
            let descriptor = FetchDescriptor<DockProfile>()
            if let allProfiles = try? context.fetch(descriptor) {
                for p in allProfiles {
                    p.isActive = false
                }
            }
        }
        
        // Immediately mark new profile as active to update UI
        profile.isActive = true
        currentProfileName = profile.name
        isOriginalState = false
        
        do {
            try await dockManager.applyProfile(profile)
            statusMessage = "\(profile.name) active!"
            
            // Update native dock overlay if enabled
            dockWindowController?.updateFromProfile(profile)
            
            // Add to history
            morphHistory.insert(MorphHistoryEntry(
                profileName: profile.name,
                networkName: wifiMonitor.currentSSID,
                timestamp: Date()
            ), at: 0)
            
            // Keep only last 20 entries
            if morphHistory.count > 20 {
                morphHistory = Array(morphHistory.prefix(20))
            }
            
            try? modelContext?.save()
            
        } catch {
            statusMessage = "Error: \(error.localizedDescription)"
            // Revert active state on error? For now, keep it simple.
        }

        
        isMorphing = false
    }
    
    /// Activate the next available profile (Cycle through profiles)
    @MainActor
    func activateNextProfile() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<DockProfile>()
        guard let profiles = try? context.fetch(descriptor), !profiles.isEmpty else { return }
        
        if let currentIndex = profiles.firstIndex(where: { $0.isActive }) {
            let nextIndex = (currentIndex + 1) % profiles.count
            Task {
                await self.applyProfile(profiles[nextIndex])
            }
        } else {
            Task {
                await self.applyProfile(profiles[0])
            }
        }
    }
    
    /// Restore Dock to its original state (before any morph)
    @MainActor
    func restoreOriginalDock() async {
        guard !isMorphing else { return }
        
        isMorphing = true
        statusMessage = "Restoring original Dock..."
        
        // Deactivate all profiles
        if let context = modelContext {
            let descriptor = FetchDescriptor<DockProfile>()
            if let allProfiles = try? context.fetch(descriptor) {
                for p in allProfiles {
                    p.isActive = false
                }
            }
            try? context.save()
        }
        
        do {
            try await dockManager.restoreOriginalDock()
            currentProfileName = nil
            isOriginalState = true
            statusMessage = "Original Dock restored!"
            
            // Restore native dock to default
            dockWindowController?.updateWithDefaultDock()
            
            // Add to history
            morphHistory.insert(MorphHistoryEntry(
                profileName: "Original Dock",
                networkName: wifiMonitor.currentSSID,
                timestamp: Date()
            ), at: 0)
            
            if morphHistory.count > 20 {
                morphHistory = Array(morphHistory.prefix(20))
            }
        } catch {
            statusMessage = "Restore failed: \(error.localizedDescription)"
        }
        
        isMorphing = false
    }
    
    // MARK: - Default Profile Management
    
    /// Sync the current dock state to the original backup (only if NO custom profile is active)
    /// - Parameter forceReload: If true, restarts Dock to force-flush pending changes to disk before backup
    @MainActor
    func syncDefaultProfile(forceReload: Bool = false) async {
        guard let context = modelContext else { return }
        
        isMorphing = true
        defer { isMorphing = false }
        
        // 1. Check if any custom profile is active
        let descriptor = FetchDescriptor<DockProfile>()
        guard let profiles = try? context.fetch(descriptor) else { return }
        
        let isAnyProfileActive = profiles.contains { $0.isActive }
        
        // 2. Only sync if NO custom profile is active
        if !isAnyProfileActive {
            if forceReload {
                print("🦎 [Sync] Forcing Dock restart to flush changes...")
                statusMessage = "Saving changes..."
                dockManager.restartDock(force: false)
                // Wait for Dock to relaunch and flush to disk (crucial step!)
                try? await Task.sleep(for: .seconds(2.5))
            }
            
            print("🦎 [Sync] Backing up current dock as Default.")
            dockManager.saveOriginalBackup()
            statusMessage = "Default profile updated"
            
            // Force UI update for timestamp
            dockManager.lastBackupDate = Date()
            isOriginalState = true
        } else {
            print("⚠️ [Sync] Cannot sync default profile because a custom profile is active.")
            statusMessage = "Cannot sync while custom profile is active"
        }
    }
    
    /// Create default profiles if none exist
    func createDefaultProfilesIfNeeded() {
        // Disabled: User requested no default profiles on launch
        // guard let context = modelContext else { return }
        // 
        // let descriptor = FetchDescriptor<DockProfile>()
        // guard let existing = try? context.fetch(descriptor), existing.isEmpty else { return }
        // 
        // let officeProfile = DockProfile.officePreset()
        // let homeProfile = DockProfile.homePreset()
        // let cafeProfile = DockProfile.cafePreset()
        // 
        // context.insert(officeProfile)
        // context.insert(homeProfile)
        // context.insert(cafeProfile)
        // 
        // try? context.save()
    }
    
    /// Synchronous restore for app termination
    func syncRestoreOriginalDock() {
        dockManager.restoreOriginalDockSync()
        isOriginalState = true
    }
}

// MARK: - Morph History Entry
struct MorphHistoryEntry: Identifiable {
    let id = UUID()
    let profileName: String
    let networkName: String
    let timestamp: Date
}

// MARK: - Touch Monitor
final class TouchMonitor {
    var onSwipeLeft: (() -> Void)?
    var onSwipeRight: (() -> Void)?
    
    private var globalMonitor: Any?
    private var localMonitor: Any?
    
    init() {
        startMonitoring()
    }
    
    func startMonitoring() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        let accessEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)
        
        if accessEnabled {
            globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .swipe) { [weak self] event in
                self?.handleSwipe(event)
            }
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: .swipe) { [weak self] event in
                self?.handleSwipe(event)
                return event
            }
            print("🦎 [TouchMonitor] Started NSEvent swipe monitoring.")
        } else {
            print("⚠️ [TouchMonitor] Accessibility permissions missing! Global gestures won't work.")
        }
    }
    
    func stopMonitoring() {
        if let gm = globalMonitor {
            NSEvent.removeMonitor(gm)
            globalMonitor = nil
        }
        if let lm = localMonitor {
            NSEvent.removeMonitor(lm)
            localMonitor = nil
        }
        print("🦎 [TouchMonitor] Stopped monitoring.")
    }
    
    private func handleSwipe(_ event: NSEvent) {
        if event.deltaX == 1.0 {
            print("🦎 [TouchMonitor] Detected Swipe Right")
            onSwipeRight?()
        } else if event.deltaX == -1.0 {
            print("🦎 [TouchMonitor] Detected Swipe Left")
            onSwipeLeft?()
        }
    }
    
    deinit {
        stopMonitoring()
    }
}
