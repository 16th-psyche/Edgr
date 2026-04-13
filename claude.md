# Edgr — AI Context

## Project Overview
Edgr is a macOS menu-bar utility that maps trackpad edge gestures to system controls.
- **Left edge** (x < 0.05): Brightness control
- **Right edge** (x > 0.95): Volume control
- **Bottom Quarter Mode**: Only activates when touch y < 0.25

## Tech Stack
- Swift 5.9+, macOS 13+ (Ventura)
- SwiftUI for UI (MenuBarExtra, menu bar popover)
- CoreGraphics (CGEventTap for event interception)
- Private MultitouchSupport.framework (raw trackpad touch data via dlopen)
- IOKit constants for media key simulation
- SPM (Swift Package Manager) for builds

## Component Map

| Component | File | Purpose | Thread |
|-----------|------|---------|--------|
| `EdgrApp` | `EdgrApp.swift` | `@main` entry, MenuBarExtra scene | Main |
| `SlidingCoordinator` | `Managers/SlidingCoordinator.swift` | Central orchestrator, state machine | Main + processingQueue |
| `TouchTracker` | `Core/TouchTracker.swift` | MultitouchSupport bridge (dlopen) | MT framework thread |
| `GestureEngine` | `Core/GestureEngine.swift` | CGEventTap on dedicated Thread | Background thread |
| `EdgeDetector` | `Core/EdgeDetector.swift` | Stateless edge zone logic | processingQueue |
| `TypingSuppressor` | `Core/TypingSuppressor.swift` | Global keyDown monitor (500ms debounce) | Main + global queue |
| `CursorLock` | `Controllers/CursorLock.swift` | Cursor freeze via CGAssociate... | Any (thread-safe) |
| `VolumeController` | `Controllers/VolumeController.swift` | NX_KEYTYPE_SOUND simulation | processingQueue + Task |
| `BrightnessController` | `Controllers/BrightnessController.swift` | NX_KEYTYPE_BRIGHTNESS simulation | processingQueue + Task |
| `PermissionsManager` | `Managers/PermissionsManager.swift` | AXIsProcessTrusted check + polling | Main |
| `HardwareController` | `Protocols/HardwareController.swift` | Extensible protocol for DDC support | — |
| `TouchZone` | `Models/TouchZone.swift` | Normalized coordinate geometry | — |
| `SlidingState` | `Models/SlidingState.swift` | State machine enum + event types | — |

## Data Flow
```
MultitouchSupport → TouchTracker.onTouchFrame
    → processingQueue.async
        → EdgeDetector.detectEdge()
        → SlidingCoordinator state machine
            → HardwareController.increment/decrement
                → NSEvent → CGEvent.post(tap: .cghidEventTap)
                    → Native macOS Volume/Brightness HUD
            → CursorLock.lock/unlock
```

## Key Facts
- **Non-sandboxed**: Required for CGEventTap + MultitouchSupport
- **Private framework**: MultitouchSupport loaded via `dlopen` (not linked at compile time)
- **C types**: `Sources/CMultitouch/include/CMultitouch.h` for MTTouch struct layout
- **Build**: SPM executable + `build.sh` wraps binary into `.app` bundle
- **Bundle ID**: `com.edgr.app`
- **Menu bar only**: `LSUIElement = YES` (no Dock icon)
