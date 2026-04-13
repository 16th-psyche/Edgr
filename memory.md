# Edgr — Decision Log

## 2026-04-13: Project Created

### Name
- Originally "Slidr", renamed to **Edgr** to better reflect the edge-gesture concept.

### Architecture Decisions
- **Touch tracking**: Private `MultitouchSupport.framework` via `dlopen` for normalized trackpad positions
- **Fallback**: `GestureEngine` (CGEventTap) available but lacks raw position data — serves as supplementary event source
- **HUD trigger**: Simulating `NX_KEYTYPE` media keys via `NSEvent` → `CGEvent.post()` to trigger native macOS bezel
- **Threading**: Dedicated `Thread` for CGEventTap, serial `processingQueue` for state machine, main thread for SwiftUI
- **Struct layout**: C header module (`CMultitouch`) for `MTTouch` struct to ensure correct memory layout across macOS versions
- **Protocol design**: `HardwareController` protocol with `async` methods for future DDC/CI external monitor support

### Build Strategy
- SPM for compilation + `build.sh` for `.app` bundle packaging
- Ad-hoc code signing + `xattr -cr` for local development
- Developer ID signing + notarization needed for distribution

### Known Limitations
- `MultitouchSupport.framework` is private — could change in future macOS updates (stable since macOS 10.x through 15+)
- Cannot be distributed on Mac App Store (non-sandboxed + private framework)
- MultitouchSupport callback lacks `userInfo` parameter — uses static weak reference routing
- Boolean settings reads from `processingQueue` have benign data race (acceptable for primitives on ARM/x86-64)
- `PermissionsManager` must poll for Accessibility changes (no notification API exists)

### Bug Fixes
- **Permission detection**: Initial implementation used `DispatchQueue.main.async` to set `isAccessibilityGranted` in `init()`, causing the Combine subscriber to miss the update. Fixed by setting synchronously + auto-starting polling.
- **App launch blocking**: `com.apple.provenance` extended attributes blocked `open Edgr.app`. Fixed by adding `xattr -cr` to `build.sh`.

---

## Future Work
- [ ] DDC/CI support for external monitors
- [ ] Launch at Login via `SMAppService`
- [ ] User-configurable edge thresholds
- [ ] Haptic feedback on edge slide start
- [ ] CoreAudio integration for precise volume level reading
- [ ] Keyboard backlight control (`NX_KEYTYPE_ILLUMINATION`)
