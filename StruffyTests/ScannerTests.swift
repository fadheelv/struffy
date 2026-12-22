import XCTest
@testable import Struffy

final class ScannerTests: XCTestCase {
    @MainActor
    func testScanButtonNeedsACamera() throws {
        // VisionKit menganggap pemindai didukung di simulator, padahal kameranya tidak ada.
        #if targetEnvironment(simulator)
        XCTAssertFalse(DocumentScannerView.isSupported)
        #else
        throw XCTSkip("Hanya berlaku di simulator")
        #endif
    }
}
