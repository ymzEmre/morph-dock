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
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(spacing: 12) {
                // Environment Icon
                ZStack {
                    Circle()
                        .fill(environmentGradient)
                        .frame(width: 44, height: 44)
                        .shadow(color: environmentColor.opacity(0.4), radius: isActive ? 12 : 4, y: 2)
                    
                    Image(systemName: profile.environment.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(profile.name)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                        
                        if isActive {
                            Text("ACTIVE")
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(Color.green.gradient)
                                )
                                .scaleEffect(1.0)
                        }
                    }
                    
                    Text(profile.environment.description)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                // Quick Apply Button
                Button(action: onApply) {
                    Image(systemName: isActive ? "checkmark.circle.fill" : "play.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(isActive ? .green : environmentColor)
                }
                .buttonStyle(.plain)
                .disabled(isActive)
            }
            
            // Wi-Fi Networks
            if !profile.wifiNetworkNames.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "wifi")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    
                    ForEach(profile.wifiNetworkNames, id: \.self) { network in
                        Text(network)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(environmentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(environmentColor.opacity(0.12))
                                    .stroke(environmentColor.opacity(0.2), lineWidth: 0.5)
                            )
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "globe")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    
                    Text("Any public network (fallback)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            
            // Apps Grid
            HStack(spacing: -6) {
                ForEach(Array(profile.apps.prefix(8).enumerated()), id: \.element.id) { index, app in
                    AppIconBubble(app: app)
                        .offset(x: CGFloat(index) * 2)
                        .zIndex(Double(8 - index))
                }
                
                if profile.apps.count > 8 {
                    Text("+\(profile.apps.count - 8)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 12)
                }
                
                Spacer()
                
                Button(action: onEdit) {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Edit")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(environmentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(environmentColor.opacity(0.1))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(
                            isActive ? environmentColor.opacity(0.4) : Color.white.opacity(0.1),
                            lineWidth: isActive ? 1.5 : 0.5
                        )
                }
                .shadow(color: isActive ? environmentColor.opacity(0.15) : .black.opacity(0.08), radius: isActive ? 20 : 10, y: 4)
        }
    }
    
    private var environmentColor: Color {
        switch profile.environment {
        case .office: return Color(hue: 0.6, saturation: 0.65, brightness: 0.85)
        case .home: return Color(hue: 0.08, saturation: 0.7, brightness: 0.9)
        case .cafe: return Color(hue: 0.35, saturation: 0.6, brightness: 0.75)
        case .custom: return Color(hue: 0.78, saturation: 0.6, brightness: 0.75)
        }
    }
    
    private var environmentGradient: LinearGradient {
        LinearGradient(
            colors: [environmentColor, environmentColor.opacity(0.7)],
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
