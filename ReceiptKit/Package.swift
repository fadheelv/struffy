// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ReceiptKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ReceiptKit", targets: ["ReceiptKit"]),
        .library(name: "ReceiptOCR", targets: ["ReceiptOCR"]),
        .executable(name: "receipt-ocr", targets: ["receipt-ocr"]),
    ],
    targets: [
        .target(name: "ReceiptKit"),
        .target(name: "ReceiptOCR", dependencies: ["ReceiptKit"]),
        .executableTarget(name: "receipt-ocr", dependencies: ["ReceiptKit", "ReceiptOCR"]),
        .testTarget(
            name: "ReceiptKitTests",
            dependencies: ["ReceiptKit"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
