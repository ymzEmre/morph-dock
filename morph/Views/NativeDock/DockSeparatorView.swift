//
//  DockSeparatorView.swift
//  morph
//
//  Created by ymzEmre on 27.04.2026.
//

import SwiftUI

// MARK: - Dock Separator View
/// Replicates the native macOS dock separator line between persistent apps and recent/folders.
struct DockSeparatorView: View {
    
    let iconSize: CGFloat
    
    var body: some View {
        VStack {
            Spacer()
            
            RoundedRectangle(cornerRadius: 0.5)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.0),
                            Color.white.opacity(0.25),
                            Color.white.opacity(0.25),
                            Color.white.opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 1, height: iconSize * 0.6)
                .padding(.horizontal, 5)
            
            // Indicator placeholder
            Color.clear
                .frame(width: 4, height: 4)
                .padding(.top, 1)
        }
        .frame(width: 12)
    }
}

#Preview {
    HStack {
        DockSeparatorView(iconSize: 48)
    }
    .frame(height: 72)
    .background(.ultraThinMaterial)
    .preferredColorScheme(.dark)
}
