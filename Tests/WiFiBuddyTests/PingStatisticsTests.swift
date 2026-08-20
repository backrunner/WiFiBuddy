import Foundation
import Testing
@testable import WiFiBuddy

@Suite("Ping statistics")
struct PingStatisticsTests {
    private func sample(_ sequence: Int, _ latency: Double?) -> PingSample {
        PingSample(sequence: sequence, timestamp: Date(), latencyMs: latency)
    }

    @Test("Empty session reports zero loss and no latency stats")
    func emptySession() {
        let stats = PingStatistics()
        #expect(stats.sent == 0)
        #expect(stats.received == 0)
        #expect(stats.lossPercent == 0)
        #expect(stats.averageMs == nil)
        #expect(stats.jitterMs == nil)
        #expect(stats.minMs == nil)
        #expect(stats.maxMs == nil)
    }

    @Test("Timeouts count toward loss but not latency stats")
    func lossAccounting() {
        var stats = PingStatistics()
        stats.record(sample(0, 10))
        stats.record(sample(1, nil))
        stats.record(sample(2, nil))
        stats.record(sample(3, 20))

        #expect(stats.sent == 4)
        #expect(stats.received == 2)
        #expect(stats.lossPercent == 50)
        #expect(stats.averageMs == 15)
        #expect(stats.minMs == 10)
        #expect(stats.maxMs == 20)
    }

    @Test("Jitter is the mean absolute delta between consecutive replies")
    func jitter() {
        var stats = PingStatistics()
        stats.record(sample(0, 10))
        stats.record(sample(1, 14))
        stats.record(sample(2, 8))

        // |14-10| + |8-14| = 4 + 6, over 2 pairs = 5
        #expect(stats.jitterMs == 5)
    }

    @Test("Timeouts break jitter pairs")
    func jitterSkipsTimeouts() {
        var stats = PingStatistics()
        stats.record(sample(0, 10))
        stats.record(sample(1, nil))
        stats.record(sample(2, 18))

        // Only one consecutive pair (10 → 18), the timeout contributes none.
        #expect(stats.jitterMs == 8)
    }
}
