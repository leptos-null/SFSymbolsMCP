// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "SFSymbolsMCP",
    platforms: [
        .macOS(.v13),
    ],
    dependencies: [
        .package(url: "https://github.com/modelcontextprotocol/swift-sdk.git", from: "0.12.0")
    ],
    targets: [
        .target(
            name: "SFSymbolsKit"
        ),
        .executableTarget(
            name: "SFSymbolsMCP",
            dependencies: [
                .product(name: "MCP", package: "swift-sdk"),
                .target(name: "SFSymbolsKit"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
