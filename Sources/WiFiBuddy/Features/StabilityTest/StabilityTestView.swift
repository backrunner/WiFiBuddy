import AppKit
import SwiftUI

struct StabilityTestView: View {
    @Environment(StabilityTestCoordinator.self) private var coordinator
    @Environment(WiFiScanService.self) private var wifiScanService
    @Environment(\.colorScheme) private var colorScheme
    @State private var model = StabilityTestModel()

    /// Shared height for the header's action buttons so the glass gear and
    /// the start/stop capsule line up exactly.
    private static let controlHeight: CGFloat = 32

    var body: some View {
        ZStack {
            // Plain canvas gradient — unlike WiFiBuddyChromeBackground's blurred
            // accent circles, this has no intrinsic layout size, so the compact
            // window can hug its content exactly.
            WiFiBuddyTokens.canvasGradient(for: colorScheme)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: WiFiBuddyTokens.Spacing.regular) {
                headerRow
                targetRow
                chartCard
                metricsRow
            }
            .wifiBuddyPanel(padding: WiFiBuddyTokens.Spacing.regular)
            .padding(.top, 10)
            .padding(.horizontal, WiFiBuddyTokens.Spacing.regular)
            .padding(.bottom, WiFiBuddyTokens.Spacing.regular)
        }
        .background(WindowDragEnabler())
        .frame(width: 600, height: 468)
        .onAppear {
            model.setRSSIProvider { [wifiScanService] in
                wifiScanService.snapshot.currentConnection?.rssi
            }
        }
        .onDisappear {
            model.stopTest()
        }
    }

    // MARK: - Header

    @ViewBuilder
    private var headerRow: some View {
        HStack(alignment: .center, spacing: WiFiBuddyTokens.Spacing.compact) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.blue, .cyan],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 36, height: 36)

                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Stability Test")
                    .font(.headline.weight(.semibold))

                HStack(spacing: 5) {
                    Image(systemName: "wifi")
                        .font(.caption2)
                    Text(coordinator.networkName)
                        .font(.caption)

                    if model.isRunning {
                        Circle()
                            .fill(.green)
                            .frame(width: 6, height: 6)
                            .overlay(
                                Circle()
                                    .stroke(.green.opacity(0.4), lineWidth: 2)
                                    .scaleEffect(model.isRunning ? 1.6 : 1.0)
                                    .opacity(model.isRunning ? 0.0 : 1.0)
                                    .animation(
                                        .easeInOut(duration: 1.2).repeatForever(autoreverses: false),
                                        value: model.isRunning
                                    )
                            )
                    }
                }
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            advancedButton
            startStopButton
        }
    }

    // MARK: - Advanced Settings

    @State private var showsAdvanced = false

    @ViewBuilder
    private var advancedButton: some View {
        let label = Image(systemName: "gearshape")
            .font(.system(size: 13, weight: .semibold))

        Group {
            if #available(macOS 26.0, *) {
                Button {
                    showsAdvanced.toggle()
                } label: {
                    label
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .frame(width: Self.controlHeight, height: Self.controlHeight)
            } else {
                Button {
                    showsAdvanced.toggle()
                } label: {
                    label
                        .foregroundStyle(.secondary)
                        .frame(width: Self.controlHeight, height: Self.controlHeight)
                        .background(.thinMaterial, in: Circle())
                        .overlay(
                            Circle()
                                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .help("Advanced probe settings")
        .popover(isPresented: $showsAdvanced, arrowEdge: .bottom) {
            advancedPanel
        }
    }

    private var payloadSizeBinding: Binding<Double> {
        Binding(
            get: { Double(model.payloadSize) },
            set: { model.payloadSize = max(16, Int(($0 + 4) / 8) * 8) }
        )
    }

    @ViewBuilder
    private var advancedPanel: some View {
        VStack(alignment: .leading, spacing: WiFiBuddyTokens.Spacing.compact) {
            Text("Advanced")
                .font(.headline)

            HStack {
                Text("Payload")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text("\(model.payloadSize) B")
                    .font(.callout.weight(.semibold).monospacedDigit())
            }

            // Continuous slider (a discrete `step` renders tick marks on
            // macOS); the binding snaps the value to 8-byte alignment.
            Slider(value: payloadSizeBinding, in: 16...1472)
                .disabled(model.isRunning)

            Text(model.isRunning
                ? "ICMP payload bytes per ping. Stop the test to change it."
                : "ICMP payload bytes per ping. Larger sizes stress MTU and fragmentation.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(WiFiBuddyTokens.Spacing.regular)
        .frame(width: 260)
    }

    @ViewBuilder
    private var startStopButton: some View {
        let action = {
            if model.isRunning {
                model.stopTest()
            } else {
                model.startTest(coordinator: coordinator)
            }
        }
        let label = HStack(spacing: 6) {
            Image(systemName: model.isRunning ? "stop.fill" : "play.fill")
                .font(.caption.weight(.bold))
            Text(model.isRunning ? "Stop Test" : "Start Test")
                .font(.callout.weight(.semibold))
        }

        if #available(macOS 26.0, *) {
            Button(action: action, label: { label })
                .buttonStyle(.glassProminent)
                .tint(model.isRunning ? .red : .blue)
                .frame(height: Self.controlHeight)
                .disabled(model.resolvedHost(coordinator: coordinator) == nil)
        } else {
            Button(action: action, label: {
                label
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: Self.controlHeight)
                    .background {
                        if model.isRunning {
                            Capsule().fill(Color.red)
                        } else {
                            Capsule().fill(
                                LinearGradient(
                                    colors: [.blue, .cyan],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                        }
                    }
            })
            .buttonStyle(.plain)
            .disabled(model.resolvedHost(coordinator: coordinator) == nil)
        }
    }

    // MARK: - Target

    @ViewBuilder
    private var targetRow: some View {
        HStack(spacing: WiFiBuddyTokens.Spacing.compact) {
            SegmentedSelector(
                options: model.availableTargets(coordinator: coordinator),
                selection: $model.selectedTarget,
                titleKeyPath: \.title
            )
            .disabled(model.isRunning)

            if model.selectedTarget == .custom {
                TextField("Host or IP", text: $model.customHost)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .frame(width: 140)
                    .disabled(model.isRunning)
            }

            Spacer(minLength: 0)

            if let failureMessage = model.failureMessage {
                Label(failureMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(1)
            } else if let host = model.resolvedHost(coordinator: coordinator) {
                Label(host, systemImage: "network")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    // MARK: - Chart

    @ViewBuilder
    private var chartCard: some View {
        VStack(alignment: .leading, spacing: WiFiBuddyTokens.Spacing.tight) {
            HStack {
                Text("Signal & Latency")
                    .font(.callout.weight(.semibold))

                Spacer(minLength: 0)

                HStack(spacing: WiFiBuddyTokens.Spacing.tight) {
                    MiniStatCapsule(icon: "arrow.up", value: "\(model.statistics.sent)", color: .blue)
                    MiniStatCapsule(icon: "arrow.down", value: "\(model.statistics.received)", color: .green)

                    if let startedAt = model.startedAt {
                        let elapsed = Date().timeIntervalSince(startedAt)
                        let hours = Int(elapsed) / 3600
                        let minutes = (Int(elapsed) % 3600) / 60
                        let seconds = Int(elapsed) % 60
                        MiniStatCapsule(
                            icon: "clock",
                            value: hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, seconds) : String(format: "%d:%02d", minutes, seconds),
                            color: .orange
                        )
                    }
                }

                HStack(spacing: WiFiBuddyTokens.Spacing.compact) {
                    Label("ms", systemImage: "circle.fill")
                        .foregroundStyle(.blue)
                    Label("dBm", systemImage: "circle.fill")
                        .foregroundStyle(.orange)
                }
                .font(.caption2.weight(.medium))
                .labelStyle(ChartLegendLabelStyle())
                .padding(.leading, WiFiBuddyTokens.Spacing.tight)
            }

            DualAxisChart(
                samples: model.samples,
                statistics: model.statistics
            )
            .frame(height: 190)
        }
        .wifiBuddyInsetPanel(padding: WiFiBuddyTokens.Spacing.compact)
    }

    // MARK: - Metrics

    @ViewBuilder
    private var metricsRow: some View {
        HStack(spacing: 0) {
            StatBlock(
                label: "Loss",
                value: String(format: "%.1f%%", model.statistics.lossPercent),
                status: lossStatus,
                color: lossStatusColor
            )

            VerticalMetricDivider(height: 34)

            StatBlock(
                label: "Avg",
                value: String(format: "%.0f ms", model.statistics.averageMs ?? 0),
                status: avgLatencyStatus,
                color: avgLatencyStatusColor
            )

            VerticalMetricDivider(height: 34)

            StatBlock(
                label: "Jitter",
                value: String(format: "%.1f ms", model.statistics.jitterMs ?? 0),
                status: jitterStatus,
                color: jitterStatusColor
            )

            VerticalMetricDivider(height: 34)

            StatBlock(
                label: "Range",
                value: rangeText,
                status: nil,
                color: .primary
            )
        }
        .wifiBuddyInsetPanel(padding: WiFiBuddyTokens.Spacing.compact)
    }

    // MARK: - Helper Properties

    private var lossStatus: String {
        let rate = model.statistics.lossPercent
        if rate == 0 { return "Excellent" }
        if rate < 1 { return "Good" }
        if rate < 5 { return "Fair" }
        return "Poor"
    }

    private var lossStatusColor: Color {
        let rate = model.statistics.lossPercent
        if rate == 0 { return .green }
        if rate < 1 { return .blue }
        if rate < 5 { return .orange }
        return .red
    }

    private var avgLatencyStatus: String {
        guard let avg = model.statistics.averageMs else { return "N/A" }
        if avg < 10 { return "Excellent" }
        if avg < 30 { return "Good" }
        if avg < 100 { return "Fair" }
        return "Poor"
    }

    private var avgLatencyStatusColor: Color {
        guard let avg = model.statistics.averageMs else { return .gray }
        if avg < 10 { return .green }
        if avg < 30 { return .blue }
        if avg < 100 { return .orange }
        return .red
    }

    private var jitterStatus: String {
        guard let jitter = model.statistics.jitterMs else { return "N/A" }
        if jitter < 5 { return "Very Stable" }
        if jitter < 15 { return "Stable" }
        if jitter < 30 { return "Unstable" }
        return "Very Unstable"
    }

    private var jitterStatusColor: Color {
        guard let jitter = model.statistics.jitterMs else { return .gray }
        if jitter < 5 { return .green }
        if jitter < 15 { return .blue }
        if jitter < 30 { return .orange }
        return .red
    }

    private var rangeText: String {
        if let min = model.statistics.minMs, let max = model.statistics.maxMs {
            return String(format: "%.0f - %.0f ms", min, max)
        }
        return "—"
    }
}

// MARK: - Supporting Views

/// One segment of the compact metrics strip: label, large value, tiny status.
private struct StatBlock: View {
    let label: String
    let value: String
    let status: String?
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(status ?? " ")
                .font(.caption2.weight(.medium))
                .foregroundStyle(status == nil ? .clear : color)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct MiniStatCapsule: View {
    let icon: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(color)
            Text(value)
                .font(.caption.weight(.medium).monospacedDigit())
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(color.opacity(0.1), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.3), lineWidth: 1))
    }
}

/// Renders chart legend entries as a small colored dot followed by the label.
private struct ChartLegendLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
                .font(.system(size: 6))
            configuration.title
        }
    }
}

/// Frameless-window plumbing: draggable from anywhere, content extended into
/// the (transparent) title-bar area so there is no dead strip at the top, and
/// zoom disabled so the fixed-size compact layout cannot be resized.
private struct WindowDragEnabler: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            configure(window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            guard let window = nsView.window else { return }
            configure(window)
        }
    }

    private func configure(_ window: NSWindow) {
        window.isMovableByWindowBackground = true
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        window.standardWindowButton(.zoomButton)?.isEnabled = false
    }
}

