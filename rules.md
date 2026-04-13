# Edgr — Project Rules

## Architecture
- **Non-sandboxed macOS app** targeting macOS 13+
- Menu-bar-only app using SwiftUI `MenuBarExtra`
- Uses private `MultitouchSupport.framework` via dynamic loading (`dlopen`)
- CGEventTap for system-wide event interception
- Built with SPM, packaged into `.app` bundle via `build.sh`

## Threading Model
- **Main thread**: SwiftUI views, `@Published` property writes
- **GestureEngine thread**: Dedicated `Thread` with `.userInteractive` QoS running a `CFRunLoop` for the CGEventTap
- **Processing queue**: Serial `DispatchQueue` (`.userInteractive`) for gesture state machine logic
- **MultitouchSupport thread**: Internal framework thread that fires touch callbacks
- **Rule**: Never block the main thread. All gesture processing happens on the processing queue.

## Coding Conventions
- Use `@unchecked Sendable` for classes with manual thread safety
- Use `NSLock` for simple state synchronization (not `os_unfair_lock`)
- Rate-limit hardware control steps to max 20/sec
- Always provide a safety timeout for cursor lock (5 seconds max)
- Prefix all console log messages with `[Edgr]`
- Use `/// doc comments` for all public types and methods
- Use `// MARK: -` sections to organize file structure

## Key Patterns
- `HardwareController` protocol for all system control implementations
- `SlidingCoordinator` as the single orchestrator — components don't communicate directly
- C callback routing via static/weak singleton reference (MultitouchSupport limitation)
- Event tap callback uses `Unmanaged.passUnretained(self)` for userInfo
- `PermissionsManager` polls every 1s for Accessibility permission changes

## Build
- SPM executable target + `build.sh` to package into `.app` bundle
- C types defined in `Sources/CMultitouch/` for proper struct layout
- Ad-hoc code signing for local development
- `xattr -cr` to clear provenance attributes before launch

## Do NOT
- Add App Sandbox entitlement (breaks CGEventTap)
- Use `main.swift` (conflicts with `@main` attribute)
- Retain CGEvents in the tap callback (use `passUnretained`)
- Call MultitouchSupport functions on the main thread
- Modify the `HardwareController` protocol without updating all conforming types
