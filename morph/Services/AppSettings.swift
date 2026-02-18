//
//  AppSettings.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import Foundation
import ServiceManagement
import AppKit

// MARK: - App Settings
/// Manages application-level settings such as Dock visibility,
/// Menu Bar visibility, and Launch at Login.
@Observable
final class AppSettings {
    
    // MARK: - Keys
    private enum Keys {
        static let showInDock = "app.showInDock"
        static let showInMenuBar = "app.showInMenuBar"
        static let launchAtLogin = "app.launchAtLogin"
        static let quitBehavior = "app.quitBehavior"
    }
    
    // MARK: - Enums
    enum QuitBehavior: String, CaseIterable, Identifiable {
        case restoreDefault = "Restore Default Profile"
        case keepSelected = "Keep Selected Profile"
        
        var id: String { rawValue }
    }
    
    // MARK: - Properties
    
    /// Whether the app icon is visible in the Dock
    var showInDock: Bool {
        didSet {
            UserDefaults.standard.set(showInDock, forKey: Keys.showInDock)
            applyDockVisibility()
        }
    }
    
    /// Whether the app shows in the Menu Bar
    var showInMenuBar: Bool {
        didSet {
            UserDefaults.standard.set(showInMenuBar, forKey: Keys.showInMenuBar)
        }
    }
    
    /// Whether the app launches automatically at login
    var launchAtLogin: Bool {
        didSet {
            UserDefaults.standard.set(launchAtLogin, forKey: Keys.launchAtLogin)
            applyLaunchAtLogin()
        }
    }

    
    /// Behavior when the app quits
    var quitBehavior: QuitBehavior {
        didSet {
            UserDefaults.standard.set(quitBehavior.rawValue, forKey: Keys.quitBehavior)
        }
    }
    
    // MARK: - Initialization
    init() {
        // Register defaults
        let defaults: [String: Any] = [
            Keys.showInDock: true,
            Keys.showInMenuBar: true,
            Keys.launchAtLogin: false
        ]
        UserDefaults.standard.register(defaults: defaults)
        
        // Load saved values
        self.showInDock = UserDefaults.standard.bool(forKey: Keys.showInDock)
        self.showInMenuBar = UserDefaults.standard.bool(forKey: Keys.showInMenuBar)
        self.launchAtLogin = UserDefaults.standard.bool(forKey: Keys.launchAtLogin)
        self.quitBehavior = QuitBehavior(rawValue: UserDefaults.standard.string(forKey: Keys.quitBehavior) ?? "") ?? .restoreDefault
    }
    
    // MARK: - Apply Settings
    
    /// Apply Dock visibility setting
    func applyDockVisibility() {
        if showInDock {
            NSApp.setActivationPolicy(.regular)
        } else {
            NSApp.setActivationPolicy(.accessory)
        }
    }
    
    /// Apply Launch at Login setting using ServiceManagement
    private func applyLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("🦎 [Settings] Failed to update launch at login: \(error)")
        }
    }
    
    /// Apply all settings on app launch
    func applyAllSettings() {
        applyDockVisibility()
    }
}
