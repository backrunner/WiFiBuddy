import Foundation

enum WiFiBand: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case band2GHz = "2.4GHz"
    case band5GHz = "5GHz"
    case band6GHz = "6GHz"

    var id: String { rawValue }

    /// Display label with the unit spelled out ("2.4 GHz"). Distinct from
    /// `rawValue`, which stays compact for persistence and identifiers.
    var title: String {
        switch self {
        case .band2GHz:
            "2.4 GHz"
        case .band5GHz:
            "5 GHz"
        case .band6GHz:
            "6 GHz"
        }
    }

    var shortTitle: String {
        switch self {
        case .band2GHz:
            "2.4"
        case .band5GHz:
            "5"
        case .band6GHz:
            "6"
        }
    }

    var sortOrder: Int {
        switch self {
        case .band2GHz:
            0
        case .band5GHz:
            1
        case .band6GHz:
            2
        }
    }

    func centerFrequencyMHz(for channelNumber: Int) -> Int? {
        switch self {
        case .band2GHz:
            if channelNumber == 14 {
                return 2484
            }
            guard (1...13).contains(channelNumber) else { return nil }
            return 2407 + (channelNumber * 5)
        case .band5GHz:
            guard channelNumber > 0 else { return nil }
            return 5000 + (channelNumber * 5)
        case .band6GHz:
            guard channelNumber > 0 else { return nil }
            return 5950 + (channelNumber * 5)
        }
    }
}

enum WiFiChannelWidth: Int, CaseIterable, Codable, Hashable, Sendable {
    case unknown = 0
    case mhz20 = 20
    case mhz40 = 40
    case mhz80 = 80
    case mhz160 = 160

    var label: String {
        switch self {
        case .unknown:
            String(localized: "Unknown")
        case .mhz20:
            "20 MHz"
        case .mhz40:
            "40 MHz"
        case .mhz80:
            "80 MHz"
        case .mhz160:
            "160 MHz"
        }
    }

    var bandwidthMHz: Double {
        switch self {
        case .unknown:
            20
        case .mhz20:
            20
        case .mhz40:
            40
        case .mhz80:
            80
        case .mhz160:
            160
        }
    }

    func displaySpanInChannelSteps(for band: WiFiBand) -> Double {
        let channelStepMHz: Double = switch band {
        case .band2GHz:
            5
        case .band5GHz, .band6GHz:
            20
        }

        return bandwidthMHz / channelStepMHz
    }
}

enum WiFiSecurity: String, CaseIterable, Codable, Hashable, Sendable {
    case none
    case wep
    case wpa
    case wpa2
    case wpa3
    case mixed
    case owe
    case enterprise
    case unknown

    var shortLabel: String {
        switch self {
        case .none:
            String(localized: "Open")
        case .wep:
            "WEP"
        case .wpa:
            "WPA"
        case .wpa2:
            "WPA2"
        case .wpa3:
            "WPA3"
        case .mixed:
            String(localized: "Mixed")
        case .owe:
            "OWE"
        case .enterprise:
            String(localized: "Enterprise")
        case .unknown:
            String(localized: "Unknown")
        }
    }
}

enum WiFiPHYMode: String, CaseIterable, Codable, Hashable, Sendable {
    case unknown
    case a = "802.11a"
    case b = "802.11b"
    case g = "802.11g"
    case n = "802.11n"
    case ac = "802.11ac"
    case ax = "802.11ax"
}

enum WiFiSignalQuality: String, CaseIterable, Codable, Hashable, Sendable {
    case excellent
    case good
    case fair
    case weak

    var label: String {
        switch self {
        case .excellent:
            String(localized: "Excellent")
        case .good:
            String(localized: "Good")
        case .fair:
            String(localized: "Fair")
        case .weak:
            String(localized: "Weak")
        }
    }
}

struct RSSISample: Hashable, Sendable {
    let timestamp: Date
    let rssi: Int
}

/// In-memory per-network RSSI history fed by every successful scan pass.
/// Nothing is persisted; the buffer exists to draw the detail pane's
/// signal-history sparkline.
struct SignalHistory: Hashable, Sendable {
    static let maxSamplesPerNetwork = 120

    private(set) var samplesByNetwork: [String: [RSSISample]] = [:]

    mutating func record(_ observations: [NetworkObservation], at date: Date) {
        let liveIDs = Set(observations.map(\.id))
        samplesByNetwork = samplesByNetwork.filter { liveIDs.contains($0.key) }

        for observation in observations {
            var samples = samplesByNetwork[observation.id] ?? []
            samples.append(RSSISample(timestamp: date, rssi: observation.rssi))
            if samples.count > Self.maxSamplesPerNetwork {
                samples.removeFirst(samples.count - Self.maxSamplesPerNetwork)
            }
            samplesByNetwork[observation.id] = samples
        }
    }

    func samples(for networkID: String) -> [RSSISample] {
        samplesByNetwork[networkID] ?? []
    }
}

struct NetworkObservation: Identifiable, Hashable, Codable, Sendable {
    typealias ID = String

    let id: ID
    let ssid: String?
    let bssid: String?
    let band: WiFiBand
    let channelNumber: Int
    let channelWidth: WiFiChannelWidth
    let rssi: Int
    let noise: Int?
    let security: WiFiSecurity
    let phyModes: [WiFiPHYMode]
    let countryCode: String?
    let beaconInterval: Int?
    let isIBSS: Bool
    let informationElementSummary: String?
    /// Parsed from the QBSS Load information element when the AP advertises
    /// it: 0–100 channel-busy percentage and the associated client count.
    let channelUtilizationPercent: Int?
    let associatedStationCount: Int?
    let firstSeenAt: Date
    let lastSeenAt: Date
    let seenCount: Int

    var preferredSSID: String? {
        ssid?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }

    var hasVisibleName: Bool {
        preferredSSID != nil
    }

    var displayName: String {
        preferredSSID ?? bssid?.uppercased() ?? String(localized: "Hidden Network")
    }

    var snr: Int? {
        guard let noise else { return nil }
        return rssi - noise
    }

    var signalQuality: WiFiSignalQuality {
        switch rssi {
        case -50...0:
            .excellent
        case -60 ..< -50:
            .good
        case -70 ..< -60:
            .fair
        default:
            .weak
        }
    }

    var primaryPHYLabel: String {
        phyModes.first?.rawValue ?? WiFiPHYMode.unknown.rawValue
    }

    var centerFrequencyMHz: Int? {
        band.centerFrequencyMHz(for: channelNumber)
    }

    var centerFrequencyLabel: String {
        guard let centerFrequencyMHz else { return String(localized: "Unknown") }
        return "\(centerFrequencyMHz) MHz"
    }
}

struct FavoriteNetwork: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let ssid: String?
    let bssid: String?
    let alias: String?
    let starredAt: Date
}

struct CurrentConnection: Hashable, Codable, Sendable {
    let interfaceName: String
    let interfaceMACAddress: String?
    let ssid: String?
    let bssid: String?
    let countryCode: String?
    let channelNumber: Int?
    let band: WiFiBand?
    let channelWidth: WiFiChannelWidth
    let rssi: Int?
    let noise: Int?
    let security: WiFiSecurity
    let phyMode: WiFiPHYMode
    let transmitRateMbps: Double

    var snr: Int? {
        guard let rssi, let noise else { return nil }
        return rssi - noise
    }
}

struct WiFiInterfaceSummary: Hashable, Codable, Sendable {
    let interfaceName: String
    let powerOn: Bool
    let serviceActive: Bool
    let countryCode: String?
    let currentBand: WiFiBand?
    let currentChannel: Int?
    let supportedChannelsByBand: [WiFiBand: [Int]]

    func supportedChannels(for band: WiFiBand) -> [Int] {
        supportedChannelsByBand[band] ?? []
    }
}

/// Router / DHCP / DNS / IP addressing details for the interface that owns
/// the current connection, read from the SystemConfiguration dynamic store.
/// Every field is optional — whatever the system doesn't report simply
/// isn't shown.
struct NetworkServiceDetails: Hashable, Sendable {
    var ipv4Address: String?
    var subnetMask: String?
    var routerAddress: String?
    var dhcpServerAddress: String?
    var dnsServers: [String] = []
    var ipv6Addresses: [String] = []

    var isEmpty: Bool {
        ipv4Address == nil
            && subnetMask == nil
            && routerAddress == nil
            && dhcpServerAddress == nil
            && dnsServers.isEmpty
            && ipv6Addresses.isEmpty
    }
}

enum WiFiEnvironmentStatus: Hashable, Sendable {
    case idle
    case scanning
    case ready
    case noInterface
    case wifiDisabled
    case failed(String)
}

struct WiFiEnvironmentSnapshot: Hashable, Sendable {
    var status: WiFiEnvironmentStatus
    var interfaceSummary: WiFiInterfaceSummary?
    var observations: [NetworkObservation]
    var currentConnection: CurrentConnection?
    var lastScanDate: Date?

    static let idle = WiFiEnvironmentSnapshot(
        status: .idle,
        interfaceSummary: nil,
        observations: [],
        currentConnection: nil,
        lastScanDate: nil
    )

    func updatingStatus(_ status: WiFiEnvironmentStatus) -> WiFiEnvironmentSnapshot {
        var copy = self
        copy.status = status
        return copy
    }

    var shouldShowTransientScanningState: Bool {
        switch status {
        case .idle, .scanning, .ready:
            true
        case .noInterface, .wifiDisabled, .failed:
            observations.isEmpty == false || interfaceSummary != nil
        }
    }
}

extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }

    var normalizedRegionCode: String? {
        trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .nilIfEmpty
    }
}
