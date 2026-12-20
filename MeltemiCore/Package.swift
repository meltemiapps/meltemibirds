// swift-tools-version: 6.0
// SPDX-License-Identifier: GPL-3.0-or-later
import PackageDescription

let package = Package(
    name: "MeltemiCore",
    platforms: [.iOS(.v18), .watchOS(.v11), .macOS(.v15)],
    products: [.library(name: "MeltemiCore", targets: ["MeltemiCore"])],
    targets: [
        .target(name: "MeltemiCore", resources: [.process("Resources")]),
        .testTarget(name: "MeltemiCoreTests", dependencies: ["MeltemiCore"])
    ])
