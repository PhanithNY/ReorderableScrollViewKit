// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "ReorderableScrollViewKit",
  platforms: [
    .iOS(.v12)
  ],
  products: [
    .library(
      name: "ReorderableScrollViewKit",
      targets: ["ReorderableScrollViewKit"]
    )
  ],
  targets: [
    .target(
      name: "ReorderableScrollViewKit",
      path: "Sources/ReorderableScrollViewKit"
    ),
    .testTarget(
      name: "ReorderableScrollViewKitTests",
      dependencies: ["ReorderableScrollViewKit"],
      path: "Tests/ReorderableScrollViewKitTests"
    )
  ]
)
