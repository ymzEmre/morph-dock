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
                onDismiss: { editingProfile = nil }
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
            VStack(spacing: 20) {
                // Hero Section
                heroSection
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 20)
                
                // Network Status
                NetworkStatusView(
                    wifiMonitor: morphEngine.wifiMonitor,
                    morphEngine: morphEngine
                )
                .opacity(animateIn ? 1 : 0)
                .offset(y: animateIn ? 0 : 30)
                
                // Stats Bar
                statsBar
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 40)
                
                // Restore Original Dock Card
                restoreCard
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 45)
                
                // Active Profile / Profiles Preview
                if !profiles.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Profiles")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            
                            Spacer()
                            
                            Button {
                                selectedSection = .profiles
                            } label: {
                                Text("See All")
                                    .font(.system(size: 12, weight: .medium))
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
                                    editingProfile = profile
                                }
                            )
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                        }
                    }
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 50)
                }
            }
            .padding(24)
        }
        .background {
            meshGradientBackground
        }
    }
    
    // MARK: - Hero Section
    var heroSection: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("🦎")
                        .font(.system(size: 32))
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dock Morph")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [.purple, .blue, .cyan],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                        
                        Text("Bukalemun Dock — Your dock adapts like magic ✨")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            Spacer()
            
            if morphEngine.isMorphing {
                ProgressView()
                    .scaleEffect(0.8)
                    .padding(.trailing, 8)
                
                Text("Morphing...")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.purple)
            } else if !morphEngine.isOriginalState && morphEngine.dockManager.hasOriginalBackup {
                Button {
                    Task {
                        await morphEngine.restoreOriginalDock()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.system(size: 14))
                        Text("Restore")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background {
                        Capsule()
                            .fill(.orange.opacity(0.12))
                            .stroke(.orange.opacity(0.25), lineWidth: 0.5)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // MARK: - Restore Card
    var restoreCard: some View {
        Group {
            if morphEngine.dockManager.hasOriginalBackup {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(.orange.opacity(0.12))
                            .frame(width: 40, height: 40)
                        
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.orange)
                    }
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Original Dock")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        
                        Text(morphEngine.isOriginalState
                             ? "Currently using your original Dock layout"
                             : "Restore your Dock to its state before any morph")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    if morphEngine.isOriginalState {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12))
                            Text("Active")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(.green)
                    } else {
                        Button {
                            Task {
                                await morphEngine.restoreOriginalDock()
                            }
                        } label: {
                            Text("Restore")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 7)
                                .background {
                                    Capsule()
                                        .fill(.orange.gradient)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .background {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(
                                    morphEngine.isOriginalState ? Color.green.opacity(0.3) : Color.orange.opacity(0.15),
                                    lineWidth: 0.5
                                )
                        }
                        .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
                }
            }
        }
    }
    
    // MARK: - Stats Bar
    var statsBar: some View {
        HStack(spacing: 16) {
            StatBadge(
                icon: "rectangle.stack.fill",
                label: "Profiles",
                value: "\(profiles.count)",
                color: .blue
            )
            
            StatBadge(
                icon: "arrow.triangle.2.circlepath",
                label: "Total Morphs",
                value: "\(morphEngine.dockManager.morphCount)",
                color: .purple
            )
            
            StatBadge(
                icon: "wifi",
                label: "Network",
                value: morphEngine.wifiMonitor.isConnected ? "Active" : "Offline",
                color: morphEngine.wifiMonitor.isConnected ? .green : .red
            )
            
            StatBadge(
                icon: "wand.and.stars",
                label: "Auto-Morph",
                value: morphEngine.isAutoMorphEnabled ? "ON" : "OFF",
                color: morphEngine.isAutoMorphEnabled ? .green : .orange
            )
        }
    }
    
    // MARK: - Profiles List View
    var profilesListView: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Text("All Profiles")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    
                    Spacer()
                    
                    Button {
                        addNewProfile()
                    } label: {
                        Label("New Profile", systemImage: "plus.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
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
                            editingProfile = profile
                        }
                    )
                }
                
                if profiles.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "rectangle.stack.badge.plus")
                            .font(.system(size: 40))
                            .foregroundStyle(.quaternary)
                        
                        Text("No profiles yet")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.secondary)
                        
                        Text("Create your first Dock profile to get started")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                }
            }
            .padding(24)
        }
        .background {
            meshGradientBackground
        }
    }
    
    // MARK: - Background
    var meshGradientBackground: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            
            // Subtle gradient orbs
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
}

// MARK: - Stat Badge
struct StatBadge: View {
    let icon: String
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(0.1))
                    .frame(width: 36, height: 36)
                
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(color)
            }
            
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
            
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
        }
    }
}

#Preview {
    ContentView(morphEngine: MorphEngine(), appSettings: AppSettings())
        .modelContainer(for: DockProfile.self, inMemory: true)
}
