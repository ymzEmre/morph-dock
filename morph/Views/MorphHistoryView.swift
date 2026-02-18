//
//  MorphHistoryView.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI

struct MorphHistoryView: View {
    let morphHistory: [MorphHistoryEntry]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Morph History", systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                
                Spacer()
                
                Text("\(morphHistory.count) events")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            
            if morphHistory.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 24))
                        .foregroundStyle(.quaternary)
                    
                    Text("No morphs yet")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    
                    Text("Connect to a configured Wi-Fi network to see the magic")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                ForEach(morphHistory) { entry in
                    HStack(spacing: 10) {
                        Circle()
                            .fill(.green.gradient)
                            .frame(width: 8, height: 8)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.profileName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.primary)
                            
                            Text(entry.networkName)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                        
                        Text(entry.timestamp, style: .relative)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                    
                    if entry.id != morphHistory.last?.id {
                        Divider()
                            .opacity(0.2)
                    }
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
}
