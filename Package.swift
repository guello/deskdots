// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Deskdots",
  platforms: [.macOS("27.0")],
  targets: [
    .target(
      name: "SkyLight",
      linkerSettings: [
        .unsafeFlags(["-F/System/Library/PrivateFrameworks", "-framework", "SkyLight"])
      ]
    ),
    .executableTarget(name: "Deskdots", dependencies: ["SkyLight"]),
    .testTarget(name: "DeskdotsTests", dependencies: ["Deskdots"]),
  ]
)
