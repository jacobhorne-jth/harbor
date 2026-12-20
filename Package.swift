// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Harbor",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(name: "HarborCore", targets: ["HarborCore"]),
        .library(name: "HarborUI", targets: ["HarborUI"]),
        .executable(name: "HarborApp", targets: ["HarborApp"]),
        .executable(name: "HarborSnapshot", targets: ["HarborSnapshot"])
    ],
    targets: [
        .target(
            name: "HarborCore",
            dependencies: [],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "HarborUI",
            dependencies: ["HarborCore"]
        ),
        .executableTarget(
            name: "HarborApp",
            dependencies: ["HarborCore", "HarborUI"]
        ),
        .executableTarget(
            name: "HarborSnapshot",
            dependencies: ["HarborCore", "HarborUI"]
        ),
        .testTarget(
            name: "HarborCoreTests",
            dependencies: ["HarborCore"]
        )
    ]
)
