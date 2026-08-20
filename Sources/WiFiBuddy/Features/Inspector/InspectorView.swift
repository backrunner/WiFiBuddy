import SwiftUI

struct InspectorView: View {
    @Environment(AppNavigationModel.self) private var navigation
    @Environment(WiFiScanService.self) private var wifiScanService
    @Environment(FavoritesService.self) private var favoritesService
    @Environment(StabilityTestCoordinator.self) private var stabilityCoordinator
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Group {
            if let selectedObservation {
                ScrollView {
                    VStack(alignment: .leading, spacing: WiFiBuddyTokens.Spacing.regular) {
                        summaryView(for: selectedObservation)
                        snapshotSection(for: selectedObservation)
                        signalHistorySection(for: selectedObservation)
                        identitySection(for: selectedObservation)
                        observationSection(for: selectedObservation)

                        if isCurrentConnection(selectedObservation) {
                            currentConnectionSection
                        }
                    }
                    // Symmetric insets; the overlay scroll bar floats inside
                    // the trailing margin like it does in the sidebar list.
                    .padding(.horizontal, WiFiBuddyTokens.Spacing.panelPadding)
                    .padding(.vertical, WiFiBuddyTokens.Spacing.panelPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.automatic)
                // No inner panel padding — the scroll view and its edge fade
                // span the whole container, same as the sidebar list.
                .wifiBuddyScrollFade(cornerRadius: WiFiBuddyTokens.CornerRadius.panel)
                .clipShape(RoundedRectangle(cornerRadius: WiFiBuddyTokens.CornerRadius.panel, style: .continuous))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .frame(minHeight: 0)
            } else {
                emptyStateView
                    .padding(WiFiBuddyTokens.Spacing.panelPadding)
            }
        }
        .wifiBuddyPanel(padding: 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .frame(minHeight: 0)
    }

    @ViewBuilder
    private var emptyStateView: some View {
        let snapshot = wifiScanService.snapshot
        if case .idle = snapshot.status {
            CenteredModuleStateView(
                title: "Preparing Network Detail",
                message: "Waiting for the first scan to finish — details will appear as soon as a network is picked up.",
                systemImage: "wifi",
                showsProgress: true
            )
        } else if case .scanning = snapshot.status, snapshot.observations.isEmpty {
            CenteredModuleStateView(
                title: "Preparing Network Detail",
                message: "Waiting for the first scan to finish — details will appear as soon as a network is picked up.",
                systemImage: "wifi",
                showsProgress: true
            )
        } else if case .ready = snapshot.status, snapshot.observations.isEmpty {
            CenteredModuleStateView(
                title: "No Visible Networks",
                message: "Run another scan or move to a location with nearby Wi-Fi activity.",
                systemImage: "wifi.exclamationmark"
            )
        } else {
            CenteredModuleStateView(
                title: "Select a Wi-Fi Network",
                message: "Choose a network from the sidebar or click a signal curve to inspect its details.",
                systemImage: "cursorarrow.click.2"
            )
        }
    }

    private var selectedObservation: NetworkObservation? {
        wifiScanService.snapshot.observations.first { $0.id == navigation.selectedNetworkID }
    }

    @ViewBuilder
    private func summaryView(for observation: NetworkObservation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(observation.displayName)
                            .font(.title2.weight(.semibold))
                            .lineLimit(1)

                        if favoritesService.containsPersistedFavorite(observation) {
                            FavoriteHighlightTag()
                        }

                        if isCurrentConnection(observation) {
                            ConnectedHighlightTag()
                        }
                    }

                    if let warning = securityWarning(for: observation.security) {
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                }

                Spacer(minLength: 0)

                if isCurrentConnection(observation) {
                    Button {
                        openStabilityTest(for: observation)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Stability Test")
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.thinMaterial, in: Capsule())
                        .overlay(
                            Capsule()
                                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Open a window to probe this connection's stability")
                }

                BandBadge(band: observation.band)
            }
        }
    }

    private func openStabilityTest(for observation: NetworkObservation) {
        stabilityCoordinator.configure(
            networkName: observation.displayName,
            gateway: wifiScanService.serviceDetails?.routerAddress,
            dnsServers: wifiScanService.serviceDetails?.dnsServers ?? []
        )
        openWindow(id: "stability-test")
    }

    private func snapshotSection(for observation: NetworkObservation) -> some View {
        SectionContainer(title: "Live Snapshot") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 10)], spacing: 10) {
                MetricBadge(title: "RSSI", value: WiFiBuddyFormatters.dbm(observation.rssi), systemImage: "waveform", tint: .mint)
                MetricBadge(title: "Noise", value: formatOptionalDbm(observation.noise), systemImage: "speaker.slash", tint: .orange)
                MetricBadge(title: "SNR", value: formatOptionalInteger(observation.snr), systemImage: "plus.forwardslash.minus", tint: .green)
                MetricBadge(title: "Channel", value: "\(observation.channelNumber)", systemImage: "dot.radiowaves.left.and.right", tint: WiFiBuddyTokens.bandColor(observation.band))
                MetricBadge(title: "Center", value: observation.centerFrequencyLabel, systemImage: "point.3.connected.trianglepath.dotted", tint: .blue)
                MetricBadge(title: "Width", value: observation.channelWidth.label, systemImage: "arrow.left.and.right", tint: .indigo)
                MetricBadge(title: "Security", value: observation.security.shortLabel, systemImage: "lock", tint: .orange)
                MetricBadge(title: "PHY", value: observation.primaryPHYLabel, systemImage: "antenna.radiowaves.left.and.right", tint: .teal)
                MetricBadge(title: "Quality", value: observation.signalQuality.label, systemImage: "cellularbars", tint: .purple)
                MetricBadge(
                    title: "Country Code",
                    value: observation.countryCode ?? wifiScanService.snapshot.interfaceSummary?.countryCode ?? String(localized: "Unavailable"),
                    systemImage: "globe",
                    tint: .cyan
                )
            }
        }
    }

    @ViewBuilder
    private func signalHistorySection(for observation: NetworkObservation) -> some View {
        let samples = wifiScanService.signalHistory.samples(for: observation.id)
        if samples.count >= 2 {
            SectionContainer(title: "Signal History") {
                VStack(alignment: .leading, spacing: 10) {
                    SignalHistorySparkline(samples: samples)
                        .frame(height: 96)

                    let rssiValues = samples.map(\.rssi)
                    let rangeText = "\(rssiValues.min() ?? 0) … \(rssiValues.max() ?? 0) dBm"
                    VStack(alignment: .leading, spacing: 8) {
                        KeyValueLine(title: "Samples", value: WiFiBuddyFormatters.integer(samples.count))
                        Divider()
                        KeyValueLine(title: "Range", value: rangeText)
                    }
                    .wifiBuddyInsetPanel(padding: 12)
                }
            }
        }
    }

    private func securityWarning(for security: WiFiSecurity) -> LocalizedStringKey? {
        switch security {
        case .none:
            "This network is open — traffic is not encrypted."
        case .wep:
            "WEP is outdated and insecure."
        default:
            nil
        }
    }

    private func identitySection(for observation: NetworkObservation) -> some View {
        SectionContainer(title: "Network Details") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(identityRows(for: observation).enumerated()), id: \.offset) { index, row in
                    KeyValueLine(title: row.title, value: row.value)

                    if index < identityRows(for: observation).count - 1 {
                        Divider()
                    }
                }
            }
            .wifiBuddyInsetPanel(padding: 12)
        }
    }

    @ViewBuilder
    private func observationSection(for observation: NetworkObservation) -> some View {
        let rows = observationRows(for: observation)
        if !rows.isEmpty {
            SectionContainer(title: "Observation") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        KeyValueLine(title: row.title, value: row.value)

                        if index < rows.count - 1 {
                            Divider()
                        }
                    }
                }
                .wifiBuddyInsetPanel(padding: 12)
            }
        }
    }

    @ViewBuilder
    private var currentConnectionSection: some View {
        if let currentConnection = wifiScanService.snapshot.currentConnection {
            SectionContainer(title: "Current Link") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(currentConnectionRows(currentConnection).enumerated()), id: \.offset) { index, row in
                        KeyValueLine(title: row.title, value: row.value)

                        if index < currentConnectionRows(currentConnection).count - 1 {
                            Divider()
                        }
                    }
                }
                .wifiBuddyInsetPanel(padding: 12)
            }
        }
    }

    private func identityRows(for observation: NetworkObservation) -> [(title: LocalizedStringKey, value: String)] {
        [
            ("SSID", observation.displayName),
            ("MAC / BSSID", observation.bssid ?? String(localized: "Unavailable")),
            ("Band", observation.band.title),
            ("Channel", "\(observation.channelNumber)"),
            ("Center Frequency", observation.centerFrequencyLabel),
            ("Channel Width", observation.channelWidth.label),
            ("Security", observation.security.shortLabel),
            ("PHY Modes", observation.phyModes.map(\.rawValue).joined(separator: ", ").nilIfEmpty ?? String(localized: "Unknown")),
            ("IBSS", observation.isIBSS ? String(localized: "Yes") : String(localized: "No"))
        ]
    }

    private func observationRows(for observation: NetworkObservation) -> [(title: LocalizedStringKey, value: String)] {
        var rows: [(title: LocalizedStringKey, value: String)] = []
        if let beacon = observation.beaconInterval {
            // 802.11 beacon intervals are in time units of 1.024 ms.
            let milliseconds = Int((Double(beacon) * 1.024).rounded())
            rows.append(("Beacon Interval", String(format: String(localized: "%d TU (≈%d ms)"), beacon, milliseconds)))
        }
        if let utilization = observation.channelUtilizationPercent {
            rows.append(("Channel Utilization", String(format: String(localized: "%d%%"), utilization)))
        }
        if let stationCount = observation.associatedStationCount {
            rows.append(("Associated Clients", WiFiBuddyFormatters.integer(stationCount)))
        }
        if let ie = observation.informationElementSummary {
            rows.append(("Information Elements", ie))
        }
        rows.append(("First Seen", WiFiBuddyFormatters.relativeString(for: observation.firstSeenAt)))
        rows.append(("Last Seen", WiFiBuddyFormatters.relativeString(for: observation.lastSeenAt)))
        rows.append(("Scan Hits", WiFiBuddyFormatters.integer(observation.seenCount)))
        let sameChannelCount = wifiScanService.snapshot.observations.filter { candidate in
            candidate.id != observation.id
                && candidate.band == observation.band
                && candidate.channelNumber == observation.channelNumber
        }.count
        rows.append(("Same-Channel Networks", WiFiBuddyFormatters.integer(sameChannelCount)))
        return rows
    }

    private func currentConnectionRows(_ connection: CurrentConnection) -> [(title: LocalizedStringKey, value: String)] {
        var rows: [(title: LocalizedStringKey, value: String)] = [
            ("Interface", connection.interfaceName),
            ("Interface MAC", connection.interfaceMACAddress ?? String(localized: "Unavailable")),
            ("SSID", connection.ssid?.nilIfEmpty ?? String(localized: "Unavailable")),
            ("MAC / BSSID", connection.bssid ?? String(localized: "Unavailable")),
            ("Channel", connection.channelNumber.map(String.init) ?? String(localized: "Unavailable")),
            ("Width", connection.channelWidth.label),
            ("RSSI", formatOptionalDbm(connection.rssi)),
            ("Noise", formatOptionalDbm(connection.noise)),
            ("SNR", formatOptionalInteger(connection.snr)),
            ("Transmit Rate", WiFiBuddyFormatters.mbps(connection.transmitRateMbps))
        ]

        // Addressing details come from the SystemConfiguration store; any
        // field the system doesn't report is simply left out.
        if let details = wifiScanService.serviceDetails {
            if let ipv4 = details.ipv4Address {
                rows.append(("IPv4 Address", ipv4))
            }
            if let subnet = details.subnetMask {
                rows.append(("Subnet Mask", subnet))
            }
            if let router = details.routerAddress {
                rows.append(("Router", router))
            }
            if let dhcp = details.dhcpServerAddress {
                rows.append(("DHCP Server", dhcp))
            }
            if details.dnsServers.isEmpty == false {
                rows.append(("DNS Servers", details.dnsServers.joined(separator: ", ")))
            }
            if details.ipv6Addresses.isEmpty == false {
                rows.append(("IPv6 Address", details.ipv6Addresses.joined(separator: ", ")))
            }
        }

        return rows
    }

    private func formatOptionalDbm(_ value: Int?) -> String {
        guard let value else { return String(localized: "Unavailable") }
        return WiFiBuddyFormatters.dbm(value)
    }

    private func formatOptionalInteger(_ value: Int?) -> String {
        guard let value else { return String(localized: "Unavailable") }
        return WiFiBuddyFormatters.integer(value)
    }

    private func isFavorite(_ observation: NetworkObservation?) -> Bool {
        favoritesService.isFavorite(observation, currentConnection: wifiScanService.snapshot.currentConnection)
    }

    private func isCurrentConnection(_ observation: NetworkObservation) -> Bool {
        guard let currentConnection = wifiScanService.snapshot.currentConnection else { return false }

        if let bssid = observation.bssid?.uppercased(),
           let currentBSSID = currentConnection.bssid?.uppercased(),
           bssid == currentBSSID {
            return true
        }

        if let ssid = observation.preferredSSID?.uppercased(),
           let currentSSID = currentConnection.ssid?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
           ssid == currentSSID {
            return true
        }

        return false
    }
}

/// Compact RSSI-over-scans chart for the inspector's Signal History
/// section. RSSI is mapped from -90…-30 dBm onto the plot height, with
/// dashed gridline ticks on the leading edge and per-sample nodes when
/// the spacing allows. Hovering snaps to the nearest sample and shows
/// its exact value and timestamp.
private struct SignalHistorySparkline: View {
    let samples: [RSSISample]

    private static let floorDbm = -90.0
    private static let ceilingDbm = -30.0
    private static let tickValues = [-90, -70, -50, -30]
    private static let labelColumnWidth: CGFloat = 30

    @State private var hoveredIndex: Int?

    var body: some View {
        GeometryReader { proxy in
            let plot = plotRect(in: proxy.size)
            let points = normalizedPoints(in: plot)

            ZStack(alignment: .topLeading) {
                // Scale: dashed gridlines + leading dBm tick labels
                Path { path in
                    for tick in Self.tickValues {
                        let y = yPosition(for: tick, in: plot)
                        path.move(to: CGPoint(x: plot.minX, y: y))
                        path.addLine(to: CGPoint(x: plot.maxX, y: y))
                    }
                }
                .stroke(Color.primary.opacity(0.10), style: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))

                ForEach(Self.tickValues, id: \.self) { tick in
                    Text(verbatim: "\(tick)")
                        .font(.system(size: 8))
                        .foregroundStyle(.secondary)
                        .position(x: Self.labelColumnWidth / 2, y: yPosition(for: tick, in: plot))
                }

                if let area = areaPath(points: points, plot: plot) {
                    area.fill(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.28), Color.accentColor.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }

                if let line = linePath(points: points) {
                    line.stroke(Color.accentColor, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                }

                // Sample nodes — only when they won't bleed into each other
                if showsNodes(in: plot) {
                    ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 3, height: 3)
                            .position(point)
                            .opacity(index == hoveredIndex ? 0 : 1)
                    }
                }

                if let last = points.last {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 6, height: 6)
                        .position(last)
                }

                if let hoveredIndex, points.indices.contains(hoveredIndex) {
                    let point = points[hoveredIndex]
                    let sample = samples[hoveredIndex]

                    Path { path in
                        path.move(to: CGPoint(x: point.x, y: plot.minY))
                        path.addLine(to: CGPoint(x: point.x, y: plot.maxY))
                    }
                    .stroke(Color.accentColor.opacity(0.45), lineWidth: 1)

                    Circle()
                        .stroke(Color.accentColor, lineWidth: 2)
                        .background(Circle().fill(Color(nsColor: .windowBackgroundColor)))
                        .frame(width: 9, height: 9)
                        .position(point)

                    tooltip(for: sample)
                        .position(tooltipPosition(for: point, in: plot, container: proxy.size))
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let location):
                    hoveredIndex = nearestIndex(to: location, in: plot)
                case .ended:
                    hoveredIndex = nil
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: WiFiBuddyTokens.CornerRadius.inset, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .clipShape(RoundedRectangle(cornerRadius: WiFiBuddyTokens.CornerRadius.inset, style: .continuous))
        .animation(.easeOut(duration: 0.12), value: hoveredIndex)
        .accessibilityLabel("Signal history chart")
    }

    private func tooltip(for sample: RSSISample) -> some View {
        let time = sample.timestamp.formatted(date: .omitted, time: .standard)
        return Text(verbatim: "\(sample.rssi) dBm · \(time)")
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.primary.opacity(0.10), lineWidth: 0.5)
            )
            .fixedSize()
    }

    private func plotRect(in size: CGSize) -> CGRect {
        CGRect(
            x: Self.labelColumnWidth,
            y: 8,
            width: max(size.width - Self.labelColumnWidth - 6, 1),
            height: max(size.height - 16, 1)
        )
    }

    private func yPosition(for rssi: Int, in plot: CGRect) -> CGFloat {
        let clamped = min(max(Double(rssi), Self.floorDbm), Self.ceilingDbm)
        let fraction = (clamped - Self.floorDbm) / (Self.ceilingDbm - Self.floorDbm)
        return plot.minY + plot.height * (1 - fraction)
    }

    private func showsNodes(in plot: CGRect) -> Bool {
        guard samples.count > 1 else { return false }
        return plot.width / CGFloat(samples.count - 1) >= 10
    }

    private func nearestIndex(to location: CGPoint, in plot: CGRect) -> Int? {
        guard samples.count > 1, plot.width > 0 else { return nil }
        let fraction = (location.x - plot.minX) / plot.width
        return min(max(Int((fraction * CGFloat(samples.count - 1)).rounded()), 0), samples.count - 1)
    }

    private func tooltipPosition(for point: CGPoint, in plot: CGRect, container: CGSize) -> CGPoint {
        // Keep the capsule inside the chart; flip below the node near the top.
        let x = min(max(point.x, plot.minX + 52), plot.maxX - 52)
        let y = point.y > plot.minY + 30 ? point.y - 26 : point.y + 26
        return CGPoint(x: x, y: y)
    }

    private func areaPath(points: [CGPoint], plot: CGRect) -> Path? {
        guard let first = points.first, let last = points.last else { return nil }
        var path = Path()
        path.move(to: CGPoint(x: first.x, y: plot.maxY))
        for point in points {
            path.addLine(to: point)
        }
        path.addLine(to: CGPoint(x: last.x, y: plot.maxY))
        path.closeSubpath()
        return path
    }

    private func linePath(points: [CGPoint]) -> Path? {
        guard let first = points.first else { return nil }
        var path = Path()
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }

    private func normalizedPoints(in plot: CGRect) -> [CGPoint] {
        guard samples.count > 1, plot.width > 0, plot.height > 0 else { return [] }
        return samples.enumerated().map { index, sample in
            CGPoint(
                x: plot.minX + plot.width * CGFloat(index) / CGFloat(samples.count - 1),
                y: yPosition(for: sample.rssi, in: plot)
            )
        }
    }
}
