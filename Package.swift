// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ScheduleCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "ScheduleCore", targets: ["ScheduleCore"])],
    dependencies: [
        .package(url: "https://github.com/scinfu/SwiftSoup.git", exact: "2.7.7"),
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.19")
    ],
    targets: [
        .target(name: "ScheduleCore", dependencies: [
            .product(name: "SwiftSoup", package: "SwiftSoup"),
            .product(name: "ZIPFoundation", package: "ZIPFoundation")
        ]),
        .testTarget(name: "ScheduleCoreTests", dependencies: ["ScheduleCore"], resources: [.copy("Fixtures")])
    ]
)
