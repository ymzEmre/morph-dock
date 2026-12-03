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
    var onOpenMainWindow: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    
    @Query(sort: \DockProfile.createdAt) private var profiles: [DockProfile]
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss
    @AppStorage("selectedSidebarSection") private var selectedSection: ContentView.SidebarSection = .dashboard
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 6) {
                // Text("🦎")
                //     .font(.system(size: 14))
                
                Text("Dock Morph")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                
                Spacer()
                
                Toggle(isOn: Binding(
                    get: { morphEngine.isAutoMorphEnabled },
                    set: { morphEngine.isAutoMorphEnabled = $0 }
                )) {
                    Text("Auto-Morph")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .fixedSize(horizontal: true, vertical: false)
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(.purple)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            

            
            Divider()
            
            // Profiles Section
            VStack(alignment: .leading, spacing: 4) {
                Text("PROFILES")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                
                // Default Profile
                Button {
                    Task {
                        await morphEngine.restoreOriginalDock()
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "macwindow")
                            .font(.system(size: 13))
                            .foregroundStyle(morphEngine.isOriginalState ? .primary : .secondary)
                            .frame(width: 20)
                        
                        Text("Default Dock")
                            .font(.system(size: 12, weight: morphEngine.isOriginalState ? .bold : .medium))
                            .foregroundStyle(morphEngine.isOriginalState ? .primary : .secondary)
                            
                        Spacer()
                        
                        if morphEngine.isOriginalState {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.primary)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                    .background(morphEngine.isOriginalState ? Color.gray.opacity(0.15) : Color.clear)
                }
                .buttonStyle(.plain)
                .disabled(morphEngine.isOriginalState)
                
                // Custom Profiles
                ForEach(profiles) { profile in
                    Button {
                        Task {
                            await morphEngine.applyProfile(profile)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: profile.environment.icon)
                                .font(.system(size: 13))
                                .foregroundStyle(profile.isActive ? profile.tintColor : .secondary)
                                .frame(width: 20)
                            
                            Text(profile.name)
                                .font(.system(size: 12, weight: profile.isActive ? .bold : .medium))
                                .foregroundStyle(profile.isActive ? profile.tintColor : .secondary)
                            
                            Spacer()
                            
                            if profile.isActive {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(profile.tintColor)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                        .background(profile.isActive ? profile.tintColor.opacity(0.15) : Color.clear)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
            
            Divider()
            
            // App Actions
            VStack(spacing: 2) {
                Button {
                    if let onClose {
                        onClose()
                    } else {
                        dismiss()
                    }
                    NSApp.activate(ignoringOtherApps: true)
                    if let onOpenMainWindow {
                        onOpenMainWindow()
                    } else {
                        openWindow(id: "main")
                    }
                } label: {
                    HStack {
                        Label("Open App", systemImage: "macwindow")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                
                Button {
                    selectedSection = .settings
                    if let onClose {
                        onClose()
                    } else {
                        dismiss()
                    }
                    NSApp.activate(ignoringOtherApps: true)
                    if let onOpenMainWindow {
                        onOpenMainWindow()
                    } else {
                        openWindow(id: "main")
                    }
                } label: {
                    HStack {
                        Label("Settings", systemImage: "gearshape")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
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
                        Label("Quit", systemImage: "power")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 6)
        }
        .frame(width: 280)
    }
}

#Preview {
    MenuBarView(morphEngine: MorphEngine())
}