// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Edgr",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .target(
            name: "CMultitouch",
            path: "Sources/CMultitouch"
        ),
        .executableTarget(
            name: "Edgr",
            dependencies: ["CMultitouch"],
            path: "Sources/Edgr",
            exclude: ["Info.plist", "Edgr.entitlements", "Assets"],
            linkerSettings: [
                .linkedFramework("Cocoa"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
            ]
        ),
    ]
)
