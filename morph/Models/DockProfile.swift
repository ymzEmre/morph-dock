//
//  DockProfile.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - Network Environment Type
enum NetworkEnvironment: String, Codable, CaseIterable, Identifiable {
    case office = "Office"
    case home = "Home"
    case cafe = "Cafe"
    case custom = "Custom"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .office: return "building.2.fill"
        case .home: return "house.fill"
        case .cafe: return "cup.and.saucer.fill"
        case .custom: return "slider.horizontal.3"
        }
    }
    
    var gradient: [String] {
        switch self {
        case .office: return ["#4A90D9", "#357ABD"]
        case .home: return ["#E8834A", "#D4732A"]
        case .cafe: return ["#7BC67E", "#5BA85E"]
        case .custom: return ["#9B59B6", "#8E44AD"]
        }
    }
}

// MARK: - Dock App Entry
struct DockAppEntry: Codable, Identifiable, Hashable, Equatable {
    var id: String { bundleIdentifier }
    let name: String
    let bundleIdentifier: String
    let path: String
    
    static func == (lhs: DockAppEntry, rhs: DockAppEntry) -> Bool {
        lhs.bundleIdentifier == rhs.bundleIdentifier
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(bundleIdentifier)
    }
}

// MARK: - Dock Profile Model
@Model
final class DockProfile {
    var name: String
    var environmentRaw: String
    var tintColorHex: String = "AF52DE" // Default Purple
    var wifiNetworkNames: [String]
    var appsData: Data?
    var isActive: Bool
    var createdAt: Date
    var updatedAt: Date
    var lastSyncedAt: Date? = nil
    
    var environment: NetworkEnvironment {
        get { NetworkEnvironment(rawValue: environmentRaw) ?? .custom }
        set { environmentRaw = newValue.rawValue }
    }
    
    @Transient
    var tintColor: Color {
        get { Color(hex: tintColorHex) }
        set { tintColorHex = newValue.toHex() ?? "AF52DE" }
    }
    
    var apps: [DockAppEntry] {
        get {
            guard let data = appsData else { return [] }
            return (try? JSONDecoder().decode([DockAppEntry].self, from: data)) ?? []
        }
        set {
            appsData = try? JSONEncoder().encode(newValue)
        }
    }
    
    init(name: String, environment: NetworkEnvironment, tintColorHex: String? = nil, wifiNetworkNames: [String], apps: [DockAppEntry]) {
        self.name = name
        self.environmentRaw = environment.rawValue
        
        // Auto-assign default color based on environment if not provided
        if let hex = tintColorHex {
            self.tintColorHex = hex
        } else {
             switch environment {
             case .office: self.tintColorHex = "4A90D9" // Blue
             case .home: self.tintColorHex = "E8834A" // Orange
             case .cafe: self.tintColorHex = "7BC67E" // Green
             case .custom: self.tintColorHex = "AF52DE" // Purple
             }
        }
        
        self.wifiNetworkNames = wifiNetworkNames
        self.appsData = try? JSONEncoder().encode(apps)
        self.isActive = false
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

// MARK: - Preset Apps
extension DockAppEntry {
    // Office Apps
    static let slack = DockAppEntry(name: "Slack", bundleIdentifier: "com.tinyspeck.slackmacgap", path: "/Applications/Slack.app")
    static let zoom = DockAppEntry(name: "Zoom", bundleIdentifier: "us.zoom.xos", path: "/Applications/Zoom.app")
    static let excel = DockAppEntry(name: "Microsoft Excel", bundleIdentifier: "com.microsoft.Excel", path: "/Applications/Microsoft Excel.app")
    static let mail = DockAppEntry(name: "Mail", bundleIdentifier: "com.apple.mail", path: "/Applications/Mail.app")
    static let calendar = DockAppEntry(name: "Calendar", bundleIdentifier: "com.apple.iCal", path: "/Applications/Calendar.app")
    static let teams = DockAppEntry(name: "Microsoft Teams", bundleIdentifier: "com.microsoft.teams2", path: "/Applications/Microsoft Teams.app")
    static let xcode = DockAppEntry(name: "Xcode", bundleIdentifier: "com.apple.dt.Xcode", path: "/Applications/Xcode.app")
    static let terminal = DockAppEntry(name: "Terminal", bundleIdentifier: "com.apple.Terminal", path: "/Applications/Utilities/Terminal.app")
    static let vscode = DockAppEntry(name: "Visual Studio Code", bundleIdentifier: "com.microsoft.VSCode", path: "/Applications/Visual Studio Code.app")
    
    // Home Apps
    static let spotify = DockAppEntry(name: "Spotify", bundleIdentifier: "com.spotify.client", path: "/Applications/Spotify.app")
    static let appleTV = DockAppEntry(name: "Apple TV", bundleIdentifier: "com.apple.TV", path: "/Applications/TV.app")
    static let steam = DockAppEntry(name: "Steam", bundleIdentifier: "com.valvesoftware.steam", path: "/Applications/Steam.app")
    static let discord = DockAppEntry(name: "Discord", bundleIdentifier: "com.hnc.Discord", path: "/Applications/Discord.app")
    static let safari = DockAppEntry(name: "Safari", bundleIdentifier: "com.apple.Safari", path: "/Applications/Safari.app")
    static let photos = DockAppEntry(name: "Photos", bundleIdentifier: "com.apple.Photos", path: "/Applications/Photos.app")
    static let music = DockAppEntry(name: "Music", bundleIdentifier: "com.apple.Music", path: "/Applications/Music.app")
    static let messages = DockAppEntry(name: "Messages", bundleIdentifier: "com.apple.MobileSMS", path: "/Applications/Messages.app")
    
    // Cafe / Minimal Apps
    static let notes = DockAppEntry(name: "Notes", bundleIdentifier: "com.apple.Notes", path: "/Applications/Notes.app")
    static let finder = DockAppEntry(name: "Finder", bundleIdentifier: "com.apple.finder", path: "/System/Library/CoreServices/Finder.app")
    
    // System Apps (always available)
    static let systemPreferences = DockAppEntry(name: "System Settings", bundleIdentifier: "com.apple.systempreferences", path: "/Applications/System Settings.app")
}

// MARK: - Preset Profiles
extension DockProfile {
    static func officePreset(wifiNames: [String] = ["Office-WiFi"]) -> DockProfile {
        DockProfile(
            name: "Office Mode",
            environment: .office,
            wifiNetworkNames: wifiNames,
            apps: [.slack, .zoom, .excel, .mail, .calendar, .xcode, .vscode, .terminal]
        )
    }
    
    static func homePreset(wifiNames: [String] = ["Home-WiFi"]) -> DockProfile {
        DockProfile(
            name: "Home Mode",
            environment: .home,
            wifiNetworkNames: wifiNames,
            apps: [.spotify, .appleTV, .steam, .discord, .safari, .photos, .music, .messages]
        )
    }
    
    static func cafePreset(wifiNames: [String] = []) -> DockProfile {
        DockProfile(
            name: "Café Mode",
            environment: .cafe,
            wifiNetworkNames: wifiNames,
            apps: [.safari, .notes, .finder]
        )
    }
    }


// MARK: - Color Extension for Hex
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
    
    func toHex() -> String? {
        let uic = NSColor(self)
        guard let components = uic.cgColor.components, components.count >= 3 else {
            return nil
        }
        let r = Float(components[0])
        let g = Float(components[1])
        let b = Float(components[2])
        var a = Float(1.0)
        
        if components.count >= 4 {
            a = Float(components[3])
        }
        
        if a != 1.0 {
            return String(format: "%02lX%02lX%02lX%02lX", lroundf(r * 255), lroundf(g * 255), lroundf(b * 255), lroundf(a * 255))
        } else {
            return String(format: "%02lX%02lX%02lX", lroundf(r * 255), lroundf(g * 255), lroundf(b * 255))
        }
    }
}
