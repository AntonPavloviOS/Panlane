// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "CodeStyle",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(
            url: "https://github.com/swiftlang/swift-syntax.git",
            exact: "604.0.0"
        )
    ],
    targets: [
        .executableTarget(
            name: "CodeStyle",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax")
            ]
        ),
        .testTarget(
            name: "CodeStyleTests",
            dependencies: ["CodeStyle"]
        )
    ]
)
