// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "dfed-swift-async-queue",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .macCatalyst(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "AsyncQueue", targets: ["AsyncQueue"])
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/async", branch: "main")
    ],
    targets: [
        .target(
            name: "AsyncQueue",
            dependencies: [
                .product(name: "Async Order", package: "async")
            ]
        ),
        .testTarget(
            name: "AsyncQueue Public API Tests",
            dependencies: [.target(name: "AsyncQueue")]
        ),
        .testTarget(
            name: "AsyncQueue Fork Tests",
            dependencies: [.target(name: "AsyncQueue")]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
