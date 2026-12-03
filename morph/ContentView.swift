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
    @State private var isNewProfile = false
    @State private var showingFirstProfileWarning = false
    @State private var pendingNewProfile: DockProfile? = nil
    @State private var showingAddProfile = false
    @State private var showingHistory = false
    @State private var animateIn = false
    @AppStorage("selectedSidebarSection") private var selectedSection: SidebarSection = .dashboard
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    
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
                .navigationSplitViewColumnWidth(min: 210, ideal: 210, max: 210)
        } detail: {
            detailContent
        }
        .frame(minWidth: 760, minHeight: 490)
        .onAppear {
            morphEngine.setModelContext(modelContext)
            morphEngine.createDefaultProfilesIfNeeded()
            if hasSeenOnboarding {
                morphEngine.wifiMonitor.requestLocationAccessIfNeeded()
            }
            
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
                onDismiss: { saved, requiresDockUpdate in
                    if saved {
                        if isNewProfile {
                            modelContext.insert(profile)
                            try? modelContext.save()
                        }
                        
                        // Check if we need to update the Dock
                        if profile.isActive && requiresDockUpdate {
                            Task {
                                await morphEngine.applyProfile(profile)
                            }
                        }
                    }
                    editingProfile = nil
                    isNewProfile = false
                    editingProfileInitialTab = .apps
                },
                onDelete: {
                    deleteProfile(profile)
                    editingProfile = nil
                    editingProfileInitialTab = .apps
                }
            )
        }
        .sheet(isPresented: Binding(
            get: { !hasSeenOnboarding },
            set: { _ in hasSeenOnboarding = true }
        )) {
            OnboardingView(isPresented: Binding(
                get: { !hasSeenOnboarding },
                set: { dismissed in hasSeenOnboarding = !dismissed }
            ))
            // Prevent user from swiping away without acknowledging
            .interactiveDismissDisabled()
        }
        .onChange(of: hasSeenOnboarding) { _, newValue in
            if newValue {
                morphEngine.wifiMonitor.requestLocationAccessIfNeeded()
            }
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
            }
            
            Section("Quick Actions") {
                // Auto-morph toggle
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.leading, 4)
                    Text("Auto-Morph")
                        .fixedSize(horizontal: true, vertical: false)
                    HelpTooltip(text: "Automatically switch Dock profiles when Wi-Fi changes")
                    Spacer(minLength: 4)
                    
                    Toggle("", isOn: Binding(
                        get: { morphEngine.isAutoMorphEnabled },
                        set: { morphEngine.isAutoMorphEnabled = $0 }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .tint(.purple)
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
                
                // Profiles Section
                VStack(alignment: .leading, spacing: 10) {
                    // Header
                    HStack {
                        Text("Profiles")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        
                        Spacer()
                        
                        // Add Profile Button
                        if profiles.isEmpty {
                            Button {
                                addNewProfile()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 12))
                                    Text("New Profile")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.accentColor.opacity(0.1))
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .help("Create new profile")
                        }
                    }
                    
                    // List
                    VStack(spacing: 12) {
                        // 1. Default Profile (Original Dock)
                        defaultProfileCard
                            .transition(.move(edge: .leading))
                        
                        // 2. Custom Profiles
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
                                    editingProfileInitialTab = .profile
                                    editingProfile = profile
                                },
                                onDelete: {
                                    withAnimation {
                                        deleteProfile(profile)
                                    }
                                },
                                onSync: {
                                    Task {
                                        await syncProfileFromDock(profile)
                                    }
                                }
                            )
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                        }
                    }
                }
                .opacity(animateIn ? 1 : 0)
                .offset(y: animateIn ? 0 : 20)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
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
                            .fill(activeProfile.tintColor.opacity(0.15))
                            .stroke(activeProfile.tintColor.opacity(0.3), lineWidth: 0.5)
                    )
                } else {
                    Text("Default Dock")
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
                            .foregroundStyle(.secondary)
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
                    
                    Image(systemName: morphEngine.wifiMonitor.isConnected ? "wifi" : "wifi.slash")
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
                
                if morphEngine.wifiMonitor.needsLocationPermission {
                    Button {
                        if morphEngine.wifiMonitor.isLocationDenied {
                            morphEngine.wifiMonitor.openLocationSettings()
                        } else {
                            morphEngine.wifiMonitor.requestLocationAccessIfNeeded()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: morphEngine.wifiMonitor.isLocationDenied ? "location.slash.fill" : "location.fill")
                            Text(morphEngine.wifiMonitor.isLocationDenied ? "Location Settings" : "Allow Location")
                        }
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.orange.opacity(0.15)))
                    }
                    .buttonStyle(.plain)
                    .help("Location permission is required by macOS to read your Wi-Fi SSID")
                }
                
                // Refresh Button
                Button {
                    Task {
                        await morphEngine.wifiMonitor.updateCurrentNetwork()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if morphEngine.wifiMonitor.isScanning {
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 8, height: 8)
                            Text("Scanning...")
                        } else {
                            Image(systemName: "arrow.clockwise")
                            Text("Refresh Network")
                        }
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.secondary.opacity(0.1)))
                }
                .buttonStyle(.plain)
                .disabled(morphEngine.wifiMonitor.isScanning)
                .help("Refresh Wi-Fi Scan")
                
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
    // MARK: - Default Profile Card
    private var defaultProfileCard: some View {
        // Active if NO custom profile is active
        let isActive = profiles.allSatisfy { !$0.isActive }
        let color = Color.gray
        
        return VStack(alignment: .leading, spacing: 6) {
            // Header
            HStack(spacing: 12) {
                // Icon
                ZStack {
                    // Invisible placeholder for max size
                    Circle()
                        .fill(Color.clear)
                        .frame(width: 52, height: 52)
                        
                    if isActive {
                        Circle()
                            .fill(color.opacity(0.2))
                            .frame(width: 52, height: 52)
                        .transition(.scale.combined(with: .opacity))
                    }
                    
                    Circle()
                        .fill(color.gradient)
                        .frame(width: 44, height: 44)
                        .shadow(color: color.opacity(isActive ? 0.6 : 0.3), radius: isActive ? 16 : 4, y: 2)
                    
                    Image(systemName: "macwindow")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Default Dock")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(isActive ? color : .primary)
                    }
                }
                
                Spacer()
                
                if isActive {
                    HStack(spacing: 12) {
                        // Sync Date
                        if let lastBackup = morphEngine.dockManager.lastBackupDate {
                            HStack(spacing: 4) {
                                Image(systemName: "clock")
                                    .font(.system(size: 9))
                                Text("\(lastBackup.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.system(size: 9, weight: .medium))
                            }
                            .foregroundStyle(.secondary)
                        }
                        
                        // Sync Button (Only when active)
                        Button {
                            Task {
                                await morphEngine.syncDefaultProfile(forceReload: true)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if morphEngine.isMorphing {
                                    ProgressView()
                                        .controlSize(.small)
                                        .frame(width: 8, height: 8)
                                    Text("Syncing...")
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                    Text("Sync Dock")
                                    HelpTooltip(text: "Updates the Default profile with your current macOS Dock layout")
                                        .padding(.leading, 2)
                                }
                            }
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(.quaternary))
                        }
                        .buttonStyle(.plain)
                        .disabled(morphEngine.isMorphing)
                        .help("Update default profile with current dock layout")
                        
                        // Active Indicator (Static)
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .font(.system(size: 28))
                            .foregroundStyle(color)
                            .opacity(0.8)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                } else {
                    Button {
                        Task {
                            await morphEngine.restoreOriginalDock()
                        }
                    } label: {
                        Image(systemName: "arrow.turn.down.right")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(color))
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            
            Spacer()
            Spacer()
            
            // Capabilities (Fixed)
            HStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "globe")
                        .font(.system(size: 9, weight: .bold))
                    Text("System Default")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(color)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(color.opacity(0.12))
                        .stroke(color.opacity(0.2), lineWidth: 0.5)
                )
                

            }
        }
        .padding(20)
//        .frame(height: 160)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if !isActive {
                Task {
                    await morphEngine.restoreOriginalDock()
                }
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 5)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(isActive ? color : .clear, lineWidth: isActive ? 2 : 0)
                }
        }
        .animation(.easeInOut(duration: 0.35), value: isActive)
    }
    
    // MARK: - Profiles List View
    var profilesListView: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("Profiles")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                    
                    Text("\(profiles.count)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.accentColor.gradient))
                    
                    Spacer()
                    
                    Button {
                        addNewProfile()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 12))
                            Text("New Profile")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.accentColor.opacity(0.1))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Create new profile")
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
                            editingProfileInitialTab = .profile
                            editingProfile = profile
                        },
                        onDelete: {
                            withAnimation {
                                deleteProfile(profile)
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
            .padding(.horizontal, 20)
            .padding(.top, 0)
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
        .alert("First Profile Creation", isPresented: $showingFirstProfileWarning) {
            Button("Proceed & Backup Dock", role: .none) {
                // User confirmed, now create the profile
                createFirstProfile()
            }
            Button("Cancel", role: .cancel) {
                pendingNewProfile = nil
            }
        } message: {
            Text("Before creating your first profile, Morph will backup your current Dock layout as 'Default'.\n\nDon't forget to sync your Dock from the Dashboard later if you make changes outside of Morph.")
        }
    }
    
    // MARK: - Helper Functions
    
    private func deleteProfile(_ profile: DockProfile) {
        if profiles.count <= 1 {
            Task {
                await morphEngine.restoreOriginalDock()
            }
        }
        modelContext.delete(profile)
    }
    
    /// Sync a specific profile with the current Dock layout
    @MainActor
    private func syncProfileFromDock(_ profile: DockProfile) async {
        morphEngine.statusMessage = "Updating \(profile.name)..."
        
        // Restart Dock to flush pending changes to disk
        morphEngine.dockManager.restartDock()
        
        // Wait for relaunch
        try? await Task.sleep(for: .seconds(2.5))
        
        // Get current apps (Persisting Order)
        let currentBundleIDs = morphEngine.dockManager.getCurrentPersistentApps()
        
        if !currentBundleIDs.isEmpty {
            // Refresh installed apps list just in case
            let installed = morphEngine.dockManager.getInstalledApps()
            
            var newApps: [DockAppEntry] = []
            
            for id in currentBundleIDs {
                // Find matching app in installed list
                if let app = installed.first(where: { $0.bundleIdentifier == id }) {
                    newApps.append(app)
                }
            }
            
            // Update profile apps
            withAnimation {
                profile.apps = newApps
                profile.lastSyncedAt = Date()
            }
            
            // Save context explicitly just to be safe
            try? modelContext.save()
            
            morphEngine.statusMessage = "\(profile.name) updated!"
            print("🦎 [Sync] Updated profile \(profile.name) with \(newApps.count) apps from Dock")
        } else {
            morphEngine.statusMessage = "Could not read from Dock"
        }
    }
    
    /// Add a new empty profile
    private func addNewProfile() {
        let newProfile = DockProfile(
            name: "New Profile",
            environment: .custom,
            wifiNetworkNames: [],
            apps: [] // Ensure apps array is initialized
        )
        newProfile.tintColor = .blue
        // If this is the absolute first profile, warn the user and backup current dock
        if profiles.isEmpty {
            pendingNewProfile = newProfile
            showingFirstProfileWarning = true
        } else {
            // Normal creation
            startEditingNewProfile(newProfile)
        }
    }
    
    /// Called after user confirms the warning
    private func createFirstProfile() {
        guard let profile = pendingNewProfile else { return }
        
        Task {
            // 1. Force backup current dock state
            // Restart dock to ensure everything is flushed? Ideally yes.
            // But maybe too aggressive? Let's just save.
            print("🦎 [First Profile] Backing up current dock state...")
            morphEngine.dockManager.saveOriginalBackup()
            morphEngine.dockManager.hasOriginalBackup = true // Ensure state is updated
            
            // 2. Now open editor
            await MainActor.run {
                startEditingNewProfile(profile)
                pendingNewProfile = nil
            }
        }
    }
    
    private func startEditingNewProfile(_ profile: DockProfile) {
        isNewProfile = true
        editingProfile = profile
        editingProfileInitialTab = .apps
    }

}

#Preview {
    ContentView(morphEngine: MorphEngine(), appSettings: AppSettings())
        .modelContainer(for: DockProfile.self, inMemory: true)
}
