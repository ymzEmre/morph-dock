//
//  WiFiMonitor.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import Foundation
import AppKit
import CoreWLAN
import CoreLocation
import Network

// MARK: - Wi-Fi Monitor
/// Monitors the current Wi-Fi network and notifies observers when it changes.
/// Uses CoreWLAN with CoreLocation authorization for SSID access (required since macOS 14+).
/// Uses NWPathMonitor for real-time network change events.
@Observable
final class WiFiMonitor: NSObject {
    
    // MARK: - Properties
    var currentSSID: String = "Scanning..."
    var isConnected: Bool = false
    var isScanning: Bool = false
    var locationAuthStatus: String = "Not Determined"
    var needsLocationPermission: Bool = false
    var isLocationDenied: Bool = false
    
    private var timer: Timer?
    private var pathMonitor: NWPathMonitor?
    private let monitorQueue = DispatchQueue(label: "com.morph.network-monitor")
    private let pollingInterval: TimeInterval = 5.0
    private let locationManager = CLLocationManager()
    private var locationAuthorized = false
    private var isPathSatisfied: Bool = false
    private var isWiFiPath: Bool = false
    private var isRefreshing: Bool = false
    
    var onNetworkChanged: ((String) -> Void)?
    
    // MARK: - Initialization
    override init() {
        super.init()
        locationManager.delegate = self
        let status = locationManager.authorizationStatus
        updateAuthorizationState(status, requestIfNotDetermined: false, refreshNetwork: false)
        startMonitoring()
        Task { @MainActor [weak self] in
            await self?.refreshNetworkInBackground(triggerCallback: false)
        }
    }
    
    deinit {
        stopMonitoring()
    }
    
    // MARK: - Location Authorization (needed for SSID access)
    
    func requestLocationAccessIfNeeded() {
        let status = locationManager.authorizationStatus
        updateAuthorizationState(status, requestIfNotDetermined: true)
    }
    
    func refreshAuthorizationAndNetwork() {
        let status = locationManager.authorizationStatus
        updateAuthorizationState(status, requestIfNotDetermined: false, refreshNetwork: false)
        Task { @MainActor [weak self] in
            await self?.refreshNetworkInBackground(triggerCallback: true)
        }
    }
    
    func openLocationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
            NSWorkspace.shared.open(url)
        }
    }
    
    private func updateAuthorizationState(
        _ status: CLAuthorizationStatus,
        requestIfNotDetermined: Bool,
        refreshNetwork: Bool = true
    ) {
        switch status {
        case .notDetermined:
            locationAuthorized = false
            isLocationDenied = false
            if requestIfNotDetermined {
                locationAuthStatus = "Requesting..."
                // Request location access — needed for CoreWLAN SSID on macOS 14+
                locationManager.requestWhenInUseAuthorization()
            } else {
                locationAuthStatus = "Not Determined"
            }
            
        case .authorizedAlways, .authorized:
            locationAuthStatus = "Authorized"
            locationAuthorized = true
            isLocationDenied = false
            needsLocationPermission = false
            
        case .denied:
            locationAuthStatus = "Denied"
            locationAuthorized = false
            isLocationDenied = true
            
        case .restricted:
            locationAuthStatus = "Restricted"
            locationAuthorized = false
            isLocationDenied = true
            
        @unknown default:
            locationAuthStatus = "Unknown"
            locationAuthorized = false
            isLocationDenied = false
        }
        
        if refreshNetwork {
            Task { @MainActor [weak self] in
                await self?.refreshNetworkInBackground(triggerCallback: true)
            }
        }
    }
    
    // MARK: - Monitoring
    func startMonitoring() {
        // 1. NWPathMonitor for instant network change detection
        setupPathMonitor()
        
        // 2. Polling as a safety net (every 5 seconds)
        timer = Timer.scheduledTimer(withTimeInterval: pollingInterval, repeats: true) { [weak self] _ in
            self?.checkForNetworkChange()
        }
    }
    
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        pathMonitor?.cancel()
        pathMonitor = nil
    }
    
    /// Setup NWPathMonitor for real-time network path changes
    private func setupPathMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let satisfied = (path.status == .satisfied)
            let wifi = path.usesInterfaceType(.wifi)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPathSatisfied = satisfied
                self.isWiFiPath = wifi
                try? await Task.sleep(for: .seconds(1.0))
                self.checkForNetworkChange()
            }
        }
        monitor.start(queue: monitorQueue)
        pathMonitor = monitor
    }
    
    // MARK: - Network Detection
    
    /// Trigger a manual update (async for UI)
    func updateCurrentNetwork() async {
        isScanning = true
        if locationManager.authorizationStatus == .notDetermined {
            updateAuthorizationState(.notDetermined, requestIfNotDetermined: true, refreshNetwork: false)
        }
        // Small delay so user sees scanning feedback
        try? await Task.sleep(for: .seconds(0.8))
        await refreshNetworkInBackground(triggerCallback: true)
        isScanning = false
    }
    
    // Internal async refresh trigger
    func _updateCurrentNetworkSync() {
        Task { @MainActor [weak self] in
            await self?.refreshNetworkInBackground(triggerCallback: false)
        }
    }
    
    private func checkForNetworkChange() {
        Task { @MainActor [weak self] in
            await self?.refreshNetworkInBackground(triggerCallback: true)
        }
    }
    
    private func refreshNetworkInBackground(triggerCallback: Bool) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        
        let previousSSID = currentSSID
        let satisfied = isPathSatisfied
        let wifi = isWiFiPath
        
        let resolved = await Task.detached(priority: .utility) {
            Self.resolveNetworkState(isPathSatisfied: satisfied, isWiFiPath: wifi)
        }.value
        
        currentSSID = resolved.ssid
        isConnected = resolved.connected
        needsLocationPermission = resolved.needsLocation
        
        if currentSSID != previousSSID {
            print("🦎 [WiFi] Network changed: \(previousSSID) → \(currentSSID)")
            if triggerCallback && isConnected && !needsLocationPermission {
                onNetworkChanged?(currentSSID)
            }
        }
    }
    
    nonisolated private static func resolveNetworkState(
        isPathSatisfied: Bool,
        isWiFiPath: Bool
    ) -> (ssid: String, connected: Bool, needsLocation: Bool) {
        if let ssid = getSSIDViaCoreWLAN() {
            return (ssid, true, false)
        }
        if let ssid = getSSIDViaShellCommand() {
            return (ssid, true, false)
        }
        if isWiFiAssociated(isWiFiPath: isWiFiPath) {
            return ("Wi-Fi (Location Required)", true, true)
        }
        if isPathSatisfied || checkAnyNetworkConnection() {
            return ("Connected (non-Wi-Fi)", true, false)
        }
        return ("No Network", false, false)
    }
    
    // MARK: - SSID Detection Methods
    
    nonisolated private static func getActiveWiFiInterface() -> CWInterface? {
        let client = CWWiFiClient.shared()
        if let primary = client.interface(),
           !(primary.ssid()?.isEmpty ?? true) || primary.wlanChannel() != nil {
            return primary
        }
        if let interfaces = client.interfaces() {
            if let active = interfaces.first(where: { !($0.ssid()?.isEmpty ?? true) || $0.wlanChannel() != nil }) {
                return active
            }
        }
        return client.interface()
    }
    
    /// Get SSID via CoreWLAN — needs Location Services on macOS 14+
    nonisolated private static func getSSIDViaCoreWLAN() -> String? {
        guard let interface = getActiveWiFiInterface() else { return nil }
        guard let ssid = interface.ssid(), !ssid.isEmpty else { return nil }
        return ssid
    }
    
    nonisolated private static func isWiFiAssociated(isWiFiPath: Bool) -> Bool {
        if isWiFiPath {
            return true
        }
        if let iface = getActiveWiFiInterface(), iface.powerOn() {
            return iface.wlanChannel() != nil || iface.rssiValue() != 0 || iface.serviceActive()
        }
        return false
    }
    
    /// Get SSID via `networksetup` or `ipconfig` command
    nonisolated private static func getSSIDViaShellCommand() -> String? {
        let ifaceName = getActiveWiFiInterface()?.interfaceName ?? "en0"
        
        if let result = runCommand("/usr/sbin/networksetup", arguments: ["-getairportnetwork", ifaceName]) {
            let prefix = "Current Wi-Fi Network: "
            if result.hasPrefix(prefix) {
                let networkName = String(result.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !networkName.isEmpty
                    && !networkName.contains("not associated")
                    && !networkName.contains("<redacted>") {
                    return networkName
                }
            }
        }
        
        if let summary = runCommand("/usr/sbin/ipconfig", arguments: ["getsummary", ifaceName]) {
            for line in summary.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("SSID : ") {
                    let networkName = String(trimmed.dropFirst("SSID : ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !networkName.isEmpty && !networkName.contains("<redacted>") {
                        return networkName
                    }
                }
            }
        }
        
        return nil
    }
    
    /// Check if there's any network connection (including Ethernet)
    nonisolated private static func checkAnyNetworkConnection() -> Bool {
        let ifaceName = getActiveWiFiInterface()?.interfaceName ?? "en0"
        if let output = runCommand("/sbin/ifconfig", arguments: [ifaceName]) {
            return output.contains("status: active")
        }
        return false
    }
    
    /// Run a shell command and return stdout (drains stdout before waitUntilExit to prevent pipe deadlock)
    nonisolated private static func runCommand(_ path: String, arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }
    
    // MARK: - Known Networks
    
    /// Get list of previously connected Wi-Fi networks using networksetup command
    func getKnownNetworks() -> [String] {
        let ifaceName = Self.getActiveWiFiInterface()?.interfaceName ?? "en0"
        guard let output = Self.runCommand("/usr/sbin/networksetup", arguments: ["-listpreferredwirelessnetworks", ifaceName]) else {
            return []
        }
        
        let lines = output.components(separatedBy: "\n")
        var networks: [String] = []
        
        // First line is "Preferred networks on enX:", skip it
        for line in lines.dropFirst() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty {
                networks.append(trimmed)
            }
        }
        
        // Put current SSID at the top if connected
        if isConnected && !needsLocationPermission && currentSSID != "No Network" && currentSSID != "Scanning..." {
            networks.removeAll { $0 == currentSSID }
            networks.insert(currentSSID, at: 0)
        }
        
        return networks
    }
}

// MARK: - CLLocationManagerDelegate
extension WiFiMonitor: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            self?.updateAuthorizationState(status, requestIfNotDetermined: false)
        }
    }
}
