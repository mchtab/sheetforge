// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SheetForgeUI",
    platforms: [.macOS(.v14)],
    products: [
        .library(
            name: "SheetForgeUI",
            targets: ["SheetForgeUI"]
        ),
    ],
    dependencies: [
        .package(path: "../SheetForgeCore"),
    ],
    targets: [
        .target(
            name: "SheetForgeUI",
            dependencies: ["SheetForgeCore"]
        ),
        .testTarget(
            name: "SheetForgeUITests",
            dependencies: ["SheetForgeUI", "SheetForgeCore"]
        ),
    ]
)
