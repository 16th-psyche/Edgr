<div align="center">

# Edgr

**Trackpad edge controls for macOS**

Slide along the edges of your trackpad to adjust volume and brightness — using the native macOS HUD.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue?logo=apple)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-orange?logo=swift)
![License: MIT](https://img.shields.io/badge/License-MIT-green)

</div>

---

## ✨ Features

| Gesture | Action | HUD |
|---------|--------|-----|
| 👆 Slide right edge | Adjust **Volume** | Native macOS bezel |
| 👆 Slide left edge | Adjust **Brightness** | Native macOS bezel |

- **Bottom Quarter Mode** — only responds when touching the bottom 25% of the trackpad
- **Typing suppression** — auto-disables for 500ms after any keypress
- **Cursor lock** — pointer freezes during active slides (no accidental movement)
- **Zero custom UI overlays** — triggers the real macOS volume/brightness HUD
- **< 1% CPU** during active use

---

## 📦 Install

### Build from Source

```bash
git clone https://github.com/YOUR_USERNAME/Edgr.git
cd Edgr

# Make build script executable
chmod +x build.sh

# Build release .app bundle
./build.sh release

# Or build + run immediately
./build.sh run
```

The built app appears at `./build/Edgr.app`.

### First Launch

1. Open `Edgr.app`
2. Grant **Accessibility** permission when prompted
3. Go to **System Settings → Privacy & Security → Accessibility → Toggle Edgr ON**
4. Done! Slide on trackpad edges to control volume/brightness.

> **Note**: Edgr runs as a **menu bar app** — look for the hand icon (🤚) at the top of your screen. No Dock icon.

---

## 🎮 Usage

| Zone | Threshold | Control |
|------|-----------|---------|
| Left edge | `x < 5%` of trackpad width | Brightness |
| Right edge | `x > 95%` of trackpad width | Volume |
| Bottom quarter | `y < 25%` of trackpad height | Activation constraint (optional) |

- **Slide up** along an edge → increase value
- **Slide down** along an edge → decrease value
- Single-finger only — multi-finger gestures (scroll, pinch) are ignored

---

## 🏗️ Architecture

```
Sources/
├── CMultitouch/                       # C bridge for MultitouchSupport.framework
│   ├── include/CMultitouch.h          #   MTTouch struct, NX key constants
│   └── CMultitouch.c                  #   Placeholder (types in header)
│
└── Edgr/
    ├── EdgrApp.swift                  # @main entry, MenuBarExtra scene
    ├── Info.plist                     # LSUIElement, bundle metadata
    ├── Edgr.entitlements              # Non-sandboxed
    ├── Assets/                        # App icon (icns)
    │
    ├── Core/                          # Low-level engine
    │   ├── GestureEngine.swift        #   CGEventTap on background thread
    │   ├── TouchTracker.swift         #   MultitouchSupport.framework bridge
    │   ├── EdgeDetector.swift         #   Edge zone detection logic
    │   └── TypingSuppressor.swift     #   Global keyDown monitor (500ms debounce)
    │
    ├── Protocols/
    │   └── HardwareController.swift   #   Extensible protocol (DDC-ready)
    │
    ├── Controllers/
    │   ├── VolumeController.swift     #   NX_KEYTYPE_SOUND simulation
    │   ├── BrightnessController.swift #   NX_KEYTYPE_BRIGHTNESS simulation
    │   └── CursorLock.swift           #   CGAssociateMouseAndMouseCursorPosition
    │
    ├── Managers/
    │   ├── PermissionsManager.swift   #   AXIsProcessTrusted check + polling
    │   └── SlidingCoordinator.swift   #   Central orchestrator
    │
    ├── Models/
    │   ├── TouchZone.swift            #   Normalized coordinate geometry
    │   └── SlidingState.swift         #   Gesture state machine
    │
    └── Views/
        ├── SettingsView.swift         #   MenuBarExtra popover UI
        └── PermissionsView.swift      #   Permission guidance
```

### Data Flow

```
MultitouchSupport.framework
        │
        ▼
  TouchTracker ──→ processingQueue ──→ EdgeDetector
                                            │
                                    SlidingCoordinator
                                     ╱              ╲
                              CursorLock      HardwareController
                                               ╱            ╲
                                    VolumeController  BrightnessController
                                               ╲            ╱
                                            CGEvent.post()
                                                  │
                                                  ▼
                                         Native macOS HUD
```

---

## ⚙️ Key Design Decisions

### Non-Sandboxed
`CGEventTap` and `MultitouchSupport.framework` require a non-sandboxed environment. This is standard for macOS utilities (BetterTouchTool, Karabiner, etc.). **Cannot be distributed via the Mac App Store.**

### Native HUD — No Custom UI
Volume and brightness changes simulate `NX_KEYTYPE_SOUND_UP/DOWN` and `NX_KEYTYPE_BRIGHTNESS_UP/DOWN` system events via `NSEvent` → `CGEvent.post()`. The real macOS bezel overlay appears — no custom overlays.

### HardwareController Protocol
Abstracts all hardware control behind a protocol. To add DDC support for external monitors, implement a new controller — zero changes to the gesture engine:

```swift
final class DDCBrightnessController: HardwareController {
    let controlType: ControlType = .brightness
    
    func increment(by steps: Int) async {
        // Send DDC/CI VCP command 0x10 via I²C
    }
    
    func decrement(by steps: Int) async { /* ... */ }
    func getCurrentLevel() async -> Float? { /* ... */ }
}
```

### Threading Model
| Thread | Purpose |
|--------|---------|
| Main | SwiftUI views, `@Published` updates |
| GestureEngine thread | Dedicated `Thread` (.userInteractive) for CGEventTap RunLoop |
| processingQueue | Serial DispatchQueue for gesture state machine |
| MT framework thread | Internal MultitouchSupport callback thread |

---

## 🔒 Permissions

Edgr requires **Accessibility** permission to:
- Create a `CGEventTap` for system-wide event interception
- Monitor global keyboard events (typing suppression)
- Simulate media key events (volume/brightness HUD)

**System Settings → Privacy & Security → Accessibility → Edgr → ON**

### Sandboxing
This app is intentionally non-sandboxed. See [the entitlements file](Sources/Edgr/Edgr.entitlements). For distribution outside the Mac App Store, sign and notarize with a Developer ID certificate.

---

## 🛠️ Build Commands

| Command | Description |
|---------|-------------|
| `./build.sh release` | Build optimized `.app` bundle |
| `./build.sh debug` | Build debug `.app` bundle |
| `./build.sh run` | Build debug + launch immediately |
| `./build.sh clean` | Clean all build artifacts |
| `swift build` | Build executable only (no `.app` bundle) |

---

## 🗺️ Roadmap

- [ ] DDC/CI support for external monitors
- [ ] Launch at Login via `SMAppService`
- [ ] User-configurable edge thresholds / sensitivity
- [ ] Haptic feedback on edge slide start
- [ ] CoreAudio integration for precise volume readback
- [ ] Keyboard backlight control (`NX_KEYTYPE_ILLUMINATION`)

---

## 📄 License

[MIT](LICENSE)
