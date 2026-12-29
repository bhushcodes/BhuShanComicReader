// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "YACReaderNeo",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "YACReaderNeoCore",
            targets: ["YACReaderNeoCore"]
        ),
        .executable(
            name: "YACReaderNeo",
            targets: ["YACReaderNeo"]
        )
    ],
    targets: [
        .target(
            name: "YACReaderNeoCore",
            dependencies: [],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedLibrary("z"),
                .linkedFramework("PDFKit"),
                .linkedFramework("CoreImage"),
                .linkedFramework("AppKit")
            ]
        ),
        .executableTarget(
            name: "YACReaderNeo",
            dependencies: ["YACReaderNeoCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "YACReaderNeoTests",
            dependencies: ["YACReaderNeoCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
