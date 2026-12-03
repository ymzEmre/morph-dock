//
//  HelpTooltip.swift
//  morph
//
//  Created by ymzEmre on 19.02.2026.
//

import SwiftUI

struct HelpTooltip: View {
    let text: String

    @State private var isHovering = false
    @State private var isPresented = false
    @State private var openedByClick = false
    @State private var hoverTask: Task<Void, Never>?

    var body: some View {
        Image(systemName: "questionmark.circle")
            .font(.system(size: 11))
            .foregroundStyle(isHovering || isPresented ? Color.primary : Color.secondary.opacity(0.6))
            .padding(2)
            .contentShape(Circle())
            .onHover { hovering in
                isHovering = hovering
                hoverTask?.cancel()
                if hovering {
                    hoverTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(200))
                        guard !Task.isCancelled else { return }
                        isPresented = true
                    }
                } else if !openedByClick {
                    isPresented = false
                }
            }
            .onTapGesture {
                hoverTask?.cancel()
                let next = !isPresented
                openedByClick = next
                isPresented = next
            }
            .onChange(of: isPresented) { _, newValue in
                if !newValue {
                    openedByClick = false
                }
            }
            .popover(isPresented: $isPresented, arrowEdge: .bottom) {
                Text(text)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 220, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
            }
            .help(text)
    }
}
