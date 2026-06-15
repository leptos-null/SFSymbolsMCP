// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "SFSymbolsMCP",
    platforms: [
        .macOS(.v13),
    ],
    targets: [
        .target(
            name: "SFSymbolsKit"
        ),
        .executableTarget(
            name: "SFSymbolsMCP",
            dependencies: [
                .target(name: "SFSymbolsKit"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
