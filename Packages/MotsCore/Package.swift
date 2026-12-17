// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MotsCore",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "MotsCore", targets: ["MotsCore"]),
        .executable(name: "mots", targets: ["mots"]),
    ],
    targets: [
        // Reads the dictionary database (built by tools/build_db.py): search and entries. No UI.
        .target(name: "MotsCore", resources: [.copy("Resources/schema.sql")]),
        // Mac command line for checking the database: `swift run mots ../../data/mots.sqlite show ca cap`.
        .executableTarget(name: "mots", dependencies: ["MotsCore"]),
        .testTarget(name: "MotsCoreTests", dependencies: ["MotsCore"]),
    ]
)
