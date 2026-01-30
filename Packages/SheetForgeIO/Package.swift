// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SheetForgeIO",
    platforms: [.macOS(.v14)],
    products: [
        .library(
            name: "SheetForgeIO",
            targets: ["SheetForgeIO"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/CoreOffice/CoreXLSX.git", from: "0.14.0"),
        .package(path: "../SheetForgeCore"),
    ],
    targets: [
        .target(
            name: "SheetForgeIO",
            dependencies: [
                "CoreXLSX",
                "SheetForgeCore",
            ]
        ),
        .testTarget(
            name: "SheetForgeIOTests",
            dependencies: ["SheetForgeIO"],
            resources: [.copy("Resources")]
        ),
    ]
)
