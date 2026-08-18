import Foundation
import Testing
@testable import WiFiBuddy

@Suite("Wi-Fi scan timeout")
struct WiFiScanTimeoutTests {
    @Test("Fast operations return their result")
    func fastOperationReturnsResult() async throws {
        let value = try await WiFiScanService.withTimeout(seconds: 5) { 42 }
        #expect(value == 42)
    }

    @Test("Fast operations propagate their errors")
    func fastOperationPropagatesErrors() async {
        struct SampleError: Error {}
        await #expect(throws: SampleError.self) {
            try await WiFiScanService.withTimeout(seconds: 5) { () -> Int in
                throw SampleError()
            }
        }
    }

    @Test("Stalled operations throw ScanTimeoutError")
    func stalledOperationThrowsTimeout() async {
        await #expect(throws: ScanTimeoutError.self) {
            // A blocking call that ignores cancellation mimics a CoreWLAN
            // scan stuck inside the driver during reassociation.
            try await WiFiScanService.withTimeout(seconds: 0.1) { () -> Int in
                Thread.sleep(forTimeInterval: 5)
                return 1
            }
        }
    }
}
