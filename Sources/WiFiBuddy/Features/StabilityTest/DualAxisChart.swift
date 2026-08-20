import SwiftUI

/// Dual-axis chart showing latency (left Y-axis, ms) and signal strength (right Y-axis, dBm)
struct DualAxisChart: View {
    let samples: [PingSample]
    let statistics: PingStatistics

    @State private var hoveredIndex: Int?
    @State private var animationProgress: CGFloat = 0

    private static let leftLabelWidth: CGFloat = 42
    private static let rightLabelWidth: CGFloat = 48

    var body: some View {
        GeometryReader { proxy in
            let plot = plotRect(in: proxy.size)
            let latencyCeiling = latencyScaleCeiling
            let rssiRange = rssiScaleRange
            let latencyPoints = normalizedLatencyPoints(in: plot, ceiling: latencyCeiling)
            let rssiPoints = normalizedRSSIPoints(in: plot, range: rssiRange)

            ZStack(alignment: .topLeading) {
                // Grid lines
                gridLines(plot: plot, ceiling: latencyCeiling)

                // Y-axis labels (latency - left)
                leftYAxisLabels(plot: plot, ceiling: latencyCeiling)

                // Y-axis labels (RSSI - right)
                rightYAxisLabels(plot: plot, range: rssiRange, containerWidth: proxy.size.width)

                // RSSI area + line
                rssiVisualization(points: rssiPoints, plot: plot)

                // Latency area + line
                latencyVisualization(points: latencyPoints, plot: plot)

                // Timeout markers
                timeoutMarkers(points: latencyPoints, plot: plot)

                // Data points
                if showsNodes(in: plot) {
                    dataPoints(latencyPoints: latencyPoints, rssiPoints: rssiPoints)
                }

                // Average latency reference line
                if let avg = statistics.averageMs, samples.count > 5 {
                    averageReferenceLine(avg: avg, plot: plot, ceiling: latencyCeiling)
                }

                // Hover overlay
                if let hoveredIndex, samples.indices.contains(hoveredIndex) {
                    hoverOverlay(
                        index: hoveredIndex,
                        latencyPoint: latencyPoints[hoveredIndex],
                        rssiPoint: rssiPoints[hoveredIndex],
                        plot: plot,
                        containerSize: proxy.size
                    )
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoveredIndex = nearestIndex(at: location, in: plot)
                case .ended:
                    hoveredIndex = nil
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) {
                animationProgress = 1
            }
        }
        .onChange(of: samples.count) { _, _ in
            animationProgress = 1
        }
    }

    // MARK: - Sub-views

    private func gridLines(plot: CGRect, ceiling: Double) -> some View {
        Path { path in
            for tick in latencyTickValues(ceiling: ceiling) {
                let y = latencyYPosition(for: tick, in: plot, ceiling: ceiling)
                path.move(to: CGPoint(x: plot.minX, y: y))
                path.addLine(to: CGPoint(x: plot.maxX, y: y))
            }
        }
        .stroke(Color.primary.opacity(0.06), style: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
    }

    private func leftYAxisLabels(plot: CGRect, ceiling: Double) -> some View {
        ForEach(latencyTickValues(ceiling: ceiling), id: \.self) { tick in
            HStack(spacing: 2) {
                Text(verbatim: "\(Int(tick))")
                    .font(.system(size: 9, weight: .medium))
                Text("ms")
                    .font(.system(size: 7, weight: .medium))
            }
            .foregroundStyle(.blue.opacity(0.7))
            .frame(width: Self.leftLabelWidth - 8, alignment: .trailing)
            .position(
                x: (Self.leftLabelWidth - 8) / 2,
                y: latencyYPosition(for: tick, in: plot, ceiling: ceiling)
            )
        }
    }

    private func rightYAxisLabels(plot: CGRect, range: (min: Int, max: Int), containerWidth: CGFloat) -> some View {
        ForEach(rssiTickValues(range: range), id: \.self) { tick in
            HStack(spacing: 2) {
                Text(verbatim: "\(tick)")
                    .font(.system(size: 9, weight: .medium))
                Text("dBm")
                    .font(.system(size: 7, weight: .medium))
            }
            .foregroundStyle(.orange.opacity(0.7))
            .frame(width: Self.rightLabelWidth - 8, alignment: .leading)
            .position(
                x: containerWidth - (Self.rightLabelWidth - 8) / 2,
                y: rssiYPosition(for: tick, in: plot, range: range)
            )
        }
    }

    private func rssiVisualization(points: [CGPoint?], plot: CGRect) -> some View {
        Group {
            // Area fill
            if let area = rssiAreaPath(points: points, plot: plot) {
                area.fill(
                    LinearGradient(
                        colors: [
                            Color.orange.opacity(0.15),
                            Color.orange.opacity(0.05),
                            Color.orange.opacity(0.01)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .mask(
                    Rectangle()
                        .size(width: plot.width * animationProgress, height: plot.height)
                        .offset(x: plot.minX, y: plot.minY)
                )
            }

            // Line
            if let line = rssiLinePath(points: points) {
                line.trim(from: 0, to: animationProgress)
                    .stroke(
                        Color.orange.opacity(0.8),
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                    )
            }
        }
    }

    private func latencyVisualization(points: [CGPoint?], plot: CGRect) -> some View {
        Group {
            // Area fill
            if let area = latencyAreaPath(points: points, plot: plot) {
                area.fill(
                    LinearGradient(
                        colors: [
                            Color.blue.opacity(0.25),
                            Color.cyan.opacity(0.12),
                            Color.cyan.opacity(0.02)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .mask(
                    Rectangle()
                        .size(width: plot.width * animationProgress, height: plot.height)
                        .offset(x: plot.minX, y: plot.minY)
                )
            }

            // Line
            if let line = latencyLinePath(points: points) {
                line.trim(from: 0, to: animationProgress)
                    .stroke(
                        LinearGradient(
                            colors: [Color.blue, Color.cyan],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                    )
            }
        }
    }

    private func timeoutMarkers(points: [CGPoint?], plot: CGRect) -> some View {
        ForEach(timeoutPositions(points: points, in: plot), id: \.self) { index in
            let progress = samples.isEmpty ? 1.0 : CGFloat(index) / CGFloat(max(samples.count - 1, 1))
            if progress <= animationProgress {
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.2))
                        .frame(width: 10, height: 10)
                    Image(systemName: "xmark")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(.red)
                }
                .position(x: xPosition(for: index, in: plot), y: plot.maxY - 5)
                .transition(.scale.combined(with: .opacity))
            }
        }
    }

    private func dataPoints(latencyPoints: [CGPoint?], rssiPoints: [CGPoint?]) -> some View {
        Group {
            // Latency points
            ForEach(Array(latencyPoints.enumerated()), id: \.offset) { index, point in
                if let point {
                    let progress = samples.isEmpty ? 1.0 : CGFloat(index) / CGFloat(max(samples.count - 1, 1))
                    Circle()
                        .fill(Color.white)
                        .frame(width: 4, height: 4)
                        .overlay(
                            Circle()
                                .stroke(Color.blue, lineWidth: 1.2)
                        )
                        .position(point)
                        .opacity(index == hoveredIndex ? 0 : (progress <= animationProgress ? 1 : 0))
                        .scaleEffect(progress <= animationProgress ? 1 : 0.3)
                }
            }

            // RSSI points
            ForEach(Array(rssiPoints.enumerated()), id: \.offset) { index, point in
                if let point {
                    let progress = samples.isEmpty ? 1.0 : CGFloat(index) / CGFloat(max(samples.count - 1, 1))
                    Circle()
                        .fill(Color.white)
                        .frame(width: 3, height: 3)
                        .overlay(
                            Circle()
                                .stroke(Color.orange, lineWidth: 1)
                        )
                        .position(point)
                        .opacity(index == hoveredIndex ? 0 : (progress <= animationProgress ? 1 : 0))
                        .scaleEffect(progress <= animationProgress ? 1 : 0.3)
                }
            }
        }
    }

    private func averageReferenceLine(avg: Double, plot: CGRect, ceiling: Double) -> some View {
        let avgY = latencyYPosition(for: avg, in: plot, ceiling: ceiling)
        return Group {
            Path { path in
                path.move(to: CGPoint(x: plot.minX, y: avgY))
                path.addLine(to: CGPoint(x: plot.maxX, y: avgY))
            }
            .trim(from: 0, to: animationProgress)
            .stroke(Color.mint.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))

            Text("Avg")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.mint.opacity(0.7))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(Color.mint.opacity(0.12))
                )
                .position(x: plot.minX + 25, y: avgY)
                .opacity(animationProgress)
        }
    }

    // MARK: - Hover Overlay

    @ViewBuilder
    private func hoverOverlay(
        index: Int,
        latencyPoint: CGPoint?,
        rssiPoint: CGPoint?,
        plot: CGRect,
        containerSize: CGSize
    ) -> some View {
        let sample = samples[index]

        // Vertical crosshair
        if let point = latencyPoint ?? rssiPoint {
            Path { path in
                path.move(to: CGPoint(x: point.x, y: plot.minY))
                path.addLine(to: CGPoint(x: point.x, y: plot.maxY))
            }
            .stroke(Color.primary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }

        // Highlight points
        if let latencyPoint {
            Circle()
                .fill(Color.blue)
                .frame(width: 8, height: 8)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                )
                .position(latencyPoint)
        }

        if let rssiPoint {
            Circle()
                .fill(Color.orange)
                .frame(width: 7, height: 7)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                )
                .position(rssiPoint)
        }

        // Tooltip
        if let anchorPoint = latencyPoint ?? rssiPoint {
            tooltipView(sample: sample, index: index)
                .fixedSize()
                .position(
                    x: min(max(anchorPoint.x, plot.minX + 70), plot.maxX - 70),
                    y: max(anchorPoint.y - 60, plot.minY + 40)
                )
        }
    }

    private func tooltipView(sample: PingSample, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Sequence
            HStack(spacing: 4) {
                Image(systemName: "number")
                    .font(.system(size: 9, weight: .medium))
                Text("\(sample.sequence)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
            }
            .foregroundStyle(.secondary)

            Divider()

            // Latency
            if let latency = sample.latencyMs {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 6, height: 6)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Latency")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f ms", latency))
                            .font(.callout.weight(.semibold).monospacedDigit())
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 6, height: 6)
                    Text("Timeout")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.red)
                }
            }

            // RSSI
            if let rssi = sample.rssi {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 6, height: 6)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Signal")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(rssi) dBm")
                            .font(.callout.weight(.semibold).monospacedDigit())
                    }
                }
            }

            // Timestamp
            Text(sample.timestamp, format: .dateTime.hour().minute().second())
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    // MARK: - Layout Calculations

    private func plotRect(in size: CGSize) -> CGRect {
        CGRect(
            x: Self.leftLabelWidth,
            y: 20,
            width: size.width - Self.leftLabelWidth - Self.rightLabelWidth,
            height: size.height - 30
        )
    }

    // MARK: - Latency Scale

    private var latencyScaleCeiling: Double {
        let maxLatency = samples.compactMap(\.latencyMs).max() ?? 100
        let niceMax = ceil(maxLatency / 50) * 50
        return max(niceMax, 50)
    }

    private func latencyTickValues(ceiling: Double) -> [Double] {
        let step = ceiling / 4
        return stride(from: 0, through: ceiling, by: step).map { $0 }
    }

    private func latencyYPosition(for value: Double, in plot: CGRect, ceiling: Double) -> CGFloat {
        let normalized = value / ceiling
        return plot.maxY - (CGFloat(normalized) * plot.height)
    }

    private func normalizedLatencyPoints(in plot: CGRect, ceiling: Double) -> [CGPoint?] {
        samples.enumerated().map { index, sample in
            guard let latency = sample.latencyMs else { return nil }
            let x = xPosition(for: index, in: plot)
            let y = latencyYPosition(for: latency, in: plot, ceiling: ceiling)
            return CGPoint(x: x, y: y)
        }
    }

    private func latencyLinePath(points: [CGPoint?]) -> Path? {
        let validPoints = points.compactMap { $0 }
        guard validPoints.count > 1 else { return nil }

        var path = Path()
        path.move(to: validPoints[0])
        for point in validPoints.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }

    private func latencyAreaPath(points: [CGPoint?], plot: CGRect) -> Path? {
        let validIndices = points.enumerated().compactMap { $0.element != nil ? $0.offset : nil }
        guard !validIndices.isEmpty else { return nil }

        var path = Path()
        for i in validIndices {
            guard let point = points[i] else { continue }
            if path.isEmpty {
                path.move(to: CGPoint(x: point.x, y: plot.maxY))
                path.addLine(to: point)
            } else {
                path.addLine(to: point)
            }
        }

        if let lastIndex = validIndices.last, let lastPoint = points[lastIndex] {
            path.addLine(to: CGPoint(x: lastPoint.x, y: plot.maxY))
        }
        path.closeSubpath()
        return path
    }

    // MARK: - RSSI Scale

    private var rssiScaleRange: (min: Int, max: Int) {
        let rssiValues = samples.compactMap(\.rssi)
        guard !rssiValues.isEmpty else { return (min: -80, max: -20) }

        let minRSSI = rssiValues.min() ?? -80
        let maxRSSI = rssiValues.max() ?? -20

        let floorMin = (minRSSI / 10) * 10 - 10
        let ceilMax = ((maxRSSI + 9) / 10) * 10

        return (min: floorMin, max: ceilMax)
    }

    private func rssiTickValues(range: (min: Int, max: Int)) -> [Int] {
        let span = range.max - range.min
        let step = max((span / 4 / 10) * 10, 10)
        return stride(from: range.min, through: range.max, by: step).map { $0 }
    }

    private func rssiYPosition(for value: Int, in plot: CGRect, range: (min: Int, max: Int)) -> CGFloat {
        let span = range.max - range.min
        guard span > 0 else { return plot.midY }
        let normalized = Double(value - range.min) / Double(span)
        return plot.maxY - (CGFloat(normalized) * plot.height)
    }

    private func normalizedRSSIPoints(in plot: CGRect, range: (min: Int, max: Int)) -> [CGPoint?] {
        samples.enumerated().map { index, sample in
            guard let rssi = sample.rssi else { return nil }
            let x = xPosition(for: index, in: plot)
            let y = rssiYPosition(for: rssi, in: plot, range: range)
            return CGPoint(x: x, y: y)
        }
    }

    private func rssiLinePath(points: [CGPoint?]) -> Path? {
        let validPoints = points.compactMap { $0 }
        guard validPoints.count > 1 else { return nil }

        var path = Path()
        path.move(to: validPoints[0])
        for point in validPoints.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }

    private func rssiAreaPath(points: [CGPoint?], plot: CGRect) -> Path? {
        let validIndices = points.enumerated().compactMap { $0.element != nil ? $0.offset : nil }
        guard !validIndices.isEmpty else { return nil }

        var path = Path()
        for i in validIndices {
            guard let point = points[i] else { continue }
            if path.isEmpty {
                path.move(to: CGPoint(x: point.x, y: plot.maxY))
                path.addLine(to: point)
            } else {
                path.addLine(to: point)
            }
        }

        if let lastIndex = validIndices.last, let lastPoint = points[lastIndex] {
            path.addLine(to: CGPoint(x: lastPoint.x, y: plot.maxY))
        }
        path.closeSubpath()
        return path
    }

    // MARK: - Shared Helpers

    private func xPosition(for index: Int, in plot: CGRect) -> CGFloat {
        guard samples.count > 1 else { return plot.midX }
        let step = plot.width / CGFloat(samples.count - 1)
        return plot.minX + (CGFloat(index) * step)
    }

    private func timeoutPositions(points: [CGPoint?], in plot: CGRect) -> [Int] {
        samples.enumerated().compactMap { index, sample in
            sample.latencyMs == nil ? index : nil
        }
    }

    private func showsNodes(in plot: CGRect) -> Bool {
        guard samples.count > 1 else { return true }
        let step = plot.width / CGFloat(samples.count - 1)
        return step >= 8
    }

    private func nearestIndex(at location: CGPoint, in plot: CGRect) -> Int? {
        guard samples.count > 1, plot.contains(location) else { return nil }
        let relativeX = location.x - plot.minX
        let step = plot.width / CGFloat(samples.count - 1)
        let index = Int(round(relativeX / step))
        return samples.indices.contains(index) ? index : nil
    }
}
