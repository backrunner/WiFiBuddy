import Foundation

/// One ping attempt: a reply carries its round-trip time, a timeout has nil.
struct PingSample: Hashable, Sendable {
    let sequence: Int
    let timestamp: Date
    let latencyMs: Double?
    let rssi: Int?

    init(sequence: Int, timestamp: Date, latencyMs: Double?, rssi: Int? = nil) {
        self.sequence = sequence
        self.timestamp = timestamp
        self.latencyMs = latencyMs
        self.rssi = rssi
    }
}

/// Running statistics over the whole test session. Pure value type so the
/// math stays unit-testable; the view reads the computed properties.
struct PingStatistics: Hashable, Sendable {
    private(set) var sent = 0
    private(set) var received = 0
    private(set) var minMs: Double?
    private(set) var maxMs: Double?
    private var totalMs = 0.0
    private var jitterTotalMs = 0.0
    private var jitterPairs = 0
    private var previousLatencyMs: Double?

    mutating func record(_ sample: PingSample) {
        sent += 1
        guard let latency = sample.latencyMs else { return }

        received += 1
        totalMs += latency
        minMs = min(minMs ?? latency, latency)
        maxMs = max(maxMs ?? latency, latency)

        // RFC 3550-style jitter: mean of absolute deltas between
        // consecutive replies.
        if let previous = previousLatencyMs {
            jitterTotalMs += abs(latency - previous)
            jitterPairs += 1
        }
        previousLatencyMs = latency
    }

    var lossPercent: Double {
        guard sent > 0 else { return 0 }
        return Double(sent - received) / Double(sent) * 100
    }

    var averageMs: Double? {
        guard received > 0 else { return nil }
        return totalMs / Double(received)
    }

    var jitterMs: Double? {
        guard jitterPairs > 0 else { return nil }
        return jitterTotalMs / Double(jitterPairs)
    }
}
