//
//  HelpTooltip.swift
//  morph
//
//  Created by ymzEmre on 19.02.2026.
//

import SwiftUI

struct HelpTooltip: View {
    let text: String
    
    var body: some View {
        Image(systemName: "questionmark.circle")
            .font(.system(size: 11))
            .foregroundStyle(.secondary.opacity(0.5))
            .help(text)
    }
}
