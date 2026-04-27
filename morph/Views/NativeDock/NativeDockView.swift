//
//  NativeDockView.swift
//  morph
//
//  Created by ymzEmre on 27.04.2026.
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Native Dock View
struct NativeDockView: View {
    
    let controller: DockWindowController
    
    @State private var hoveredItemID: String? = nil
    @State private var mouseLocation: CGPoint? = nil
    @State private var runningAppIDs: Set<String> = []
    @State private var bouncingAppIDs: Set<String> = []
    @State private var dockHovered: Bool = false
    
    private let dockPadding: CGFloat = 6
    private let itemSpacing: CGFloat = 1
    private let separatorWidth: CGFloat = 12
    private let magnificationRange: Int = 3
    
    var body: some View {
        GeometryReader { geometry in
            // Full-width container; the dock pill centers itself via Spacers
            HStack {
                Spacer(minLength: 0)
                
                // === Dock pill ===
                VStack(spacing: 0) {
                    // Icons (grow upward when magnified)
                    HStack(alignment: .bottom, spacing: itemSpacing) {
                        ForEach(Array(controller.dockItems.enumerated()), id: \.element.id) { index, item in
                            if item.isSeparator {
                                DockSeparatorView(iconSize: controller.iconSize)
                            } else {
                                let scale = scaleForItem(at: index, in: geometry.size.width)
                                let itemSize = controller.iconSize * scale
                                
                                DockItemView(
                                    item: item,
                                    baseSize: controller.iconSize,
                                    magnifiedSize: controller.magnificationEnabled ? controller.magnificationSize : controller.iconSize,
                                    isHovered: hoveredItemID == item.id,
                                    isRunning: runningAppIDs.contains(item.bundleIdentifier),
                                    isBouncing: bouncingAppIDs.contains(item.id),
                                    scaleFactor: scale,
                                    onTap: {
                                        handleItemTap(item)
                                    },
                                    onHover: { isHovered in
                                        if isHovered {
                                            hoveredItemID = item.id
                                        } else if hoveredItemID == item.id {
                                            hoveredItemID = nil
                                        }
                                    }
                                )
                                .frame(width: itemSize, height: itemSize)
                                .onDrag {
                                    guard !item.isSeparator && !item.isTrash && item.bundleIdentifier != "com.apple.finder" else { return NSItemProvider() }
                                    return NSItemProvider(object: item.id as NSString)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, dockPadding + 2)
                    .padding(.top, dockPadding)
                    .padding(.bottom, 2)
                    
                    // Running indicator dots
                    HStack(alignment: .center, spacing: itemSpacing) {
                        ForEach(Array(controller.dockItems.enumerated()), id: \.element.id) { index, item in
                            if item.isSeparator {
                                Color.clear.frame(width: separatorWidth, height: 4)
                            } else {
                                let scale = scaleForItem(at: index, in: geometry.size.width)
                                let itemSize = controller.iconSize * scale
                                
                                Circle()
                                    .fill(Color.primary.opacity(runningAppIDs.contains(item.bundleIdentifier) ? 0.6 : 0))
                                    .frame(width: 4, height: 4)
                                    .frame(width: itemSize)
                            }
                        }
                    }
                    .padding(.horizontal, dockPadding + 2)
                    .padding(.bottom, 3)
                }
                .background(alignment: .bottom) {
                    // Frosted glass background — only covers base icon height
                    dockBackground
                        .frame(height: controller.iconSize + dockPadding * 2 + 11) // icons + padding + indicator row
                }
                .onDrop(of: [.plainText, .text], delegate: NativeDockDropDelegate(items: controller.dockItems, onMove: controller.moveItem))
                
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 12)
            .contentShape(Rectangle()) // Capture hover in empty areas too
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    mouseLocation = location
                    dockHovered = true
                case .ended:
                    mouseLocation = nil
                    dockHovered = false
                    hoveredItemID = nil
                }
            }
            .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.7), value: dockHovered)
        }
        .onAppear {
            updateRunningApps()
            startRunningAppsMonitor()
        }
    }
    
    // MARK: - Dock Background (pixel-perfect native macOS look)
    private var dockBackground: some View {
        ZStack {
            // Primary frosted glass material
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial)
            
            // Top-edge highlight (mimics macOS dock light reflection)
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.3),
                            Color.white.opacity(0.08),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
        }
        .shadow(color: .black.opacity(0.22), radius: 18, y: 0)
        .shadow(color: .black.opacity(0.08), radius: 3, y: 0)
    }
    
    // MARK: - Magnification Scale
    private func scaleForItem(at index: Int, in containerWidth: CGFloat) -> CGFloat {
        guard controller.magnificationEnabled, dockHovered, let mouseLocation else { return 1.0 }
        
        let items = controller.dockItems
        let item = items[index]
        guard !item.isSeparator else { return 1.0 }
        
        // Calculate the unmagnified width of the entire dock pill
        let appCount = items.filter { !$0.isSeparator }.count
        let sepCount = items.filter { $0.isSeparator }.count
        let totalPillWidth: CGFloat = CGFloat(appCount) * (controller.iconSize + itemSpacing) + CGFloat(sepCount) * (separatorWidth + itemSpacing) + (dockPadding + 2) * 2 - itemSpacing
        
        let pillStartX = (containerWidth - totalPillWidth) / 2.0
        
        // Compute center X of the item within the unmagnified dock pill
        let baseItemWidth = controller.iconSize + itemSpacing
        var localCenterX: CGFloat = dockPadding + 2
        
        for i in 0..<index {
            if items[i].isSeparator {
                localCenterX += separatorWidth + itemSpacing
            } else {
                localCenterX += baseItemWidth
            }
        }
        localCenterX += controller.iconSize / 2
        
        // Convert to absolute X within the window
        let absoluteCenterX = pillStartX + localCenterX
        
        let mouseX = mouseLocation.x
        let distance = abs(mouseX - absoluteCenterX)
        
        let influenceRadius = controller.iconSize * CGFloat(magnificationRange)
        if distance > influenceRadius { return 1.0 }
        
        let maxScale = controller.magnificationSize / controller.iconSize
        
        // Raised-cosine curve — identical to macOS dock magnification feel
        let normalizedDistance = distance / influenceRadius
        let scale = 1.0 + (maxScale - 1.0) * (1.0 + cos(.pi * normalizedDistance)) / 2.0
        
        return scale
    }
    
    // MARK: - Item Tap Handler
    private func handleItemTap(_ item: DockItem) {
        if item.isTrash {
            NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory() + "/.Trash"))
            return
        }
        
        if item.isFolder {
            if let url = item.appURL {
                NSWorkspace.shared.open(url)
            }
            return
        }
        
        // Check if app is already running
        let isRunning = NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == item.bundleIdentifier
        }
        
        if isRunning {
            if let app = NSWorkspace.shared.runningApplications.first(where: {
                $0.bundleIdentifier == item.bundleIdentifier
            }) {
                app.activate()
            }
        } else {
            // Launch with bounce
            _ = withAnimation(.easeInOut(duration: 0.3)) {
                bouncingAppIDs.insert(item.id)
            }
            
            controller.launchApp(item)
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation {
                    _ = bouncingAppIDs.remove(item.id)
                }
            }
        }
    }
    
    // MARK: - Running Apps Monitor
    private func updateRunningApps() {
        let running = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { $0.bundleIdentifier }
        runningAppIDs = Set(running)
    }
    
    private func startRunningAppsMonitor() {
        let center = NSWorkspace.shared.notificationCenter
        
        _ = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil, queue: .main
        ) { (_: Notification) in self.updateRunningApps() }
        
        _ = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil, queue: .main
        ) { (_: Notification) in self.updateRunningApps() }
        
        _ = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main
        ) { (_: Notification) in self.updateRunningApps() }
    }
}

// MARK: - Drop Delegate
struct NativeDockDropDelegate: DropDelegate {
    let items: [DockItem]
    let onMove: (IndexSet, Int) -> Void
    
    func performDrop(info: DropInfo) -> Bool {
        return true
    }
    
    func dropEntered(info: DropInfo) {
        // Find dragged item
        guard let _ = info.itemProviders(for: [.plainText, .text]).first else { return }
        // Simple visual feedback only handled by user drag currently.
        // Deep integration would use NSItemProvider.loadObject to get string and reorder on the fly.
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .move)
    }
}
