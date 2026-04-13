#!/bin/bash
# =============================================================================
# Edgr Build Script
# =============================================================================
# Builds the Edgr executable via Swift Package Manager and packages it
# into a proper macOS .app bundle with Info.plist.
#
# Usage:
#   ./build.sh          # Build release .app bundle
#   ./build.sh debug    # Build debug .app bundle
#   ./build.sh run      # Build debug and run immediately
#   ./build.sh clean    # Clean build artifacts
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="Edgr"
BUNDLE_NAME="${APP_NAME}.app"
BUILD_DIR="${SCRIPT_DIR}/.build"
OUTPUT_DIR="${SCRIPT_DIR}/build"

# Determine build configuration
CONFIG="${1:-release}"

case "$CONFIG" in
    clean)
        echo "🧹 Cleaning build artifacts..."
        swift package clean
        rm -rf "${OUTPUT_DIR}"
        echo "✅ Clean complete"
        exit 0
        ;;
    run)
        CONFIG="debug"
        RUN_AFTER_BUILD=true
        ;;
    debug|release)
        RUN_AFTER_BUILD=false
        ;;
    *)
        echo "Usage: $0 [release|debug|run|clean]"
        exit 1
        ;;
esac

echo "🔨 Building Edgr (${CONFIG})..."

# Build with SPM
swift build -c "$CONFIG" 2>&1

# Determine binary path
if [ "$CONFIG" = "release" ]; then
    BINARY="${BUILD_DIR}/release/${APP_NAME}"
else
    BINARY="${BUILD_DIR}/debug/${APP_NAME}"
fi

if [ ! -f "$BINARY" ]; then
    echo "❌ Build failed — binary not found at ${BINARY}"
    exit 1
fi

echo "📦 Creating app bundle..."

# Create .app bundle structure
BUNDLE_PATH="${OUTPUT_DIR}/${BUNDLE_NAME}"
CONTENTS="${BUNDLE_PATH}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"
RESOURCES_DIR="${CONTENTS}/Resources"

mkdir -p "${MACOS_DIR}"
mkdir -p "${RESOURCES_DIR}"

# Copy binary
cp "${BINARY}" "${MACOS_DIR}/${APP_NAME}"

# Copy Info.plist
cp "${SCRIPT_DIR}/Sources/Edgr/Info.plist" "${CONTENTS}/Info.plist"

# Copy entitlements (for reference, not embedded in bundle)
cp "${SCRIPT_DIR}/Sources/Edgr/Edgr.entitlements" "${CONTENTS}/Edgr.entitlements"

# Copy app icon
if [ -f "${SCRIPT_DIR}/Sources/Edgr/Assets/AppIcon.icns" ]; then
    cp "${SCRIPT_DIR}/Sources/Edgr/Assets/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
    echo "📎 App icon bundled"
fi

# Clear extended attributes (provenance, quarantine) that block launch
xattr -cr "${BUNDLE_PATH}" 2>/dev/null || true

# Ad-hoc code sign (deep to cover all binaries)
echo "🔏 Code signing (ad-hoc)..."
codesign --force --deep --sign - \
    "${BUNDLE_PATH}" 2>/dev/null || {
    echo "⚠️  Ad-hoc signing failed (this is OK for local development)"
}

echo ""
echo "✅ Build complete!"
echo "   Bundle: ${BUNDLE_PATH}"
echo ""
echo "📋 To run:"
echo "   open ${OUTPUT_DIR}/${BUNDLE_NAME}"
echo ""
echo "⚠️  First run: You'll need to grant Accessibility permission in"
echo "   System Settings → Privacy & Security → Accessibility"
echo ""

# Run if requested
if [ "${RUN_AFTER_BUILD:-false}" = true ]; then
    echo "🚀 Launching Edgr..."
    open "${BUNDLE_PATH}"
fi
