//
//  ProfileEditorView.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ProfileEditorView: View {
    @Bindable var profile: DockProfile
    let dockManager: DockManager
    let wifiMonitor: WiFiMonitor
    var initialTab: EditorTab = .apps
    let onDismiss: (Bool, Bool) -> Void // (saved, requiresDockUpdate)
    let onDelete: () -> Void
    
    @State private var showingDeleteConfirmation = false
    
    @State private var newWifiName: String = ""
    @State private var isManualWifiEntryEnabled: Bool = false
    @State private var knownNetworks: [String] = []
    @State private var showingNetworkPicker = false
    @State private var selectedApps: Set<String> = []
    @State private var initialAppIDs: Set<String> = [] // To track changes
    @State private var installedApps: [DockAppEntry] = []
    @State private var searchQuery: String = ""
    @State private var wifiSearchQuery: String = ""
    @State private var selectedTab: EditorTab = .apps
    @State private var isSyncingDock: Bool = false
    @State private var draggedApp: DockAppEntry? // For drag & drop reordering
    
    enum EditorTab: String, CaseIterable {
        case apps = "Apps"
        case wifi = "Networks"
        case profile = "Profile"
    }
    
    var filteredApps: [DockAppEntry] {
        if searchQuery.isEmpty {
            return installedApps
        }
        return installedApps.filter {
            $0.name.localizedCaseInsensitiveContains(searchQuery)
        }
    }
    
    /// Apps currently selected (for the "Current Dock Apps" section)
    /// Using profile.apps directly ensures we respect the saved order
    var currentSelectedApps: [DockAppEntry] {
        profile.apps
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            editorHeader
            
            Divider()
                .opacity(0.3)
            
            // Tab Picker
            Picker("", selection: $selectedTab) {
                ForEach(EditorTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            
            // Content
            ScrollView {
                switch selectedTab {
                case .apps:
                    appsSection
                case .wifi:
                    wifiSection
                case .profile:
                    settingsSection
                }
            }
            
            Divider()
                .opacity(0.3)
            
            // Footer
            editorFooter
        }
        .frame(width: 500, height: 600)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onAppear {
            selectedTab = initialTab
            installedApps = dockManager.getInstalledApps()
            selectedApps = Set(profile.apps.map { $0.bundleIdentifier })
            initialAppIDs = selectedApps
            knownNetworks = wifiMonitor.getKnownNetworks()
            
            // Start monitoring Dock plist changes
            dockManager.startMonitoringDock {
                // If plist changes, update selected apps?
                // Only if user hasn't made manual changes? Or just notify?
                // Let's silently update if the change came from outside
                let current = Set(dockManager.getCurrentPersistentApps())
                if !current.isEmpty {
                    // Start animation
                    withAnimation {
                        // Merge or replace? User asked for sync.
                        // Let's be careful not to overwrite user's work blindly.
                        // But user said "sync calissin" (sync should work).
                        // Let's replace ONLY IF the list is significantly different to avoid loops
                        if selectedApps != current {
                            print("🦎 [Editor] Detected Dock change, updating selection...")
                            selectedApps = current
                        }
                    }
                }
            }
        }
        .onDisappear {
            dockManager.stopMonitoringDock()
        }
    }
    
    // MARK: - Header
    var editorHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(profile.tintColor.gradient)
                    .frame(width: 36, height: 36)
                
                Image(systemName: profile.environment.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Edit Profile")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                
                Text(profile.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button(action: { onDismiss(false, false) }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(20)
    }
    
    // MARK: - Apps Section
    var appsSection: some View {
        VStack(spacing: 12) {
            
            GeometryReader { proxy in
                HStack(spacing: 12) {
                    // Search (75%)
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        
                        TextField("Search apps...", text: $searchQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                    }
                    .padding(.horizontal, 10)
                    .frame(maxHeight: .infinity)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(.quaternary.opacity(0.4))
                    }
                    .frame(width: (proxy.size.width - 12) * 0.75)
                    
                    // Sync from Dock Button (25%)
                    Button {
                        importFromDock()
                    } label: {
                        HStack(spacing: 4) {
                            if isSyncingDock {
                                ProgressView()
                                    .controlSize(.small)
                                    .frame(width: 10, height: 10)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 11))
                            }
                            
                            Text("Sync")
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                
                            HelpTooltip(text: "Updates this profile with your current macOS Dock layout")
                                .padding(.leading, 1)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.blue.opacity(0.2), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isSyncingDock)
                    .help("Restarts Dock to capture current layout and order")
                    .frame(width: (proxy.size.width - 12) * 0.25)
                }
            }
            .frame(height: 32)
            .padding(.horizontal, 20)
            
            // Current apps (based on selectedApps)
            if !currentSelectedApps.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Current Dock Apps (\(currentSelectedApps.count))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                    
                    LazyVGrid(columns: [
                        GridItem(.adaptive(minimum: 70))
                    ], spacing: 8) {
                        ForEach(profile.apps) { app in
                            appChip(app: app, isSelected: true)
                                .onDrag {
                                    self.draggedApp = app
                                    return NSItemProvider(object: app.bundleIdentifier as NSString)
                                }
                                .onDrop(of: [UTType.text], delegate: AppDragDelegate(item: app, apps: $profile.apps, draggedItem: $draggedApp))
                        }
                    }
                    .padding(.horizontal, 20)
                    .animation(.spring(response: 0.3), value: profile.apps)
                }
            }
            
            Divider()
                .padding(.horizontal, 20)
                .opacity(0.3)
            
            // Available apps
            VStack(alignment: .leading, spacing: 8) {
                Text("Available Apps")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                
                LazyVGrid(columns: [
                    GridItem(.adaptive(minimum: 70))
                ], spacing: 8) {
                    ForEach(filteredApps) { app in
                        appChip(app: app, isSelected: selectedApps.contains(app.bundleIdentifier))
                    }
                }
                .padding(.horizontal, 20)
            }
            
            Spacer(minLength: 20)
        }
    }
    
    // MARK: - Drag Delegate
    struct AppDragDelegate: DropDelegate {
        let item: DockAppEntry
        @Binding var apps: [DockAppEntry]
        @Binding var draggedItem: DockAppEntry?
        
        func dropEntered(info: DropInfo) {
            guard let draggedItem,
                  draggedItem.id != item.id,
                  let from = apps.firstIndex(where: { $0.id == draggedItem.id }),
                  let to = apps.firstIndex(where: { $0.id == item.id })
            else { return }
            
            if apps[to].id != draggedItem.id {
                withAnimation {
                    let fromApp = apps.remove(at: from)
                    apps.insert(fromApp, at: to)
                }
            }
        }
        
        func dropUpdated(info: DropInfo) -> DropProposal? {
            return DropProposal(operation: .move)
        }
        
        func performDrop(info: DropInfo) -> Bool {
            self.draggedItem = nil
            return true
        }
    }
    
    func appChip(app: DockAppEntry, isSelected: Bool) -> some View {
        Button {
            toggleApp(app)
        } label: {
            VStack(spacing: 4) {
                if let icon = getAppIcon(path: app.path) {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 32, height: 32)
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                }
                
                Text(app.name)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(width: 70, height: 64)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? profile.tintColor.opacity(0.15) : .clear)
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isSelected ? profile.tintColor.opacity(0.4) : Color.clear, lineWidth: 1)
                    }
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.green)
                        .offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Wi-Fi Section
    var wifiSection: some View {
        VStack(spacing: 16) {
            wifiSectionHeader
            wifiKnownNetworksPicker
            wifiManualEntry
            wifiCurrentNetworks
            wifiEmptyState
            Spacer(minLength: 20)
        }
        .padding(.top, 8)
    }
    
    private var wifiSectionHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Associated Wi-Fi Networks")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
            
            Text("This profile will automatically activate when connected to any of these networks.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
    }
    
    private var wifiKnownNetworksPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pick from saved networks")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 20)
            
            // Search Input
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                
                TextField("Search saved networks...", text: $wifiSearchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                
                if !wifiSearchQuery.isEmpty {
                    Button {
                        wifiSearchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.quaternary.opacity(0.3))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 4)
            
            if knownNetworks.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 12))
                        .foregroundStyle(.orange)
                    Text("No saved networks found")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.quaternary.opacity(0.3))
                }
                .padding(.horizontal, 20)
            } else if availableKnownNetworks.isEmpty && !wifiSearchQuery.isEmpty {
                 Text("No networks match \"\(wifiSearchQuery)\"")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(availableKnownNetworks, id: \.self) { network in
                            knownNetworkChip(network)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }
    
    /// Known networks not yet added to the profile, optionally filtered by search
    private var availableKnownNetworks: [String] {
        let notAdded = knownNetworks.filter { !profile.wifiNetworkNames.contains($0) }
        
        if wifiSearchQuery.isEmpty {
            return notAdded
        }
        
        return notAdded.filter {
            $0.localizedCaseInsensitiveContains(wifiSearchQuery)
        }
    }
    
    private func knownNetworkChip(_ network: String) -> some View {
        let isCurrent = network == wifiMonitor.currentSSID
        
        return Button {
            addKnownNetwork(network)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .bold))
                Image(systemName: isCurrent ? "wifi" : "wifi.circle")
                    .font(.system(size: 11, weight: .semibold))
                Text(network)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(isCurrent ? .white : profile.tintColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                ZStack {
                    if isCurrent {
                        Capsule().fill(profile.tintColor.gradient)
                    } else {
                        Capsule().fill(profile.tintColor.opacity(0.1))
                    }
                    Capsule().stroke(profile.tintColor.opacity(0.25), lineWidth: 0.5)
                }
            }
        }
        .buttonStyle(.plain)
    }
    
    private var wifiManualEntry: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Toggle(isOn: Binding(
                    get: { isManualWifiEntryEnabled },
                    set: { newValue in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            isManualWifiEntryEnabled = newValue
                            if !newValue {
                                newWifiName = ""
                            }
                        }
                    }
                )) {
                    Text("Enter Wi-Fi network manually")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .toggleStyle(.switch)
                .tint(profile.tintColor)
                .controlSize(.mini)
                .fixedSize()
                
                Spacer()
            }
            .padding(.horizontal, 20)
            
            if isManualWifiEntryEnabled {
                HStack(spacing: 8) {
                    Image(systemName: "character.cursor.ibeam")
                        .font(.system(size: 14))
                        .foregroundStyle(profile.tintColor)
                    
                    TextField("Enter Wi-Fi network name (SSID)", text: $newWifiName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .onSubmit { addWifiNetwork() }
                    
                    Button(action: addWifiNetwork) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(profile.tintColor)
                    }
                    .buttonStyle(.plain)
                    .disabled(newWifiName.isEmpty)
                }
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.quaternary.opacity(0.5))
                }
                .padding(.horizontal, 20)
            }
        }
    }
    
    @ViewBuilder
    private var wifiCurrentNetworks: some View {
        if !profile.wifiNetworkNames.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Assigned networks (\(profile.wifiNetworkNames.count))")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 20)
                
                VStack(spacing: 6) {
                    ForEach(profile.wifiNetworkNames, id: \.self) { network in
                        wifiNetworkRow(network)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }
    
    private func wifiNetworkRow(_ network: String) -> some View {
        HStack {
            Image(systemName: "wifi")
                .font(.system(size: 13))
                .foregroundStyle(profile.tintColor)
            
            Text(network)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
            
            if network == wifiMonitor.currentSSID {
                Text("Connected")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.green.opacity(0.12)))
            }
            
            Spacer()
            
            Button {
                removeWifiNetwork(network)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.red.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(profile.tintColor.opacity(0.06))
        }
    }
    
    @ViewBuilder
    private var wifiEmptyState: some View {
        if profile.wifiNetworkNames.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "wifi.slash")
                    .font(.system(size: 28))
                    .foregroundStyle(.quaternary)
                
                Text("No networks assigned")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                
                Text("This profile acts as a fallback for unknown networks")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
    }
    
    // MARK: - Settings Section
    var settingsSection: some View {
        VStack(spacing: 16) {
            // Profile Name
            VStack(alignment: .leading, spacing: 6) {
                Text("Profile Name")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                
                TextField("Profile name", text: $profile.name)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13))
            }
            .padding(.horizontal, 20)
            
            // Profile Color
            VStack(alignment: .leading, spacing: 6) {
                Text("Profile Color")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                
                HStack(spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(displayColors, id: \.self) { color in
                                Circle()
                                    .fill(color.gradient)
                                    .frame(width: 24, height: 24)
                                    .overlay {
                                        if isSameColor(color, profile.tintColor) {
                                            Circle()
                                                .strokeBorder(Color.white, lineWidth: 2)
                                                .shadow(radius: 1)
                                        }
                                    }
                                    .onTapGesture {
                                        withAnimation {
                                            profile.tintColor = color
                                        }
                                    }
                            }
                        }
                    }
                }
                .padding(10)
            }
            .padding(.horizontal, 20)
            
            Divider()
                .padding(.horizontal, 20)
                .opacity(0.3)
            
            // Delete Profile Button
            Button(role: .destructive) {
                showingDeleteConfirmation = true
            } label: {
                HStack {
                    Image(systemName: "trash")
                    Text("Delete Profile")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.red.opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)
            .padding(.horizontal, 20)
            .confirmationDialog("Are you sure you want to delete this profile?", isPresented: $showingDeleteConfirmation) {
                Button("Delete Profile", role: .destructive) {
                    onDelete()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This action cannot be undone.")
            }
            
            Spacer(minLength: 20)
        }
        .padding(.top, 8)
    }
    
    // MARK: - Footer
    var editorFooter: some View {
        HStack {
            Spacer()
            
            Button("Cancel") {
                onDismiss(false, false)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            
            Button("Save") {
                saveChanges()
            }
            .buttonStyle(.borderedProminent)
            .tint(profile.tintColor)
        }
        .padding(20)
    }
    
    // MARK: - Helpers
    
    private let displayColors: [Color] = [
        .blue, .purple, .cyan, .green, .mint, .orange, .yellow, .red, .pink, .indigo, .brown, .gray
    ]
    
    private func isSameColor(_ c1: Color, _ c2: Color) -> Bool {
        c1.toHex() == c2.toHex()
    }
    
    private func toggleApp(_ app: DockAppEntry) {
        if selectedApps.contains(app.bundleIdentifier) {
            selectedApps.remove(app.bundleIdentifier)
            // Remove from profile (preserving order of others)
            if let index = profile.apps.firstIndex(where: { $0.bundleIdentifier == app.bundleIdentifier }) {
                profile.apps.remove(at: index)
            }
        } else {
            selectedApps.insert(app.bundleIdentifier)
            // Append to end
            profile.apps.append(app)
        }
    }
    
    // Import current persistent apps from Dock (Preserving Order)
    private func importFromDock() {
        isSyncingDock = true
        
        // Force Dock to write to disk
        dockManager.restartDock()
        
        // Wait and read
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            let currentBundleIDs = dockManager.getCurrentPersistentApps()
            
            withAnimation {
                if !currentBundleIDs.isEmpty {
                    selectedApps = Set(currentBundleIDs)
                    
                    var newApps: [DockAppEntry] = []
                    // Reconstruct app list based on Dock order
                    for id in currentBundleIDs {
                        if let app = installedApps.first(where: { $0.bundleIdentifier == id }) {
                            newApps.append(app)
                        }
                    }
                    
                    if !newApps.isEmpty {
                        profile.apps = newApps
                    }
                }
                isSyncingDock = false
            }
        }
    }
    
    // Move app in the list (Reordering)
    private func moveApp(from sourceID: String, to destinationID: String) -> Bool {
        guard let fromIndex = profile.apps.firstIndex(where: { $0.bundleIdentifier == sourceID }),
              let toIndex = profile.apps.firstIndex(where: { $0.bundleIdentifier == destinationID }),
              fromIndex != toIndex else { return false }
        
        withAnimation {
            let item = profile.apps.remove(at: fromIndex)
            profile.apps.insert(item, at: toIndex)
        }
        return true
    }
    
    private func addWifiNetwork() {
        guard !newWifiName.isEmpty else { return }
        if !profile.wifiNetworkNames.contains(newWifiName) {
            profile.wifiNetworkNames.append(newWifiName)
        }
        newWifiName = ""
    }
    
    private func addKnownNetwork(_ network: String) {
        if !profile.wifiNetworkNames.contains(network) {
            withAnimation(.spring(response: 0.3)) {
                profile.wifiNetworkNames.append(network)
            }
        }
    }
    
    private func removeWifiNetwork(_ name: String) {
        profile.wifiNetworkNames.removeAll { $0 == name }
    }
    
    private func saveChanges() {
        // Track whether apps count or order changed
        var appsChanged = (selectedApps != initialAppIDs)
        
        // Ensure profile.apps contains exactly the items in selectedApps, preserving the custom order
        // First, remove any apps that are no longer selected
        profile.apps.removeAll(where: { !selectedApps.contains($0.bundleIdentifier) })
        
        // Next, add any newly selected apps that aren't already in profile.apps
        let existingIDs = Set(profile.apps.map { $0.bundleIdentifier })
        let newIDs = selectedApps.subtracting(existingIDs)
        
        for appID in newIDs {
            if let appToAdd = installedApps.first(where: { $0.bundleIdentifier == appID }) {
                profile.apps.append(appToAdd)
            }
        }
        
        // Check if the order changed (even if the Set of IDs is the same)
        // Since we don't have the original array stored locally, we'll assume that if 
        // dragging happened or we reached here, the view handles order check.
        // Actually, just returning appsChanged = true is safest if we suspect order changed,
        // but let's just force update if the count/items changed for now, or assume 
        // any save might have reordered. It's safer to just set appsChanged = true 
        // if the user hits save on the apps tab and dragging occurred, but without state we
        // can just always update if they click save, or check if array isn't exactly matching.
        // To be completely robust, we'll always trigger true since the user explicitly clicked Save.
        // But let's check:
        appsChanged = true
        
        profile.updatedAt = Date()
        
        // Save context
        try? profile.modelContext?.save()
        
        onDismiss(true, appsChanged)
    }
    
    private func getAppIcon(path: String) -> NSImage? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        return NSWorkspace.shared.icon(forFile: path)
    }
}
