// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "MossWebKit",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "MossWebKit",
            targets: ["MossWebKit", "MossWebKitResources"]
        )
    ],
    targets: [
        .target(
            name: "MossWebKit",
            dependencies: ["MossWebKitResources"],
            path: "MossWebKit",
            exclude: [
                "Assets.xcassets"
            ],
            publicHeadersPath: ".",
            cSettings: [
                .headerSearchPath("Tools/CustomUI"),
                .headerSearchPath("Tools/Helper"),
                .headerSearchPath("Tools/Interceptor"),
                .headerSearchPath("Tools/ReusePool"),
                .headerSearchPath("Tools/URLProtocol"),
                .headerSearchPath("Tools/WebViewExtension")
            ],
            linkerSettings: [
                .linkedFramework("UIKit"),
                .linkedFramework("WebKit")
            ]
        ),
        .testTarget(
            name: "MossWebKitTests",
            dependencies: ["MossWebKit"],
            path: "Tests/MossWebKitTests"
        ),
        .target(
            name: "MossWebKitResources",
            path: ".",
            exclude: [
                "LICENSE",
                "README.md",
                "Tests",
                "MossWebKit/MossWebViewController.h",
                "MossWebKit/MossWebViewController.m",
                "MossWebKit/Tools"
            ],
            sources: [
                "MossWebKitResources/MossWebKitResourceLocator.swift"
            ],
            resources: [
                .process("MossWebKit/Assets.xcassets")
            ]
        )
    ]
)
