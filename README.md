# Morph Dock

A native macOS utility that automatically switches your Dock layout based on your connected Wi-Fi network.

**[Download MorphDock.dmg](https://drive.google.com/file/d/1xRXdqBaV1gtVHXnUVhLHEEwP0exkVqN7/view?usp=share_link)** · Requires macOS 26.1+

Built with SwiftUI, SwiftData, CoreWLAN, and AppKit, Morph Dock lets you maintain separate Dock app sets for different environments—such as Office, Home, or Cafe—and morphs your Dock automatically as you move between networks.

![Morph Dock](https://lh3.googleusercontent.com/d/1mczlGjZBr2agcyJhu0iRxDVmaDKuL1g8)

## Features

- **Wi-Fi-Based Profile Switching**: Monitors network changes in real time using `NWPathMonitor` and `CoreWLAN` and applies the matching Dock profile automatically.
- **Environment Profiles**: Organize apps into profiles (`Office`, `Home`, `Cafe`, `Custom`) with custom tint colors and one or more assigned Wi-Fi SSIDs. A `Cafe` profile with no assigned SSIDs acts as a catch-all fallback for unrecognized networks.
- **Switch Delay (Debounce)**: Configure a stability delay (`Instant`, `5s`, `10s`, `30s`, `1m`, `5m`, `10m`) before morphing to avoid rapid switching on unstable connections.
- **Automatic Dock Backup & Restore**: Backs up your original `com.apple.dock.plist` to `~/Library/Application Support/Morph/original_dock_backup.plist` before the first morph. Choose whether to restore your original Dock or keep the active profile when quitting.
- **Native Dock Overlay**: Optional floating `NSPanel` Dock overlay with configurable icon size, hover magnification, and auto-hide edge tracking.
- **Menu Bar & Gesture Controls**: Accessible from the macOS menu bar with optional Dock icon visibility, Launch at Login, and trackpad swipe support (swipe left to restore the original Dock, swipe right to cycle profiles).

## Requirements

- macOS 26.1 or later
- Xcode (to build from source)

## Permissions & Privacy

macOS requires Location Services authorization (`NSLocationWhenInUseUsageDescription`) to read the current Wi-Fi network name (SSID) via `CoreWLAN`. Morph Dock uses this permission solely to detect the connected Wi-Fi SSID and does not collect, store, or transmit GPS or physical location data.

## Installation

### Download (.dmg)

Download the latest release disk image and drag **Morph Dock** into your **Applications** folder:

- [Download MorphDock.dmg](https://drive.google.com/file/d/1xRXdqBaV1gtVHXnUVhLHEEwP0exkVqN7/view?usp=share_link)

When launching for the first time, grant Location permission so Morph Dock can read your Wi-Fi SSID.

### Build from Source

1. Clone the repository:

   ```bash
   git clone https://github.com/ymzEmre/apple-macos-morph-dock.git
   cd apple-macos-morph-dock
   ```

2. Open the project in Xcode:

   ```bash
   open morph.xcodeproj
   ```

3. Select the `morph` scheme and run (`Cmd + R`).
4. Grant Location permission when prompted so Morph Dock can read your Wi-Fi SSID.

## Project Structure

```text
morph/
├── Models/
│   └── DockProfile.swift          # SwiftData model for profiles and app entries
├── Services/
│   ├── AppSettings.swift          # App preferences, menu bar/Dock visibility, login item
│   ├── DockManager.swift          # Reads, backs up, and updates com.apple.dock.plist
│   ├── MorphEngine.swift          # Orchestrates Wi-Fi events, gestures, and profile switching
│   └── WiFiMonitor.swift          # NWPathMonitor + CoreWLAN SSID monitoring
├── Views/
│   ├── NativeDock/                # Optional floating Dock overlay (NSPanel)
│   ├── ContentView.swift
│   ├── MenuBarView.swift
│   ├── MorphHistoryView.swift
│   ├── NetworkStatusView.swift
│   ├── OnboardingView.swift
│   ├── ProfileCardView.swift
│   ├── ProfileEditorView.swift
│   └── SettingsView.swift
├── Info.plist
├── morph.entitlements
└── morphApp.swift
```

## Contributing

Contributions, issues, and feature requests are welcome. Feel free to open an issue or submit a pull request on [GitHub](https://github.com/ymzEmre/apple-macos-morph-dock).

## License

Copyright (c) 2026 ymzEmre. All rights reserved.

This software is provided for personal, non-commercial use only. Commercial use and redistribution—with or without modification—are strictly prohibited. See [LICENSE](LICENSE) for full terms.
