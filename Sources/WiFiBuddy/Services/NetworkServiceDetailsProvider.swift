import Foundation
import SystemConfiguration

/// Reads router / DHCP / DNS / IP addressing state from the
/// SystemConfiguration dynamic store for a given BSD interface name.
/// All reads are cheap key fetches; nothing here blocks or mutates state.
enum NetworkServiceDetailsProvider {
    static func details(forInterfaceName interfaceName: String) -> NetworkServiceDetails? {
        guard let store = SCDynamicStoreCreate(nil, "WiFiBuddy" as CFString, nil, nil) else {
            return nil
        }

        guard let serviceID = serviceID(forInterfaceName: interfaceName, store: store)
            ?? primaryServiceID(store: store) else {
            return nil
        }

        var details = NetworkServiceDetails()

        if let ipv4 = dictionary(at: "State:/Network/Service/\(serviceID)/IPv4", store: store) {
            details.ipv4Address = firstString(in: ipv4["Addresses"])
            details.subnetMask = firstString(in: ipv4["SubnetMasks"])
            details.routerAddress = ipv4["Router"] as? String
        }

        if let dhcp = dictionary(at: "State:/Network/Service/\(serviceID)/DHCP", store: store) {
            // Only override the IPv4-reported router when DHCP says otherwise
            details.routerAddress = details.routerAddress
                ?? dottedQuad(from: dhcp["Option_3"])
            details.dhcpServerAddress = dhcpServerIdentifier(from: dhcp)
        }

        if let dns = dictionary(at: "State:/Network/Service/\(serviceID)/DNS", store: store)
            ?? dictionary(at: "State:/Network/Global/DNS", store: store) {
            details.dnsServers = stringArray(from: dns["ServerAddresses"])
        }

        if let ipv6 = dictionary(at: "State:/Network/Service/\(serviceID)/IPv6", store: store) {
            let addresses = stringArray(from: ipv6["Addresses"])
            let prefixes = (ipv6["PrefixLength"] as? [NSNumber]) ?? []
            details.ipv6Addresses = addresses.enumerated().map { index, address in
                guard prefixes.indices.contains(index) else { return address }
                return "\(address)/\(prefixes[index].intValue)"
            }
        }

        return details.isEmpty ? nil : details
    }

    /// Maps the BSD interface name (e.g. en1) to its network service ID by
    /// scanning `Setup:/Network/Service/*\/Interface` entries.
    private static func serviceID(forInterfaceName interfaceName: String, store: SCDynamicStore) -> String? {
        let pattern = "Setup:/Network/Service/.*/Interface" as CFString
        guard let keys = SCDynamicStoreCopyKeyList(store, pattern) as? [String] else {
            return nil
        }

        for key in keys {
            guard let interface = dictionary(at: key, store: store),
                  let deviceName = interface["DeviceName"] as? String,
                  deviceName == interfaceName else {
                continue
            }
            // key = Setup:/Network/Service/<serviceID>/Interface; split
            // omits the empty leading component, so the ID is at index 3.
            let components = key.split(separator: "/")
            guard components.count >= 4 else { continue }
            return String(components[3])
        }
        return nil
    }

    private static func primaryServiceID(store: SCDynamicStore) -> String? {
        let global = dictionary(at: "State:/Network/Global/IPv4", store: store)
        return global?["PrimaryService"] as? String
    }

    private static func dictionary(at key: String, store: SCDynamicStore) -> [String: Any]? {
        SCDynamicStoreCopyValue(store, key as CFString) as? [String: Any]
    }

    private static func firstString(in value: Any?) -> String? {
        stringArray(from: value).first
    }

    private static func stringArray(from value: Any?) -> [String] {
        (value as? [String]) ?? []
    }

    /// The DHCP lease dict stores the server id either as a legacy
    /// "dhcp_server_identifier" entry or as raw option 54 data.
    private static func dhcpServerIdentifier(from dhcp: [String: Any]) -> String? {
        if let string = dhcp["dhcp_server_identifier"] as? String {
            return string
        }
        if let data = dhcp["dhcp_server_identifier"] as? Data {
            return dottedQuad(from: data)
        }
        return dottedQuad(from: dhcp["Option_54"])
    }

    /// Decodes 4-byte big-endian IPv4 data (e.g. DHCP option values) into
    /// dotted-quad text; anything else returns nil.
    private static func dottedQuad(from value: Any?) -> String? {
        guard let data = value as? Data, data.count == 4 else { return nil }
        return data.map { String($0) }.joined(separator: ".")
    }
}
