//
//  ContentView.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DockProfile.createdAt) private var profiles: [DockProfile]
    
    let morphEngine: MorphEngine
    let appSettings: AppSettings
    
    @State private var editingProfile: DockProfile?
    @State private var editingProfileInitialTab: ProfileEditorView.EditorTab = .apps
    @State private var showingAddProfile = false
    @State private var showingHistory = false
    @State private var animateIn = false
    @State private var selectedSection: SidebarSection = .dashboard
    
    enum SidebarSection: String, CaseIterable {
        case dashboard = "Dashboard"
        case profiles = "Profiles"
        case settings = "Settings"
        
        var icon: String {
            switch self {
            case .dashboard: return "gauge.with.dots.needle.33percent"
            case .profiles: return "rectangle.stack.fill"
            case .settings: return "gearshape.fill"
            }
        }
    }
    
    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            detailContent
        }
        .frame(minWidth: 760, minHeight: 520)
        .onAppear {
            morphEngine.setModelContext(modelContext)
            morphEngine.createDefaultProfilesIfNeeded()
            
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.2)) {
                animateIn = true
            }
        }
        .sheet(item: $editingProfile) { profile in
            ProfileEditorView(
                profile: profile,
                dockManager: morphEngine.dockManager,
                wifiMonitor: morphEngine.wifiMonitor,
                initialTab: editingProfileInitialTab,
                onDismiss: {
                    editingProfile = nil
                    editingProfileInitialTab = .apps
                },
                onDelete: {
                    modelContext.delete(profile)
                    editingProfile = nil
                    editingProfileInitialTab = .apps
                }
            )
        }
    }
    
    // MARK: - Sidebar
    var sidebar: some View {
        List(selection: $selectedSection) {
            Section {
                ForEach(SidebarSection.allCases, id: \.self) { section in
                    Label(section.rawValue, systemImage: section.icon)
                        .tag(section)
                }
            } header: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 10))
                        .foregroundStyle(.purple)
                    Text("MORPH")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 4)
            }
            
            Section("Quick Actions") {
                // Auto-morph toggle
                Toggle(isOn: Binding(
                    get: { morphEngine.isAutoMorphEnabled },
                    set: { morphEngine.isAutoMorphEnabled = $0 }
                )) {
                    Label("Auto-Morph", systemImage: "wand.and.stars")
                        .font(.system(size: 12))
                }
                .toggleStyle(.switch)
                .tint(.purple)
                
                // Restore original dock
                Button {
                    Task {
                        await morphEngine.restoreOriginalDock()
                    }
                } label: {
                    Label("Restore Original", systemImage: "arrow.uturn.backward.circle")
                        .font(.system(size: 12))
                }
                .disabled(morphEngine.isOriginalState || !morphEngine.dockManager.hasOriginalBackup)
                
                // Refresh network
                Button {
                    morphEngine.wifiMonitor.updateCurrentNetwork()
                } label: {
                    Label("Refresh Network", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                }
            }
        }
        .listStyle(.sidebar)
    }
    
    // MARK: - Detail Content
    @ViewBuilder
    var detailContent: some View {
        switch selectedSection {
        case .dashboard:
            dashboardView
        case .profiles:
            profilesListView
        case .settings:
            SettingsView(appSettings: appSettings)
        }
    }
    
    // MARK: - Dashboard
    var dashboardView: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Compact Header: Title + Network in one card
                dashboardHeader
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 15)
                
                // Restore Original Dock (inline, slim)
                restoreCard
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 20)
                
                // Profiles
                if !profiles.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Profiles")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                            
                            Text("\(profiles.count)")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(.purple.gradient))
                            
                            Spacer()
                            
                            Button {
                                selectedSection = .profiles
                            } label: {
                                HStack(spacing: 3) {
                                    Text("See All")
                                        .font(.system(size: 11, weight: .semibold))
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                .foregroundStyle(.purple)
                            }
                            .buttonStyle(.plain)
                        }
                        
                        ForEach(profiles) { profile in
                            ProfileCardView(
                                profile: profile,
                                isActive: profile.isActive,
                                onApply: {
                                    Task {
                                        await morphEngine.applyProfile(profile)
                                    }
                                },
                                onEdit: {
                                    editingProfileInitialTab = .apps
                                    editingProfile = profile
                                },
                                onEditWifi: {
                                    editingProfileInitialTab = .wifi
                                    editingProfile = profile
                                },
                                onEditSettings: {
                                    editingProfileInitialTab = .settings
                                    editingProfile = profile
                                },
                                onDelete: {
                                    withAnimation {
                                        modelContext.delete(profile)
                                    }
                                }
                            )
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                        }
                    }
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 25)
                }
            }
            .padding(20)
        }
        .background {
            meshGradientBackground
        }
    }
    
    // MARK: - Dashboard Header (Hero + Network combined)
    var dashboardHeader: some View {
        VStack(spacing: 0) {
            // Top row: Brand + Status
            HStack(spacing: 10) {
                Text("🦎")
                    .font(.system(size: 24))
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("Dock Morph")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.purple, .blue, .cyan],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    
                    Text("Your dock adapts like magic")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                
                Spacer()
                
                // Active profile indicator
                if let activeProfile = profiles.first(where: { $0.isActive }) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(.green)
                            .frame(width: 7, height: 7)
                        
                        Image(systemName: activeProfile.environment.icon)
                            .font(.system(size: 11, weight: .bold))
                        
                        Text(activeProfile.name)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(activeEnvironmentColor(for: activeProfile).opacity(0.15))
                            .stroke(activeEnvironmentColor(for: activeProfile).opacity(0.3), lineWidth: 0.5)
                    )
                } else {
                    Text("No profile active")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(Color.secondary.opacity(0.08))
                        )
                }
                
                if morphEngine.isMorphing {
                    HStack(spacing: 6) {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text("Morphing...")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.purple)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(height: 1)
                .padding(.horizontal, 12)
            
            // Bottom row: Network info
            HStack(spacing: 10) {
                // Wi-Fi icon
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    morphEngine.wifiMonitor.isConnected ? .blue : .red,
                                    (morphEngine.wifiMonitor.isConnected ? Color.blue : Color.red).opacity(0.7)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 32, height: 32)
                    
                    Image(systemName: morphEngine.wifiMonitor.signalIcon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(morphEngine.wifiMonitor.currentSSID)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    
                    Text(morphEngine.statusMessage)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                
                Spacer()
                
                // Connection status pill
                HStack(spacing: 5) {
                    Circle()
                        .fill(morphEngine.wifiMonitor.isConnected ? .green : .red)
                        .frame(width: 6, height: 6)
                    
                    Text(morphEngine.wifiMonitor.isConnected ? "Connected" : "Offline")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(morphEngine.wifiMonitor.isConnected ? .green : .red)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background {
                    Capsule()
                        .fill((morphEngine.wifiMonitor.isConnected ? Color.green : Color.red).opacity(0.1))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
        }
    }
    
    // MARK: - Restore Card
    var restoreCard: some View {
        Group {
            if morphEngine.dockManager.hasOriginalBackup {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.orange)
                    
                    Text("Original Dock")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                    
                    Text(morphEngine.isOriginalState ? "Active" : "Saved")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(morphEngine.isOriginalState ? .green : .secondary)
                    
                    Spacer()
                    
                    if morphEngine.isOriginalState {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                            Text("Current")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(.green)
                    } else {
                        Button {
                            Task {
                                await morphEngine.restoreOriginalDock()
                            }
                        } label: {
                            Text("Restore")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(.orange.gradient))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(
                                    morphEngine.isOriginalState ? Color.green.opacity(0.25) : Color.orange.opacity(0.12),
                                    lineWidth: 0.5
                                )
                        }
                        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
                }
            }
        }
    }
    
    // MARK: - Profiles List View
    var profilesListView: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("All Profiles")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    
                    Spacer()
                    
                    Button {
                        addNewProfile()
                    } label: {
                        Label("New Profile", systemImage: "plus.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                }
                
                ForEach(profiles) { profile in
                    ProfileCardView(
                        profile: profile,
                        isActive: profile.isActive,
                        onApply: {
                            Task {
                                await morphEngine.applyProfile(profile)
                            }
                        },
                        onEdit: {
                            editingProfileInitialTab = .apps
                            editingProfile = profile
                        },
                        onEditWifi: {
                            editingProfileInitialTab = .wifi
                            editingProfile = profile
                        },
                        onEditSettings: {
                            editingProfileInitialTab = .settings
                            editingProfile = profile
                        },
                        onDelete: {
                            withAnimation {
                                modelContext.delete(profile)
                            }
                        }
                    )
                }
                
                if profiles.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "rectangle.stack.badge.plus")
                            .font(.system(size: 36))
                            .foregroundStyle(.quaternary)
                        
                        Text("No profiles yet")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.secondary)
                        
                        Text("Create your first Dock profile to get started")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 50)
                }
            }
            .padding(20)
        }
        .background {
            meshGradientBackground
        }
    }
    
    // MARK: - Background
    var meshGradientBackground: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            
            Circle()
                .fill(.purple.opacity(0.03))
                .frame(width: 400, height: 400)
                .blur(radius: 100)
                .offset(x: -100, y: -100)
            
            Circle()
                .fill(.blue.opacity(0.03))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(x: 200, y: 200)
            
            Circle()
                .fill(.cyan.opacity(0.02))
                .frame(width: 350, height: 350)
                .blur(radius: 90)
                .offset(x: 100, y: -50)
        }
        .ignoresSafeArea()
    }
    
    // MARK: - Actions
    private func addNewProfile() {
        let newProfile = DockProfile(
            name: "New Profile",
            environment: .custom,
            wifiNetworkNames: [],
            apps: []
        )
        modelContext.insert(newProfile)
        try? modelContext.save()
        editingProfile = newProfile
    }
    
    private func activeEnvironmentColor(for profile: DockProfile) -> Color {
        switch profile.environment {
        case .office: return Color(hue: 0.6, saturation: 0.65, brightness: 0.85)
        case .home: return Color(hue: 0.08, saturation: 0.7, brightness: 0.9)
        case .cafe: return Color(hue: 0.35, saturation: 0.6, brightness: 0.75)
        case .custom: return Color(hue: 0.78, saturation: 0.6, brightness: 0.75)
        }
    }
}

#Preview {
    ContentView(morphEngine: MorphEngine(), appSettings: AppSettings())
        .modelContainer(for: DockProfile.self, inMemory: true)
}
