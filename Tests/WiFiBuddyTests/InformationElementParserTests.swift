import Foundation
import Testing
@testable import WiFiBuddy

@Suite("Information element parser")
struct InformationElementParserTests {
    @Test("Parses QBSS load element")
    func parsesQBSSLoad() {
        // SSID IE (id 0, len 3, "foo") + QBSS Load (id 11, len 5):
        // stationCount = 7 (LE), utilization = 128/255 ≈ 50%.
        var data = Data([0, 3]) + "foo".data(using: .utf8)!
        data.append(contentsOf: [11, 5, 7, 0, 128, 0, 0])

        let load = InformationElementParser.qbssLoad(from: data)
        #expect(load?.stationCount == 7)
        #expect(load?.utilizationPercent == 50)
    }

    @Test("Returns nil without QBSS element")
    func returnsNilWithoutQBSS() {
        var data = Data([0, 3]) + "bar".data(using: .utf8)!
        data.append(contentsOf: [1, 2, 0x82, 0x84])
        #expect(InformationElementParser.qbssLoad(from: data) == nil)
        #expect(InformationElementParser.qbssLoad(from: nil) == nil)
        #expect(InformationElementParser.qbssLoad(from: Data()) == nil)
    }

    @Test("Truncated element is rejected safely")
    func truncatedElementRejected() {
        // Declares a 20-byte payload but only carries 2 bytes.
        let data = Data([11, 20, 1, 0])
        #expect(InformationElementParser.qbssLoad(from: data) == nil)
    }
}

@Suite("Signal quality from RSSI")
struct WiFiSignalQualityTests {
    @Test("Threshold boundaries")
    func thresholds() {
        #expect(quality(rssi: -45) == .excellent)
        #expect(quality(rssi: -50) == .excellent)
        #expect(quality(rssi: -51) == .good)
        #expect(quality(rssi: -60) == .good)
        #expect(quality(rssi: -61) == .fair)
        #expect(quality(rssi: -70) == .fair)
        #expect(quality(rssi: -71) == .weak)
        #expect(quality(rssi: -85) == .weak)
    }

    private func quality(rssi: Int) -> WiFiSignalQuality {
        NetworkObservation(
            id: "id",
            ssid: "ssid",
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
        ).signalQuality
    }
}
