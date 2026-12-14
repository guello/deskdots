// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Desktops",
  platforms: [.macOS(.v26)],
  targets: [
    .target(
      name: "SkyLight",
      linkerSettings: [.unsafeFlags(["-F/System/Library/PrivateFrameworks", "-framework", "SkyLight"])]
    ),
    .executableTarget(name: "Desktops", dependencies: ["SkyLight"]),
  ]
)
