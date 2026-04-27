//
//  DockItemView.swift
//  morph
//
//  Created by ymzEmre on 27.04.2026.
//

import SwiftUI
import AppKit

// MARK: - Dock Item View
struct DockItemView: View {
    
    let item: DockItem
    let baseSize: CGFloat
    let magnifiedSize: CGFloat
    let isHovered: Bool
    let isRunning: Bool
    let isBouncing: Bool
    let scaleFactor: CGFloat
    let onTap: () -> Void
    let onHover: (Bool) -> Void
    
    @State private var bounceOffset: CGFloat = 0
    
    var body: some View {
        // Icon only — no tooltip, no indicator (handled by parent)
        iconView
            .offset(y: bounceOffset)
            .help(item.name)  // Native macOS tooltip
            .contentShape(Rectangle())
            .onHover { hovering in
                onHover(hovering)
            }
            .onTapGesture {
                onTap()
            }
            .contextMenu {
                contextMenuContent
            }
            .onChange(of: isBouncing) { _, bouncing in
                if bouncing {
                    startBounceAnimation()
                } else {
                    bounceOffset = 0
                }
            }
    }
    
    // MARK: - Icon View
    @ViewBuilder
    private var iconView: some View {
        if item.isTrash {
            Image(nsImage: trashIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else if item.isFolder {
            Image(nsImage: folderIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            Image(nsImage: appIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }
    
    // MARK: - Context Menu
    @ViewBuilder
    private var contextMenuContent: some View {
        if !item.isTrash && !item.isFolder {
            let isAppRunning = NSWorkspace.shared.runningApplications.contains {
                $0.bundleIdentifier == item.bundleIdentifier
            }
            
            Button("Open") {
                onTap()
            }
            
            Divider()
            
            Button("Show in Finder") {
                if let url = item.appURL {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            }
            
            if isAppRunning {
                Divider()
                
                Button("Quit") {
                    if let app = NSWorkspace.shared.runningApplications.first(where: {
                        $0.bundleIdentifier == item.bundleIdentifier
                    }) {
                        app.terminate() // Might fail in sandbox
                    }
                    
                    // Fallback
                    let script = NSAppleScript(source: "tell application id \"\(item.bundleIdentifier)\" to quit")
                    var error: NSDictionary?
                    script?.executeAndReturnError(&error)
                }
                
                Button("Force Quit") {
                    if let app = NSWorkspace.shared.runningApplications.first(where: {
                        $0.bundleIdentifier == item.bundleIdentifier
                    }) {
                        app.forceTerminate() // Might fail in sandbox
                    }
                    
                    // Fallback
                    let task = Process()
                    task.launchPath = "/usr/bin/killall"
                    task.arguments = ["-9", item.name]
                    try? task.run()
                }
            }
        } else if item.isTrash {
            Button("Open Trash") {
                onTap()
            }
            
            Button("Empty Trash") {
                let script = NSAppleScript(source: """
                    tell application "Finder"
                        empty the trash
                    end tell
                """)
                var error: NSDictionary?
                script?.executeAndReturnError(&error)
            }
        } else if item.isFolder {
            Button("Open Folder") {
                onTap()
            }
        }
    }
    
    // MARK: - Icons
    private var appIcon: NSImage {
        guard FileManager.default.fileExists(atPath: item.path) else {
            return NSImage(systemSymbolName: "app.fill", accessibilityDescription: "App") ?? NSImage()
        }
        let icon = NSWorkspace.shared.icon(forFile: item.path)
        icon.size = NSSize(width: 128, height: 128) // High-res rendering
        return icon
    }
    
    private var trashIcon: NSImage {
        let trashPath = NSHomeDirectory() + "/.Trash"
        let hasItems = (try? FileManager.default.contentsOfDirectory(atPath: trashPath))?.isEmpty == false
        return NSImage(systemSymbolName: hasItems ? "trash.fill" : "trash", accessibilityDescription: "Trash") ?? NSImage()
    }
    
    private var folderIcon: NSImage {
        if FileManager.default.fileExists(atPath: item.path) {
            let icon = NSWorkspace.shared.icon(forFile: item.path)
            icon.size = NSSize(width: 128, height: 128)
            return icon
        }
        return NSImage(systemSymbolName: "folder.fill", accessibilityDescription: "Folder") ?? NSImage()
    }
    
    // MARK: - Bounce Animation
    private func startBounceAnimation() {
        let bounceHeight: CGFloat = -20
        let duration: TimeInterval = 0.3
        
        func bounce(count: Int) {
            guard count > 0, isBouncing else {
                bounceOffset = 0
                return
            }
            
            let height = bounceHeight * CGFloat(count) / 3.0
            
            withAnimation(.easeOut(duration: duration)) {
                bounceOffset = height
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                withAnimation(.easeIn(duration: duration)) {
                    bounceOffset = 0
                }
                
                DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                    bounce(count: count - 1)
                }
            }
        }
        
        bounce(count: 3)
    }
}
