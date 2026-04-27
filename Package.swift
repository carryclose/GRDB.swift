// swift-tools-version:6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.
//
// carryclose fork of groue/GRDB.swift — sqlcipher branch.
// Two layers of edits over upstream master:
//
// 1. Upstream's documented SQLCipher pattern: uncomment SQLCipher dependency
//    + defines + GRDBSQLCipher target; delete GRDBSQLite system-library target
//    + product. Per upstream's own comments in this file.
//
// 2. carryclose-specific shim: re-add a GRDBSQLite Swift target that
//    `@_exported import SQLCipher`s, exposing the standard sqlite3 C API
//    under the GRDBSQLite module name. This is required because
//    pointfreeco/sqlite-data 1.6.1+ has hardcoded `import GRDBSQLite` in
//    4 source files; without the shim, sqlite-data fails to build against
//    the SQLCipher-only fork. The shim routes those imports to the same
//    SQLCipher engine GRDB uses (no two-engines-in-one-binary problem).
//
// Used by carryclose's iOS app for at-rest SQLCipher encryption per
// Architecture v2 §21 / §45 / Foundation Req §136a Day 2 / §136b.3.
//
// Maintenance: rebase this branch onto upstream `master` periodically
// (~10 min per GRDB release). Each rebase requires re-applying both layers
// of edits above (Layer 1 mechanically following upstream's SQLCipher
// comment markers; Layer 2 re-adding the GRDBSQLite Swift target +
// Sources/GRDBSQLite/Reexport.swift).

import Foundation
import PackageDescription

let darwinPlatforms: [Platform] = [
    .iOS,
    .macOS,
    .macCatalyst,
    .tvOS,
    .visionOS,
    .watchOS,
]
var swiftSettings: [SwiftSetting] = [
    .define("SQLITE_ENABLE_FTS5"),
    .define("SQLITE_ENABLE_SNAPSHOT"),
    // Not all Linux distributions have support for WAL snapshots.
    .define("SQLITE_DISABLE_SNAPSHOT", .when(platforms: [.linux])),
]
var cSettings: [CSetting] = []
var dependencies: [PackageDescription.Package.Dependency] = []

// Don't rely on those environment variables. They are ONLY testing conveniences:
// $ SQLITE_ENABLE_PREUPDATE_HOOK=1 make test_SPM
if ProcessInfo.processInfo.environment["SQLITE_ENABLE_PREUPDATE_HOOK"] == "1" {
    swiftSettings.append(.define("SQLITE_ENABLE_PREUPDATE_HOOK"))
    cSettings.append(.define("GRDB_SQLITE_ENABLE_PREUPDATE_HOOK"))
}

// The SPI_BUILDER environment variable enables documentation building
// on <https://swiftpackageindex.com/groue/GRDB.swift>. See
// <https://github.com/SwiftPackageIndex/SwiftPackageIndex-Server/issues/2122>
// for more information.
//
// SPI_BUILDER also enables the `make docs-localhost` command.
if ProcessInfo.processInfo.environment["SPI_BUILDER"] == "1" {
    dependencies.append(.package(url: "https://github.com/apple/swift-docc-plugin", from: "1.0.0"))
}

// GRDB+SQLCipher: lines uncommented for carryclose at-rest encryption.
dependencies.append(.package(url: "https://github.com/sqlcipher/SQLCipher.swift.git", from: "4.11.0"))
cSettings.append(.define("SQLITE_HAS_CODEC"))
swiftSettings.append(.define("SQLITE_HAS_CODEC"))
swiftSettings.append(.define("SQLCipher"))

let package = Package(
    name: "GRDB",
    defaultLocalization: "en", // for tests
    platforms: [
        .iOS(.v13),
        .macOS(.v10_15),
        .tvOS(.v13),
        .watchOS(.v7),
    ],
    products: [
        // carryclose shim: GRDBSQLite library re-added as a Swift target that
        // re-exports SQLCipher (required for sqlite-data compatibility).
        .library(name: "GRDBSQLite", targets: ["GRDBSQLite"]),
        .library(name: "GRDB", targets: ["GRDB"]),
        .library(name: "GRDB-dynamic", type: .dynamic, targets: ["GRDB"]),
    ],
    dependencies: dependencies,
    targets: [
        // carryclose shim: GRDBSQLite Swift target that re-exports SQLCipher.
        // Routes downstream `import GRDBSQLite` (e.g. sqlite-data 1.6.1+'s 4
        // hardcoded imports) to the same SQLCipher engine GRDB uses.
        // See Sources/GRDBSQLite/Reexport.swift for the @_exported import.
        .target(
            name: "GRDBSQLite",
            dependencies: [.product(name: "SQLCipher", package: "SQLCipher.swift")],
            path: "Sources/GRDBSQLite"
        ),
        // GRDB+SQLCipher: GRDBSQLCipher target uncommented (upstream pattern).
        .target(
            name: "GRDBSQLCipher",
            dependencies: [.product(name: "SQLCipher", package: "SQLCipher.swift")]
        ),
        .target(
            name: "GRDB",
            dependencies: [
                // GRDB+SQLCipher: SQLCipher + GRDBSQLCipher dependencies uncommented (upstream pattern).
                .product(name: "SQLCipher", package: "SQLCipher.swift"),
                .target(name: "GRDBSQLCipher"),
                // carryclose Layer 2 chain closure: re-declare GRDBSQLite as a
                // GRDB-target dependency so SwiftPM target-isolation lets
                // downstream consumers (notably pointfreeco/sqlite-data 1.6.1+,
                // which depends on the GRDB *product*) see the GRDBSQLite Swift
                // module transitively. Without this edge, sqlite-data fails to
                // compile with `no such module 'GRDBSQLite'` even though the
                // shim target exists in the package — SwiftPM only puts a
                // target's deps in the import search path of consumers of that
                // target. Conceptually different from upstream's GRDBSQLite
                // dep (which was for GRDB's own use of system sqlite3); ours
                // is for re-export visibility through GRDB → consumers. GRDB's
                // own source uses #if SQLCipher to import GRDBSQLCipher, not
                // GRDBSQLite, so this edge is purely for transitive visibility.
                .target(name: "GRDBSQLite"),
            ],
            path: "GRDB",
            resources: [.copy("PrivacyInfo.xcprivacy")],
            cSettings: cSettings,
            swiftSettings: swiftSettings),
        .testTarget(
            name: "GRDBTests",
            dependencies: ["GRDB"],
            path: "Tests",
            exclude: [
                "CocoaPods",
                "Crash",
                "CustomSQLite",
                "GRDBManualInstall",
                "GRDBTests/getThreadsCount.c",
                "Info.plist",
                "Performance",
                "SPM",
                "Swift6Migration",
                "generatePerformanceReport.rb",
                "parsePerformanceTests.rb",
            ],
            resources: [
                .copy("GRDBTests/Betty.jpeg"),
                .copy("GRDBTests/InflectionsTests.json"),
                .copy("GRDBTests/Issue1383.sqlite"),
                .copy("GRDBTests/db.SQLCipher3"),
            ],
            cSettings: cSettings,
            swiftSettings: swiftSettings + [
                // Tests still use the Swift 5 language mode.
                .swiftLanguageMode(.v5),
                .enableUpcomingFeature("InferSendableFromCaptures"),
                .enableUpcomingFeature("GlobalActorIsolatedTypesUsability"),
            ])
    ],
    swiftLanguageModes: [.v6]
)
