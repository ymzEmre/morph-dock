//
//  MenuBarView.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI
import SwiftData

struct MenuBarView: View {
    let morphEngine: MorphEngine
    
    @Query(sort: \DockProfile.createdAt) private var profiles: [DockProfile]
    @Environment(\.openWindow) private var openWindow
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "sparkle")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.purple)
                
                Text("Dock Morph")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                
                Spacer()
                
                Circle()
                    .fill(morphEngine.wifiMonitor.isConnected ? .green : .red)
                    .frame(width: 8, height: 8)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            
            Divider()
            
            // Current Network
            HStack(spacing: 8) {
                Image(systemName: morphEngine.wifiMonitor.signalIcon)
                    .font(.system(size: 14))
                    .foregroundStyle(.blue)
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(morphEngine.wifiMonitor.currentSSID)
                        .font(.system(size: 12, weight: .semibold))
                    
                    Text(morphEngine.statusMessage)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            
            Divider()
            
            // Profiles
            VStack(spacing: 2) {
                ForEach(profiles) { profile in
                    Button {
                        Task {
                            await morphEngine.applyProfile(profile)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: profile.environment.icon)
                                .font(.system(size: 13))
                                .foregroundStyle(profile.isActive ? profile.tintColor : .secondary)
                                .frame(width: 20)
                            
                            Text(profile.name)
                                .font(.system(size: 12, weight: profile.isActive ? .bold : .medium))
                            
                            Spacer()
                            
                            if profile.isActive {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(profile.tintColor)
                            }
                            
                            Text("\(profile.apps.count) apps")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
            
            Divider()
            
            // Restore Original Dock
            Button {
                Task {
                    await morphEngine.restoreOriginalDock()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.orange)
                        .frame(width: 20)
                    
                    Text("Restore Original Dock")
                        .font(.system(size: 12, weight: .medium))
                    
                    Spacer()
                    
                    if morphEngine.isOriginalState {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.green)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(morphEngine.isOriginalState || !morphEngine.dockManager.hasOriginalBackup)
            .opacity(morphEngine.dockManager.hasOriginalBackup ? 1.0 : 0.5)
            
            Divider()
            
            // Auto Morph Toggle
            HStack {
                Toggle(isOn: Binding(
                    get: { morphEngine.isAutoMorphEnabled },
                    set: { morphEngine.isAutoMorphEnabled = $0 }
                )) {
                    Label("Auto-Morph", systemImage: "wand.and.stars")
                        .font(.system(size: 12, weight: .medium))
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            
            Divider()
            
            // Open Main Window & Quit
            Button {
                openWindow(id: "main")
            } label: {
                HStack {
                    Label("Open Morph", systemImage: "macwindow")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text("⌘O")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack {
                    Label("Quit Morph", systemImage: "power")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text("⌘Q")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.bottom, 4)
        }
        .frame(width: 280)
    }
}

#Preview {
    MenuBarView(morphEngine: MorphEngine())
}