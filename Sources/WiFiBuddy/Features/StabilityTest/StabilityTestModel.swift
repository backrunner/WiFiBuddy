import Foundation
import Observation

/// Carries the connected network's context from the inspector into the
/// stability-test window when the tool button opens it.
@MainActor
@Observable
final class StabilityTestCoordinator {
    var networkName = ""
    var gatewayAddress: String?
    var dnsServers: [String] = []

    func configure(networkName: String, gateway: String?, dnsServers: [String]) {
        self.networkName = networkName
        self.gatewayAddress = gateway
        self.dnsServers = dnsServers
    }
}

/// Drives one stability-test session: owns the ping engine, the rolling
/// sample buffer and the cumulative statistics shown in the window.
@MainActor
@Observable
final class StabilityTestModel {
    enum Target: String, CaseIterable, Identifiable, Hashable {
        case gateway
        case dns
        case custom

        var id: String { rawValue }

        var title: String {
            switch self {
            case .gateway:
                String(localized: "Gateway")
            case .dns:
                String(localized: "DNS Server")
            case .custom:
                String(localized: "Custom")
            }
        }
    }

    /// Keep the chart responsive on long runs: the full statistics still
    /// cover every sample, only the drawn history is capped.
    static let maxDrawnSamples = 360

    var selectedTarget: Target = .gateway
    var customHost = ""
    /// ICMP echo payload size in bytes (without the 8-byte header).
    /// Applied when a test session starts.
    var payloadSize = 48
    private(set) var isRunning = false
    private(set) var samples: [PingSample] = []
    private(set) var statistics = PingStatistics()
    private(set) var startedAt: Date?
    private(set) var failureMessage: String?

    private var session: ICMPPingSession?
    private var sequence = 0
    private var rssiProvider: (() -> Int?)?

    func availableTargets(coordinator: StabilityTestCoordinator) -> [Target] {
        Target.allCases.filter { target in
            switch target {
            case .gateway:
                coordinator.gatewayAddress != nil
            case .dns:
                coordinator.dnsServers.isEmpty == false
            case .custom:
                true
            }
        }
    }

    func resolvedHost(coordinator: StabilityTestCoordinator) -> String? {
        switch selectedTarget {
        case .gateway:
            coordinator.gatewayAddress
        case .dns:
            coordinator.dnsServers.first
        case .custom:
            customHostPort(coordinator: coordinator)?.host
        }
    }

    /// Host plus probe ports per target. The gateway usually answers on
    /// 80/443/53 (open or refused — both give an RTT); a DNS server is
    /// probed on its service ports; custom targets accept a `host:port`
    /// override.
    private func customHostPort(coordinator: StabilityTestCoordinator) -> (host: String, ports: [UInt16])? {
        let trimmed = customHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }
        if let colon = trimmed.lastIndex(of: ":") {
            let host = String(trimmed[..<colon])
            let portText = String(trimmed[trimmed.index(after: colon)...])
            if let port = UInt16(portText), host.isEmpty == false {
                return (host, [port])
            }
        }
        return (trimmed, [80, 443, 53])
    }

    private func probePorts(coordinator: StabilityTestCoordinator) -> [UInt16] {
        switch selectedTarget {
        case .gateway:
            [80, 443, 53]
        case .dns:
            [53, 853, 443]
        case .custom:
            customHostPort(coordinator: coordinator)?.ports ?? [80, 443, 53]
        }
    }

    func setRSSIProvider(_ provider: @escaping () -> Int?) {
        self.rssiProvider = provider
    }

    func startTest(coordinator: StabilityTestCoordinator) {
        guard isRunning == false, let host = resolvedHost(coordinator: coordinator) else { return }

        isRunning = true

        // Restarting after a stop begins a fresh session: drop the previous
        // run's samples instead of appending to them.
        samples = []
        statistics = PingStatistics()
        startedAt = Date()
        failureMessage = nil
        sequence = 0

        let engine = ICMPPingSession()
        session = engine
        engine.start(host: host, payloadSize: payloadSize) { [weak self] result in
            Task { @MainActor in
                self?.handle(result)
            }
        }
    }

    func stopTest() {
        session?.stop()
        session = nil
        isRunning = false
    }

    private func handle(_ result: ICMPPingSession.Result) {
        guard isRunning else { return }

        switch result {
        case .reply(let replySequence, let latencyMs):
            append(PingSample(sequence: replySequence, timestamp: Date(), latencyMs: latencyMs, rssi: getCurrentRSSI()))
        case .timeout(let timeoutSequence):
            append(PingSample(sequence: timeoutSequence, timestamp: Date(), latencyMs: nil, rssi: getCurrentRSSI()))
        case .failure:
            failureMessage = String(localized: "Could not resolve the target host.")
            stopTest()
        }
    }

    private func getCurrentRSSI() -> Int? {
        rssiProvider?()
    }

    private func append(_ sample: PingSample) {
        sequence += 1
        statistics.record(sample)
        samples.append(sample)
        if samples.count > Self.maxDrawnSamples {
            samples.removeFirst(samples.count - Self.maxDrawnSamples)
        }
    }
}
