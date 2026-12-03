// swift-tools-version: 6.0
import PackageDescription

// Repository tooling for GitHub issues (Docs/ops/issues.md). A package of its own so the SDK's
// manifest, products and dependency graph stay unchanged.
let package = Package(
    name: "IssueCheck",
    platforms: [
        .macOS(.v15)
    ],
    targets: [
        .target(name: "IssueContract"),
        .testTarget(
            name: "IssueContractTests",
            dependencies: ["IssueContract"]
        )
    ]
)
