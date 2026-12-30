// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "Abacus",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.5.0")
    ],
    targets: [
        .target(name: "AbacusCore"),
        .target(name: "AbacusStore", dependencies: [
            "AbacusCore", .product(name: "GRDB", package: "GRDB.swift")
        ]),
        .executableTarget(name: "AbacusApp", dependencies: ["AbacusCore", "AbacusStore"]),
        .testTarget(name: "AbacusAppTests", dependencies: ["AbacusApp", "AbacusCore", "AbacusStore"],
                    path: "tests/AbacusAppTests"),
        .testTarget(name: "AbacusCoreTests", dependencies: ["AbacusCore"], path: "tests/AbacusCoreTests"),
        .testTarget(name: "AbacusStoreTests", dependencies: [
            "AbacusStore", .product(name: "GRDB", package: "GRDB.swift")
        ], path: "tests/AbacusStoreTests")
    ]
)
