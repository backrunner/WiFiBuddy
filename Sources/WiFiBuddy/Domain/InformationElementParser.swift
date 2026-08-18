import Foundation

/// Minimal 802.11 information-element walker. IEs are `[id: UInt8,
/// length: UInt8, payload...]` triplets; we only extract the QBSS Load
/// element (ID 11), which reports how busy the AP's channel is.
enum InformationElementParser {
    struct QBSSLoad: Equatable, Sendable {
        /// Number of stations currently associated to the AP.
        let stationCount: Int
        /// 0–100 percentage of time the channel is busy.
        let utilizationPercent: Int
    }

    /// Element ID for QBSS Load per 802.11.
    private static let qbssLoadElementID: UInt8 = 11
    /// QBSS Load payload: station count (2, LE) + channel utilization (1) +
    /// available admission capacity (2, unused).
    private static let qbssLoadLength = 5

    static func qbssLoad(from informationElementData: Data?) -> QBSSLoad? {
        guard let data = informationElementData else { return nil }

        var offset = 0
        while offset + 2 <= data.count {
            let elementID = data[offset]
            let length = Int(data[offset + 1])
            let payloadStart = offset + 2
            guard payloadStart + length <= data.count else { return nil }

            if elementID == qbssLoadElementID, length >= qbssLoadLength {
                let stationCount = Int(data[payloadStart]) | (Int(data[payloadStart + 1]) << 8)
                let utilization = Int(data[payloadStart + 2])
                return QBSSLoad(
                    stationCount: stationCount,
                    utilizationPercent: Int((Double(utilization) / 255.0 * 100.0).rounded())
                )
            }

            offset = payloadStart + length
        }

        return nil
    }
}
