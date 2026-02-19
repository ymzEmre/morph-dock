//
//  WiFiMonitor.swift
//  morph
//
//  Created by ymzEmre on 18.02.2026.
//

import Foundation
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
    var signalStrength: Int = 0
    var bssid: String?
    var locationAuthStatus: String = "Not Determined"
    
    private var timer: Timer?
    private var pathMonitor: NWPathMonitor?
    private let monitorQueue = DispatchQueue(label: "com.morph.network-monitor")
    private let pollingInterval: TimeInterval = 5.0
    private let locationManager = CLLocationManager()
    private var locationAuthorized = false
    
    var onNetworkChanged: ((String) -> Void)?
    
    // MARK: - Initialization
    override init() {
        super.init()
        locationManager.delegate = self
        requestLocationAccess()
        startMonitoring()
    }
    
    deinit {
        stopMonitoring()
    }
    
    // MARK: - Location Authorization (needed for SSID access)
    
    private func requestLocationAccess() {
        let status = locationManager.authorizationStatus
        handleAuthorizationStatus(status)
    }
    
    private func handleAuthorizationStatus(_ status: CLAuthorizationStatus) {
        switch status {
        case .notDetermined:
            locationAuthStatus = "Requesting..."
            // Request location access — needed for CoreWLAN SSID on macOS 14+
            locationManager.requestWhenInUseAuthorization()
            
        case .authorizedAlways:
            locationAuthStatus = "Authorized"
            locationAuthorized = true
            _updateCurrentNetworkSync()
            
        case .authorized:
            locationAuthStatus = "Authorized"
            locationAuthorized = true
            _updateCurrentNetworkSync()
            
        case .denied:
            locationAuthStatus = "Denied"
            locationAuthorized = false
            // Try shell fallback
            updateViaShellFallback()
            
        case .restricted:
            locationAuthStatus = "Restricted"
            locationAuthorized = false
            updateViaShellFallback()
            
        @unknown default:
            locationAuthStatus = "Unknown"
            locationAuthorized = false
            updateViaShellFallback()
        }
    }
    
    // MARK: - Monitoring
    func startMonitoring() {
        // 1. NWPathMonitor for instant network change detection
        setupPathMonitor()
        
        // 2. Polling as a safety net (every 3 seconds)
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self?.checkForNetworkChange()
            }
        }
        monitor.start(queue: monitorQueue)
        pathMonitor = monitor
    }
    
    // MARK: - Network Detection
    
    /// Trigger a manual update (async for UI)
    func updateCurrentNetwork() async {
        isScanning = true
        // Fake a small delay so user sees spinner
        try? await Task.sleep(for: .seconds(1.0))
        
        // 1. Try CoreWLAN (most reliable when Location Services authorized)
        if let ssid = getSSIDViaCoreWLAN() {
            currentSSID = ssid
            isConnected = true
            updateSignalStrength()
            print("🦎 [WiFi] CoreWLAN detected: \(ssid)")
            isScanning = false
            return
        }
        
        // 2. Fallback to shell command
        updateViaShellFallback()
        isScanning = false
    }
    
    // Internal synchronous update
    func _updateCurrentNetworkSync() {
        // 1. Try CoreWLAN
        if let ssid = getSSIDViaCoreWLAN() {
            currentSSID = ssid
            isConnected = true
            updateSignalStrength()
            return
        }
        // 2. Fallback
        updateViaShellFallback()
    }
    
    private func updateViaShellFallback() {
        if let ssid = getSSIDViaShellCommand() {
            currentSSID = ssid
            isConnected = true
            updateSignalStrength()
            print("🦎 [WiFi] Shell fallback detected: \(ssid)")
            return
        }
        
        // 3. Check if we're connected at all (Ethernet, etc.)
        if checkAnyNetworkConnection() {
            currentSSID = "Connected (non-Wi-Fi)"
            isConnected = true
            signalStrength = 100
            return
        }
        
        currentSSID = "No Network"
        isConnected = false
        signalStrength = 0
        bssid = nil
    }
    
    private func checkForNetworkChange() {
        let previousSSID = currentSSID
        
        // Try CoreWLAN first
        if let ssid = getSSIDViaCoreWLAN() {
            currentSSID = ssid
            isConnected = true
            updateSignalStrength()
        } else if let ssid = getSSIDViaShellCommand() {
            currentSSID = ssid
            isConnected = true
            updateSignalStrength()
        } else if checkAnyNetworkConnection() {
            currentSSID = "Connected (non-Wi-Fi)"
            isConnected = true
            signalStrength = 100
        } else {
            currentSSID = "No Network"
            isConnected = false
            signalStrength = 0
            bssid = nil
        }
        
        // Fire callback only on actual SSID change
        if currentSSID != previousSSID {
            print("🦎 [WiFi] Network changed: \(previousSSID) → \(currentSSID)")
            if isConnected {
                onNetworkChanged?(currentSSID)
            }
        }
    }
    
    // MARK: - SSID Detection Methods
    
    /// Get SSID via CoreWLAN — needs Location Services on macOS 14+
    private func getSSIDViaCoreWLAN() -> String? {
        guard let interface = CWWiFiClient.shared().interface() else { return nil }
        guard let ssid = interface.ssid(), !ssid.isEmpty else { return nil }
        return ssid
    }
    
    /// Get SSID via `networksetup` command
    private func getSSIDViaShellCommand() -> String? {
        // Try networksetup on en0
        if let result = runCommand("/usr/sbin/networksetup", arguments: ["-getairportnetwork", "en0"]) {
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
        return nil
    }
    
    /// Check if there's any network connection (including Ethernet)
    private func checkAnyNetworkConnection() -> Bool {
        if let output = runCommand("/sbin/ifconfig", arguments: ["en0"]) {
            return output.contains("status: active")
        }
        return false
    }
    
    /// Update signal strength from CoreWLAN
    private func updateSignalStrength() {
        guard let interface = CWWiFiClient.shared().interface() else {
            signalStrength = 50
            return
        }
        
        let rssi = interface.rssiValue()
        signalStrength = normalizeRSSI(rssi)
        bssid = interface.bssid()
    }
    
    /// Run a shell command and return stdout
    private func runCommand(_ path: String, arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }
    
    // MARK: - Helpers
    
    private func normalizeRSSI(_ rssi: Int) -> Int {
        if rssi == 0 { return 50 }
        if rssi <= -100 { return 0 }
        if rssi >= -30 { return 100 }
        return 2 * (rssi + 100)
    }
    
    var signalQuality: String {
        switch signalStrength {
        case 75...100: return "Excellent"
        case 50..<75: return "Good"
        case 25..<50: return "Fair"
        case 1..<25: return "Weak"
        default: return "No Signal"
        }
    }
    
    var signalIcon: String {
        if !isConnected { return "wifi.slash" }
        switch signalStrength {
        case 75...100: return "wifi"
        case 50..<75: return "wifi"
        case 25..<50: return "wifi.exclamationmark"
        case 1..<25: return "wifi.exclamationmark"
        default: return "wifi"
        }
    }
    
    // MARK: - Known Networks
    
    /// Get list of previously connected Wi-Fi networks using networksetup command
    func getKnownNetworks() -> [String] {
        guard let output = runCommand("/usr/sbin/networksetup", arguments: ["-listpreferredwirelessnetworks", "en0"]) else {
            return []
        }
        
        let lines = output.components(separatedBy: "\n")
        var networks: [String] = []
        
        // First line is "Preferred networks on en0:", skip it
        for line in lines.dropFirst() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty {
                networks.append(trimmed)
            }
        }
        
        // Put current SSID at the top if connected
        if isConnected && currentSSID != "No Network" && currentSSID != "Scanning..." {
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
        DispatchQueue.main.async {
            self.handleAuthorizationStatus(status)
        }
    }
}
