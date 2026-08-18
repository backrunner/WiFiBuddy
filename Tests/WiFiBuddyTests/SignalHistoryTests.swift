import Foundation
import Testing
@testable import WiFiBuddy

@Suite("Signal history ring buffer")
struct SignalHistoryTests {
    @Test("Records samples per network and reads them back in order")
    func recordsSamplesInOrder() {
        var history = SignalHistory()
        let t0 = Date()
        history.record([makeObservation(id: "a", rssi: -50)], at: t0)
        history.record([makeObservation(id: "a", rssi: -55)], at: t0.addingTimeInterval(15))

        let samples = history.samples(for: "a")
        #expect(samples.count == 2)
        #expect(samples.map(\.rssi) == [-50, -55])
        #expect(history.samples(for: "missing").isEmpty)
    }

    @Test("Networks absent from the latest scan are pruned")
    func prunesStaleNetworks() {
        var history = SignalHistory()
        history.record([makeObservation(id: "a", rssi: -50)], at: Date())
        history.record([makeObservation(id: "b", rssi: -60)], at: Date())

        #expect(history.samples(for: "a").isEmpty)
        #expect(history.samples(for: "b").count == 1)
    }

    @Test("Caps samples at the per-network maximum")
    func capsAtMaximum() {
        var history = SignalHistory()
        for index in 0..<(SignalHistory.maxSamplesPerNetwork + 10) {
            history.record([makeObservation(id: "a", rssi: -index)], at: Date())
        }

        let samples = history.samples(for: "a")
        #expect(samples.count == SignalHistory.maxSamplesPerNetwork)
        #expect(samples.last?.rssi == -(SignalHistory.maxSamplesPerNetwork + 9))
    }

    private func makeObservation(id: String, rssi: Int) -> NetworkObservation {
        NetworkObservation(
            id: id,
            ssid: id,
            bssid: nil,
            band: .band5GHz,
            channelNumber: 44,
            channelWidth: .mhz80,
            rssi: rssi,
            noise: nil,
            security: .wpa2,
            phyModes: [.ax],
            countryCode: nil,
            beaconInterval: nil,
            isIBSS: false,
            informationElementSummary: nil,
            channelUtilizationPercent: nil,
            associatedStationCount: nil,
            firstSeenAt: Date(),
            lastSeenAt: Date(),
            seenCount: 1
        )
    }
}
