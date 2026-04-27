//
//  SettingsView.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI

struct SettingsView: View {
    let appSettings: AppSettings
    let dockWindowController: DockWindowController
    
    @State private var animateIn = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Native Dock Section
                nativeDockSection
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 20)
                
                // Appearance Settings
                appearanceSection
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 30)
                
                // Startup Settings
                startupSection
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 40)
                
                // About Section
                aboutSection
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 50)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
        }
        .background {
            settingsBackground
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1)) {
                animateIn = true
            }
        }
    }
    
    // MARK: - Native Dock Section
    private var nativeDockSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "Native Dock Overlay")
            
            VStack(spacing: 0) {
                // Enable Native Dock
                settingsToggleRow(
                    icon: "dock.rectangle",
                    iconColor: .purple,
                    title: "Enable Native Dock",
                    subtitle: "Show a custom dock overlay at the bottom of the screen",
                    isOn: Binding(
                        get: { dockWindowController.isNativeDockEnabled },
                        set: { newValue in
                            dockWindowController.isNativeDockEnabled = newValue
                            if newValue {
                                dockWindowController.updateWithDefaultDock()
                            }
                        }
                    ),
                    tooltip: "Hide the macOS Dock from System Settings → Desktop & Dock → Auto-Hide, then use this instead"
                )
                
                if dockWindowController.isNativeDockEnabled {
                    Divider()
                        .padding(.leading, 52)
                    
                    // Auto-Hide
                    settingsToggleRow(
                        icon: "arrow.down.to.line",
                        iconColor: .cyan,
                        title: "Auto-Hide Dock",
                        subtitle: "Automatically hide and show the dock",
                        isOn: Binding(
                            get: { dockWindowController.isAutoHideEnabled },
                            set: { dockWindowController.isAutoHideEnabled = $0 }
                        )
                    )
                    
                    Divider()
                        .padding(.leading, 52)
                    
                    // Magnification
                    settingsToggleRow(
                        icon: "plus.magnifyingglass",
                        iconColor: .orange,
                        title: "Magnification",
                        subtitle: "Enlarge dock icons when hovering",
                        isOn: Binding(
                            get: { dockWindowController.magnificationEnabled },
                            set: { dockWindowController.magnificationEnabled = $0 }
                        )
                    )
                    
                    Divider()
                        .padding(.leading, 52)
                    
                    // Icon Size Slider
                    sliderRow(
                        icon: "square.resize",
                        iconColor: .blue,
                        title: "Icon Size",
                        subtitle: "\(Int(dockWindowController.iconSize))px",
                        value: Binding(
                            get: { dockWindowController.iconSize },
                            set: { dockWindowController.iconSize = $0 }
                        ),
                        range: 32...72
                    )
                    
                    if dockWindowController.magnificationEnabled {
                        Divider()
                            .padding(.leading, 52)
                        
                        // Magnification Size Slider
                        sliderRow(
                            icon: "arrow.up.left.and.arrow.down.right",
                            iconColor: .green,
                            title: "Magnification Size",
                            subtitle: "\(Int(dockWindowController.magnificationSize))px",
                            value: Binding(
                                get: { dockWindowController.magnificationSize },
                                set: { dockWindowController.magnificationSize = $0 }
                            ),
                            range: 48...128
                        )
                    }
                    
                    Divider()
                        .padding(.leading, 52)
                    
                    // Preview / Test Button
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.indigo.opacity(0.12))
                                .frame(width: 34, height: 34)
                            
                            Image(systemName: "eye.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.indigo)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show/Hide Dock")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.primary)
                            
                            Text(dockWindowController.isVisible ? "Dock is visible" : "Dock is hidden")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                        
                        Button {
                            if dockWindowController.isVisible {
                                dockWindowController.hideDock()
                            } else {
                                dockWindowController.showDock()
                            }
                        } label: {
                            Text(dockWindowController.isVisible ? "Hide" : "Show")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.indigo.gradient))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: dockWindowController.isNativeDockEnabled)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: dockWindowController.magnificationEnabled)
            
            // Helper text
            if dockWindowController.isNativeDockEnabled {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.blue)
                    
                    Text("Hide macOS Dock: System Settings → Desktop & Dock → Automatically hide and show the Dock")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
    
    // MARK: - Appearance Section
    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "Appearance")
            
            VStack(spacing: 0) {
                // Show in Dock
                settingsToggleRow(
                    icon: "dock.rectangle",
                    iconColor: .secondary,
                    title: "Show in Dock",
                    subtitle: "Show the app icon in Dock",
                    isOn: Binding(
                        get: { appSettings.showInDock },
                        set: { appSettings.showInDock = $0 }
                    ),
                    showWarning: !appSettings.showInDock && !appSettings.showInMenuBar
                )
                
                Divider()
                    .padding(.leading, 52)
                
                // Show in Menu Bar
                settingsToggleRow(
                    icon: "menubar.rectangle",
                    iconColor: .blue,
                    title: "Show in Menu Bar",
                    subtitle: "Show the app in the menu bar",
                    isOn: Binding(
                        get: { appSettings.showInMenuBar },
                        set: { appSettings.showInMenuBar = $0 }
                    ),
                    showWarning: !appSettings.showInDock && !appSettings.showInMenuBar
                )
            }
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            }
            
            // Warning if both are off
            if !appSettings.showInDock && !appSettings.showInMenuBar {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.orange)
                    
                    Text("At least one option should be enabled to access the app.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.orange)
                }
                .padding(.horizontal, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
    
    // MARK: - Startup Section
    private var startupSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "Startup & Quit")
            
            VStack(spacing: 0) {
                settingsToggleRow(
                    icon: "arrow.clockwise.circle.fill",
                    iconColor: .green,
                    title: "Launch at Login",
                    subtitle: "Automatically start when you log in",
                    isOn: Binding(
                        get: { appSettings.launchAtLogin },
                        set: { appSettings.launchAtLogin = $0 }
                    )
                )
                Divider()
                    .padding(.leading, 52)
                
                // Delay
                morphDelayRow
                
                Divider()
                    .padding(.leading, 52)
                
                // Quit behavior
                quitBehaviorRow
            }
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            }
        }
    }
    
    // MARK: - About Section
    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "About")
            
            VStack(spacing: 0) {
                // Version
                infoRow(
                    icon: "tag.fill",
                    iconColor: .yellow,
                    title: "Version",
                    value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
                )
            }
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            }
        }
    }
    
    // MARK: - Reusable Components
    
    private func sectionHeader(title: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
        }
        .padding(.leading, 4)
    }
    
    private func settingsToggleRow(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        showWarning: Bool = false,
        tooltip: String? = nil
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(iconColor.opacity(0.12))
                    .frame(width: 34, height: 34)
                
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(iconColor)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                    
                    if let tooltip {
                        HelpTooltip(text: tooltip)
                    }
                }
                
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .tint(.purple)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    private func sliderRow(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        value: Binding<CGFloat>,
        range: ClosedRange<CGFloat>
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(iconColor.opacity(0.12))
                    .frame(width: 34, height: 34)
                
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(iconColor)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Slider(value: value, in: range, step: 4)
                .frame(width: 120)
                .tint(.purple)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    private func infoRow(
        icon: String,
        iconColor: Color,
        title: String,
        value: String
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(iconColor.opacity(0.12))
                    .frame(width: 34, height: 34)
                
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(iconColor)
            }
            
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
            
            Spacer()
            
            Text(value)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    private var quitBehaviorRow: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.red.opacity(0.12))
                    .frame(width: 34, height: 34)
                
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.red)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("When App Quits")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                    HelpTooltip(text: "Choose if the Dock should revert or stay as-is when quitting")
                }
                
                Text("Choose Dock behavior on exit")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Picker("", selection: Binding(
                get: { appSettings.quitBehavior },
                set: { appSettings.quitBehavior = $0 }
            )) {
                ForEach(AppSettings.QuitBehavior.allCases) { behavior in
                    Text(behavior.rawValue).tag(behavior)
                }
            }
            .labelsHidden()
            .frame(width: 180)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8) // Slightly tighter
    }
    
    private var morphDelayRow: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.orange.opacity(0.12))
                    .frame(width: 34, height: 34)
                
                Image(systemName: "timer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.orange)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Morph Delay")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                    HelpTooltip(text: "Wait time before switching profiles (prevents rapid toggling)")
                }
                
                Text("Wait for network stability")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Picker("", selection: Binding(
                get: { appSettings.delayDuration },
                set: { appSettings.delayDuration = $0 }
            )) {
                ForEach(AppSettings.DelayDuration.allCases) { duration in
                    Text(duration.title).tag(duration)
                }
            }
            .labelsHidden()
            .frame(width: 100)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
    
    // MARK: - Background
    private var settingsBackground: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            
            Circle()
                .fill(.purple.opacity(0.03))
                .frame(width: 350, height: 350)
                .blur(radius: 100)
                .offset(x: -80, y: -120)
            
            Circle()
                .fill(.blue.opacity(0.03))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(x: 150, y: 180)
        }
        .ignoresSafeArea()
    }
}
