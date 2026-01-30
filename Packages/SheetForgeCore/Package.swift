// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SheetForgeCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(
            name: "SheetForgeCore",
            targets: ["SheetForgeCore"]
        ),
    ],
    targets: [
        .target(
            name: "SheetForgeCore"
        ),
        .testTarget(
            name: "SheetForgeCoreTests",
            dependencies: ["SheetForgeCore"]
        ),
    ]
)
