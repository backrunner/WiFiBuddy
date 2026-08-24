import AppKit
import SwiftUI

struct SidebarView: View {
    @Environment(AppNavigationModel.self) private var navigation
    @Environment(WiFiScanService.self) private var wifiScanService
    @Environment(WiFiPermissionService.self) private var permissionService
    @Environment(FavoritesService.self) private var favoritesService
    @State private var isAwaitingPermissionRefresh = false
    @State private var isSortMenuHovered = false

    var body: some View {
        @Bindable var navigation = navigation

        VStack(spacing: WiFiBuddyTokens.Spacing.regular) {
            headerPanel

            if shouldShowPermissionCard {
                locationAccessCard
            }

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(minHeight: 0)
        }
        .padding(.horizontal, WiFiBuddyTokens.Spacing.regular)
        .padding(.bottom, WiFiBuddyTokens.Spacing.regular)
        .frame(maxHeight: .infinity, alignment: .top)
        .onChange(of: permissionService.authorizationStatus) { oldValue, newValue in
            let wasAuthorized = oldValue == .authorizedAlways
            let isAuthorized = newValue == .authorizedAlways
            if wasAuthorized != isAuthorized, isAuthorized {
                beginPermissionDrivenRefresh()
            } else if newValue == .denied || newValue == .restricted {
                isAwaitingPermissionRefresh = false
            }
        }
        .onChange(of: permissionService.locationServicesEnabled) { _, isEnabled in
            guard isEnabled, permissionService.authorizationStatus == .authorizedAlways else { return }
            beginPermissionDrivenRefresh()
        }
        .onChange(of: wifiScanService.snapshot.status) { _, newValue in
            guard isAwaitingPermissionRefresh else { return }
            if case .scanning = newValue {
                return
            }
            isAwaitingPermissionRefresh = false
        }
    }

    @ViewBuilder
    private var content: some View {
        // The detail column already owns the prominent loading / empty state
        // treatments; the sidebar just surfaces the list (empty or not) so we
        // never render two spinners at once.
        listContent
    }

    private var listContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                ForEach(sectionModels) { section in
                    VStack(alignment: .leading, spacing: 8) {
            section.title
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 2)

                        VStack(spacing: 6) {
                            ForEach(section.observations) { observation in
                                NetworkRowView(
                                    observation: observation,
                                    isStarred: favoritesService.containsPersistedFavorite(observation),
                                    isCurrentConnection: isCurrentConnection(observation),
                                    isSelected: navigation.selectedNetworkID == observation.id
                                )
                                .contentShape(RoundedRectangle(cornerRadius: WiFiBuddyTokens.CornerRadius.row, style: .continuous))
                                .onTapGesture {
                                    navigation.selectedNetworkID = observation.id
                                }
                                .contextMenu {
                                    Button(favoritesService.containsPersistedFavorite(observation) ? String(localized: "Remove Star") : String(localized: "Star Network")) {
                                        favoritesService.toggleFavorite(observation)
                                    }

                                    if let ssid = observation.preferredSSID {
                                        Button("Copy SSID") {
                                            NSPasteboard.general.clearContents()
                                            NSPasteboard.general.setString(ssid, forType: .string)
                                        }
                                    }

                                    if let bssid = observation.bssid {
                                        Button("Copy BSSID") {
                                            NSPasteboard.general.clearContents()
                                            NSPasteboard.general.setString(bssid, forType: .string)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // Symmetric insets: the overlay scroll bar floats inside the
            // trailing margin instead of the rows reserving a lane for it,
            // so items stay equally distant from both panel edges whether
            // or not the bar is visible.
            .padding(.horizontal, WiFiBuddyTokens.Spacing.regular)
            .padding(.vertical, WiFiBuddyTokens.Spacing.regular)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.automatic)
        // The panel carries no inner padding, so the scroll view (and its
        // edge fade) spans the whole container — the fade dissolves into
        // the panel edge instead of stopping short of it.
        .wifiBuddyScrollFade(cornerRadius: WiFiBuddyTokens.CornerRadius.panel)
        .clipShape(RoundedRectangle(cornerRadius: WiFiBuddyTokens.CornerRadius.panel, style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minHeight: 0)
        .wifiBuddyPanel(padding: 0)
        .overlay {
            // While the list itself has nothing yet, show a quiet macOS-style
            // spinner so the panel doesn't read as a blank rectangle.
            if filteredObservations.isEmpty {
                SidebarIdlePlaceholder(status: wifiScanService.snapshot.status)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if case .scanning = wifiScanService.snapshot.status, filteredObservations.isEmpty == false {
                ProgressView("Scanning…")
                    .controlSize(.small)
                    .padding(10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(
                        Capsule()
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                    .padding()
            }
        }
    }

    private var locationAccessCard: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                permissionCopy
                Spacer(minLength: 0)
                permissionPrimaryAction
            }

            VStack(alignment: .leading, spacing: 12) {
                permissionCopy
                HStack {
                    Spacer(minLength: 0)
                    permissionPrimaryAction
                }
            }
        }
        .wifiBuddyPanel(padding: 14)
    }

    private var bindingToSelectedID: Binding<NetworkObservation.ID?> {
        Binding(
            get: { navigation.selectedNetworkID },
            set: { navigation.selectedNetworkID = $0 }
        )
    }

    private var filteredObservations: [NetworkObservation] {
        let observations = wifiScanService.snapshot.observations
        guard let band = navigation.selectedBandFilter.band else { return observations }
        return observations.filter { $0.band == band }
    }

    private var namedNetworkCount: Int {
        filteredObservations.filter(\.hasVisibleName).count
    }

    private var favoriteCount: Int {
        filteredObservations.filter(isFavorite(_:)).count
    }

    private var shouldShowPermissionCard: Bool {
        // If SSIDs are resolving (we have at least one named network) the
        // user already has what the permission unlocks — hide the prompt
        // regardless of why it was originally triggered.
        if namedNetworkCount > 0 { return false }
        return isAwaitingPermissionRefresh || permissionService.needsAttention
    }

    private var headerSubtitle: String {
        if filteredObservations.isEmpty {
            return String(localized: "Listening for networks…")
        }
        let counts = String.localizedStringWithFormat(
            String(localized: "%d visible"),
            filteredObservations.count
        )
        if favoriteCount > 0 {
            let starred = String.localizedStringWithFormat(
                String(localized: "%d starred"),
                favoriteCount
            )
            return "\(counts) • \(starred)"
        }
        return counts
    }

    private var permissionCardTitle: LocalizedStringKey {
        if isAwaitingPermissionRefresh {
            return "Refreshing Network Names"
        }
        if filteredObservations.isEmpty == false && namedNetworkCount == 0 {
            return "Reveal Network Names"
        }

        switch permissionService.authorizationStatus {
        case .notDetermined:
            return "Reveal Network Names"
        case .denied, .restricted:
            return "Location Access Needed"
        default:
            return "Location Services Off"
        }
    }

    private var permissionCardBody: LocalizedStringKey {
        if isAwaitingPermissionRefresh {
            return "Applying the new permission to the current scan."
        }
        if permissionService.authorizationStatus == .notDetermined
            || (filteredObservations.isEmpty == false && namedNetworkCount == 0) {
            return "Location access reveals SSID and BSSID."
        }

        return "WiFiBuddy rescans automatically after access changes."
    }

    private var permissionCardIcon: String {
        switch permissionService.authorizationStatus {
        case .notDetermined:
            "location.fill"
        case .denied, .restricted:
            "location.slash.fill"
        default:
            "wifi.exclamationmark"
        }
    }

    private var permissionCardTint: Color {
        switch permissionService.authorizationStatus {
        case .notDetermined:
            .blue
        case .denied, .restricted:
            .orange
        default:
            .mint
        }
    }

    private var summaryLabelText: LocalizedStringKey {
        if isAwaitingPermissionRefresh {
            return "Nearby metadata is updating now."
        }
        if permissionService.needsAttention {
            return "Signal levels still work before names are available."
        }
        if filteredObservations.isEmpty {
            return "Nearby networks will appear here after the next scan."
        }
        return "This scan still exposes signal levels even when names stay hidden."
    }

    private func openLocationSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_LocationServices"
        ]

        for candidate in candidates {
            guard let url = URL(string: candidate) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    private var sectionModels: [SidebarSectionModel] {
        let grouped = Dictionary(grouping: filteredObservations, by: \.band)
        let sortMode = navigation.sidebarSortMode

        return grouped
            .map { band, value in
                return SidebarSectionModel(
                    id: band.rawValue,
                    title: Text(verbatim: band.title),
                    observations: value.sorted { lhs, rhs in
                        compare(lhs, rhs, mode: sortMode)
                    }
                )
            }
            .sorted { lhs, rhs in
                let lhsObservation = lhs.observations[0]
                let rhsObservation = rhs.observations[0]
                return lhsObservation.band.sortOrder < rhsObservation.band.sortOrder
            }
    }

    private func compare(
        _ lhs: NetworkObservation,
        _ rhs: NetworkObservation,
        mode: WiFiSortMode
    ) -> Bool {
        switch mode {
        case .smart:
            let lhsIsCurrent = isCurrentConnection(lhs)
            let rhsIsCurrent = isCurrentConnection(rhs)
            if lhsIsCurrent != rhsIsCurrent {
                return lhsIsCurrent && !rhsIsCurrent
            }
            let lhsStarred = favoritesService.containsPersistedFavorite(lhs)
            let rhsStarred = favoritesService.containsPersistedFavorite(rhs)
            if lhsStarred != rhsStarred {
                return lhsStarred && !rhsStarred
            }
            if lhs.rssi != rhs.rssi {
                return lhs.rssi > rhs.rssi
            }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending

        case .signal:
            if lhs.rssi != rhs.rssi {
                return lhs.rssi > rhs.rssi
            }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending

        case .name:
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending

        case .channel:
            if lhs.channelNumber != rhs.channelNumber {
                return lhs.channelNumber < rhs.channelNumber
            }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }
    }

    private var sortMenu: some View {
        @Bindable var navigation = navigation

        return Menu {
            Picker("Sort By", selection: $navigation.sidebarSortMode) {
                ForEach(WiFiSortMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.systemImage).tag(mode)
                }
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
                .labelStyle(.iconOnly)
                .font(.caption.weight(.semibold))
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(isSortMenuHovered ? 0.10 : 0.0001))
                )
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { isSortMenuHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isSortMenuHovered)
        .help("Change list sorting")
    }

    private var headerPanel: some View {
        VStack(alignment: .leading, spacing: WiFiBuddyTokens.Spacing.roomy) {
            // Title + interface/region chips + sort control. The chips ride
            // in the same tight cluster as the sort menu so they read as
            // header metadata, not headline metrics.
            HStack(alignment: .firstTextBaseline, spacing: WiFiBuddyTokens.Spacing.regular) {
                titleBlock
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    interfaceChips
                    sortMenu
                }
            }

            // Band selector
            bandFilterPicker

            // Headline metrics — visually balanced with a trailing interface
            // summary chip cluster on wider sidebars, wrapping underneath
            // when the column can't hold both on one line.
            overviewSection
        }
        .wifiBuddyPanel()
    }

    private var interfaceChips: some View {
        HStack(spacing: 6) {
            if let interfaceSummary = wifiScanService.snapshot.interfaceSummary {
                if wifiScanService.availableInterfaceNames.count > 1 {
                    interfaceMenu(currentName: interfaceSummary.interfaceName)
                } else {
                    RowChip(text: interfaceSummary.interfaceName)
                }
                if let code = interfaceSummary.countryCode {
                    RowChip(text: code, tint: .teal)
                }
            }
        }
    }

    /// Multiple Wi-Fi interfaces (e.g. a USB adapter next to the built-in
    /// card) turn the interface chip into a picker that pins scanning to
    /// the chosen interface.
    private func interfaceMenu(currentName: String) -> some View {
        Menu {
            ForEach(wifiScanService.availableInterfaceNames, id: \.self) { name in
                Button {
                    wifiScanService.selectedInterfaceName = name
                } label: {
                    if name == currentName {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
        } label: {
            RowChip(text: currentName)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Choose which Wi-Fi interface to scan")
    }

    private var overviewSection: some View {
        HStack(spacing: 18) {
            SidebarOverviewValue(
                title: "Discoverable",
                value: "\(filteredObservations.count)",
                tint: .blue
            )
            VerticalMetricDivider(height: 22)
            SidebarOverviewValue(
                title: "Public",
                value: "\(namedNetworkCount)",
                tint: namedNetworkCount == 0 ? .orange : .green
            )
            VerticalMetricDivider(height: 22)
            SidebarOverviewValue(
                title: "Starred",
                value: "\(favoriteCount)",
                tint: .yellow
            )
            Spacer(minLength: 0)
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Nearby Wi-Fi")
                .font(.title2.weight(.semibold))
            Text(headerSubtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                // One line only — truncation beats a wrapped second line
                // that shoves the header metrics down.
                .lineLimit(1)
        }
    }

    private var isStreaming: Bool {
        switch wifiScanService.snapshot.status {
        case .scanning, .ready:
            return true
        default:
            return false
        }
    }

    private var bandFilterPicker: some View {
        // Hand-rolled segmented row (see SegmentedSelector): SwiftUI's
        // segmented Picker glitched inside this sidebar and repeatedly
        // squeezed the "Band" label out of the row.
        @Bindable var navigation = navigation

        return HStack(spacing: 8) {
            Text("Band")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()

            SegmentedSelector(
                options: WiFiBandFilter.allCases,
                selection: $navigation.selectedBandFilter,
                titleKeyPath: \.title
            )
        }
    }

    private func isFavorite(_ observation: NetworkObservation) -> Bool {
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

    private var permissionCopy: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: permissionCardIcon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(permissionCardTint)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(permissionCardTint.opacity(0.16))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(permissionCardTint.opacity(0.24), lineWidth: 0.5)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(permissionCardTitle)
                    .font(.headline.weight(.semibold))
                Text(permissionCardBody)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var permissionPrimaryAction: some View {
        if isAwaitingPermissionRefresh {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Refreshing…")
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        } else if permissionService.authorizationStatus == .notDetermined {
            Button("Continue") {
                permissionService.requestAuthorization()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        } else {
            // Once macOS has recorded a decision for this bundle, re-calling
            // requestAuthorization() is a no-op — so route the user to
            // System Settings where they can flip the toggle.
            Button("Open Settings") {
                openLocationSettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }

    private func beginPermissionDrivenRefresh() {
        guard isAwaitingPermissionRefresh == false else { return }
        isAwaitingPermissionRefresh = true
        Task { await wifiScanService.refresh() }
    }
}

private struct SidebarSectionModel: Identifiable {
    let id: String
    let title: Text
    let observations: [NetworkObservation]
}

private struct NetworkRowView: View {
    let observation: NetworkObservation
    let isStarred: Bool
    let isCurrentConnection: Bool
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .center, spacing: WiFiBuddyTokens.Spacing.compact) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(observation.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(observation.hasVisibleName ? .primary : .secondary)
                        .lineLimit(1)

                    if isStarred {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Starred network")
                    }

                    if isCurrentConnection {
                        Image(systemName: "wifi.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.green)
                            .accessibilityLabel("Connected network")
                    }

                    Spacer(minLength: 0)
                }

                // Compact chip row — easier to scan than a `•` separated line
                // and never truncated because chips simply wrap to the next
                // line when the sidebar is narrow.
                ChipFlowLayout(horizontalSpacing: 4, verticalSpacing: 4) {
                    RowChip(text: String.localizedStringWithFormat(String(localized: "Ch %d"), observation.channelNumber))
                    RowChip(text: observation.channelWidth.label)
                    RowChip(text: observation.security.shortLabel)
                }
            }

            Spacer(minLength: 8)

            TrailingSignalSummary(rssi: observation.rssi, centerFrequencyLabel: observation.centerFrequencyLabel)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: WiFiBuddyTokens.CornerRadius.row, style: .continuous)
                .fill(rowFill)
                .overlay(
                    RoundedRectangle(cornerRadius: WiFiBuddyTokens.CornerRadius.row, style: .continuous)
                        .stroke(rowStroke, lineWidth: 1)
                )
        )
    }

    private var rowFill: AnyShapeStyle {
        if isSelected {
            return AnyShapeStyle(Color.accentColor.opacity(0.14))
        }
        if isCurrentConnection {
            return AnyShapeStyle(Color.green.opacity(0.07))
        }
        if isStarred {
            return AnyShapeStyle(Color.yellow.opacity(0.07))
        }
        return AnyShapeStyle(Color.primary.opacity(0.03))
    }

    private var rowStroke: Color {
        if isSelected {
            return Color.accentColor.opacity(0.32)
        }
        if isCurrentConnection {
            return Color.green.opacity(0.16)
        }
        if isStarred {
            return Color.yellow.opacity(0.20)
        }
        return Color.primary.opacity(0.05)
    }
}

private struct SidebarOverviewValue: View {
    let title: LocalizedStringKey
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(tint)

            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Quiet placeholder used inside the sidebar list panel when no networks
/// exist yet. Mirrors the small spinner macOS ships in File > Open and
/// similar sheets — subtle, centered, no heavy hero imagery.
private struct SidebarIdlePlaceholder: View {
    let status: WiFiEnvironmentStatus

    var body: some View {
        VStack(spacing: 10) {
            if showsSpinner {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var showsSpinner: Bool {
        switch status {
        case .idle, .scanning:
            return true
        default:
            return false
        }
    }

    private var icon: String {
        switch status {
        case .noInterface, .wifiDisabled:
            return "wifi.slash"
        case .failed:
            return "exclamationmark.triangle"
        default:
            return "wifi"
        }
    }

    private var message: LocalizedStringKey {
        switch status {
        case .idle:
            return "Preparing scan…"
        case .scanning:
            return "Scanning nearby networks…"
        case .noInterface:
            return "No Wi-Fi interface"
        case .wifiDisabled:
            return "Wi-Fi is off"
        case .failed:
            return "Scan failed"
        case .ready:
            return "No networks in range"
        }
    }
}
