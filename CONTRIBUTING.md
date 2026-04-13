# Contributing to Edgr

Thanks for your interest in contributing!

## Development Setup

### Prerequisites
- macOS 13.0+ (Ventura or later)
- Xcode Command Line Tools (`xcode-select --install`)
- Swift 5.9+

### Building
```bash
git clone https://github.com/YOUR_USERNAME/Edgr.git
cd Edgr
chmod +x build.sh
./build.sh run
```

### Project Structure
See [README.md](README.md#architecture) for the full architecture breakdown.

## Code Style
- Follow existing patterns in the codebase
- Use `/// Doc comments` for all public APIs
- Use `// MARK: -` sections to organize files
- Prefix log messages with `[Edgr]`
- Use `NSLock` (not `os_unfair_lock`) for thread safety in Swift
- Keep the `HardwareController` protocol stable — new controllers should conform to it

## Submitting Changes
1. Fork the repo
2. Create a feature branch (`git checkout -b feature/my-change`)
3. Make your changes
4. Verify it builds: `swift build`
5. Test manually (grant Accessibility permission, test edge slides)
6. Commit with a clear message
7. Open a Pull Request

## Adding a New Hardware Controller
To add support for a new control type (e.g., DDC for external monitors):

1. Create a new file in `Sources/Edgr/Controllers/`
2. Implement the `HardwareController` protocol
3. Register it in `SlidingCoordinator.swift`
4. No changes to the gesture engine needed

## Reporting Issues
- Include your macOS version
- Note whether Accessibility permission is granted
- Include console output (`./build/Edgr.app/Contents/MacOS/Edgr` in Terminal)
