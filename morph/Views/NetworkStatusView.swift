//
//  NetworkStatusView.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI

struct NetworkStatusView: View {
    let wifiMonitor: WiFiMonitor
    let morphEngine: MorphEngine
    
    var body: some View {
        HStack(spacing: 16) {
            // Wi-Fi Icon (static, no animation)
            ZStack {
                Circle()
                    .fill(iconGradient)
                    .frame(width: 44, height: 44)
                    .shadow(color: iconColor.opacity(0.3), radius: 6, y: 2)
                
                Image(systemName: wifiMonitor.signalIcon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(wifiMonitor.isConnected ? .green : .red)
                        .frame(width: 8, height: 8)
                    
                    Text(wifiMonitor.isConnected ? "Connected" : "Disconnected")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .tracking(0.5)
                }
                
                Text(wifiMonitor.currentSSID)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            // Status Badge
            VStack(alignment: .trailing, spacing: 4) {
                Text(morphEngine.statusMessage)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
                
                if let lastDate = morphEngine.dockManager.lastAppliedDate {
                    Text(lastDate, style: .relative)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        }
    }
    
    private var iconColor: Color {
        wifiMonitor.isConnected ? .blue : .red
    }
    
    private var iconGradient: LinearGradient {
        LinearGradient(
            colors: [iconColor, iconColor.opacity(0.7)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
