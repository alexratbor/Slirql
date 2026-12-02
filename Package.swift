// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Slirql",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SlirqlCore", targets: ["SlirqlCore"]),
        .executable(name: "Slirql", targets: ["SlirqlApp"])
    ],
    targets: [
        .target(
            name: "SlirqlCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices")
            ]
        ),
        .executableTarget(
            name: "SlirqlApp",
            dependencies: ["SlirqlCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "SlirqlCoreTests",
            dependencies: ["SlirqlCore"]
        )
    ]
)
