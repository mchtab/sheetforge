// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SheetForge",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "SheetForgeCore", targets: ["SheetForgeCore"]),
        .library(name: "SheetForgeIO", targets: ["SheetForgeIO"]),
        .library(name: "SheetForgeUI", targets: ["SheetForgeUI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/CoreOffice/CoreXLSX.git", from: "0.14.0"),
    ],
    targets: [
        .target(
            name: "SheetForgeCore",
            path: "Packages/SheetForgeCore/Sources/SheetForgeCore"
        ),
        .target(
            name: "SheetForgeIO",
            dependencies: [
                "SheetForgeCore",
                "CoreXLSX",
            ],
            path: "Packages/SheetForgeIO/Sources/SheetForgeIO"
        ),
        .target(
            name: "SheetForgeUI",
            dependencies: ["SheetForgeCore"],
            path: "Packages/SheetForgeUI/Sources/SheetForgeUI"
        ),
        .testTarget(
            name: "SheetForgeCoreTests",
            dependencies: ["SheetForgeCore"],
            path: "Packages/SheetForgeCore/Tests/SheetForgeCoreTests"
        ),
        .testTarget(
            name: "SheetForgeIOTests",
            dependencies: ["SheetForgeIO"],
            path: "Packages/SheetForgeIO/Tests/SheetForgeIOTests"
        ),
    ]
)
