//
//  ProfileCardView.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI

struct ProfileCardView: View {
    let profile: DockProfile
    let isActive: Bool
    let onApply: () -> Void
    let onEdit: () -> Void
    let onEditWifi: () -> Void
    let onEditSettings: () -> Void
    let onDelete: () -> Void
    var onSync: (() -> Void)? = nil
    
    @State private var pulseActive = false
    @State private var isSyncing = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            headerRow
            
            Spacer()
            
            HStack(alignment: .bottom) {
                wifiRow
                Spacer()
                appsRow
            }
        }
        .padding(20)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if !isActive { onApply() }
        }
        .onTapGesture {
            onEdit()
        }
        .background {
            cardBackground
        }
        .animation(.easeInOut(duration: 0.35), value: isActive) // Smooth fade transition for selection
        .onAppear {
            if isActive { pulseActive = true }
        }
        .onChange(of: isActive) { _, newValue in
            pulseActive = newValue
        }
        .contextMenu {
            Button {
                onEdit()
            } label: {
                Label("Update Profile", systemImage: "pencil")
            }
            
            Divider()
            
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Delete Profile", systemImage: "trash")
            }
        }
    }
    
    // MARK: - Header Row
    private var headerRow: some View {
        HStack(spacing: 12) {
            // Environment Icon
            ZStack {
                // Invisible placeholder for max size
                Circle()
                    .fill(Color.clear)
                    .frame(width: 52, height: 52)
                
                if isActive {
                    Circle()
                        .fill(profile.tintColor.opacity(0.2))
                        .frame(width: 52, height: 52)
                        .scaleEffect(pulseActive ? 1.15 : 1.0)
                        .opacity(pulseActive ? 0 : 0.6)
                        .animation(.easeInOut(duration: 2).repeatForever(autoreverses: false), value: pulseActive)
                        .transition(.scale.combined(with: .opacity))
                }
                
                Circle()
                    .fill(environmentGradient)
                    .frame(width: 44, height: 44)
                    .shadow(color: profile.tintColor.opacity(isActive ? 0.6 : 0.3), radius: isActive ? 16 : 4, y: 2)
                
                Image(systemName: profile.environment.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(profile.name)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(isActive ? profile.tintColor : .primary)
                }
            }
            .onTapGesture {
                onEditSettings()
            }
            
            Spacer()
            
            if isActive {
                HStack(alignment: .center, spacing: 12) {
                    // Sync Date
                    if let lastSync = profile.lastSyncedAt {
                         HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.system(size: 9))
                            Text(lastSync.formatted(date: .abbreviated, time: .shortened))
                                .font(.system(size: 9, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                    }
                    
                    // Sync Button
                    Button {
                        isSyncing = true
                        onSync?()
                        
                        // Fake progress for 2.5s to match backend logic
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            isSyncing = false
                        }
                    } label: {
                        if isSyncing {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .controlSize(.small)
                                    .frame(width: 8, height: 8)
                                Text("Syncing...")
                            }
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(profile.tintColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                            Capsule()
                                .fill(profile.tintColor.opacity(0.12))
                                .stroke(profile.tintColor.opacity(0.2), lineWidth: 0.5)
                        )
                        } else {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(profile.tintColor)
                                Text("Sync Dock")
                                .foregroundStyle(.white)
                                HelpTooltip(text: "Overrides this profile with your current macOS Dock layout")
                                    .padding(.leading, 2)
                            }
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(profile.tintColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(profile.tintColor.opacity(0.12)))
                            .overlay(Capsule().stroke(profile.tintColor.opacity(0.2), lineWidth: 0.5))
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isSyncing)
                    .help("Update profile with current dock layout")
                    
                    // Active Indicator (Static)
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 28))
                        .foregroundStyle(profile.tintColor)
                        .opacity(0.8)
                        .opacity(0.8)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            } else {
                // Apply Button
                Button(action: onApply) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(profile.tintColor)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(profile.tintColor.opacity(0.2)))
                }
                .buttonStyle(.plain)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
    }
    
    // MARK: - Wi-Fi Row
    @ViewBuilder
    private var wifiRow: some View {
        if !profile.wifiNetworkNames.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(profile.wifiNetworkNames, id: \.self) { network in
                        HStack(spacing: 5) {
                            Image(systemName: "wifi")
                                .font(.system(size: 9, weight: .bold))
                            Text(network)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                        }
                        .foregroundStyle(profile.tintColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(profile.tintColor.opacity(0.12))
                                .stroke(profile.tintColor.opacity(0.2), lineWidth: 0.5)
                        )
                        .onTapGesture {
                            onEditWifi()
                        }
                    }
                }
            }
            .frame(maxWidth: 300)
        } else {
            HStack(spacing: 5) {
                Text("No associated Wi-Fi networks")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.secondary.opacity(0.08)))
            .onTapGesture {
                onEditWifi()
            }
        }
    }
    
    // MARK: - Apps Row
    private var appsRow: some View {
        Group {
            if profile.apps.isEmpty {
                HStack(spacing: 5) {
                    Text("No associated Apps")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.secondary.opacity(0.08)))
                .onTapGesture {
                    onEdit()
                }
            } else {
                HStack(spacing: -6) {
                    ForEach(Array(profile.apps.prefix(8).enumerated()), id: \.element.id) { index, app in
                        AppIconBubble(app: app)
                            .offset(x: CGFloat(index) * 2)
                            .zIndex(Double(8 - index))
                    }
                    
                    if profile.apps.count > 8 {
                        Text("+\(profile.apps.count - 8)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(profile.tintColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(profile.tintColor.opacity(0.12))
                                    .stroke(profile.tintColor.opacity(0.2), lineWidth: 0.5)
                            )
                            .padding(.leading, 12)
                    }
                }
            }
        }
    }
    
    // MARK: - Card Background
    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
            
            if isActive {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(profile.tintColor.opacity(0.08))
                    .transition(.opacity)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    isActive ? profile.tintColor.opacity(0.5) : Color.white.opacity(0.1),
                    lineWidth: isActive ? 2 : 0.5
                )
        }
        .shadow(color: isActive ? profile.tintColor.opacity(0.25) : .black.opacity(0.08), radius: isActive ? 24 : 10, y: 4)
    }
    
    
    private var environmentGradient: LinearGradient {
        LinearGradient(
            colors: [profile.tintColor, profile.tintColor.opacity(0.7)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - App Icon Bubble
struct AppIconBubble: View {
    let app: DockAppEntry
    
    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 32, height: 32)
                .overlay {
                    Circle()
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
            
            if let icon = getAppIcon() {
                Image(nsImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 22, height: 22)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
            }
        }
        .help(app.name)
    }
    
    private func getAppIcon() -> NSImage? {
        let path = app.path
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        return NSWorkspace.shared.icon(forFile: path)
    }
}
