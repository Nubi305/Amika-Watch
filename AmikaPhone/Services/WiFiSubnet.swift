// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import Foundation
import AmikaCore
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

/// The iPhone's own Wi-Fi subnet (interface en0), read with getifaddrs: no entitlement and no location permission,
/// unlike the network's name. AmikaCore's PublicWiFi compares it with the subnet the Bridge last answered on.
enum WiFiSubnet {
    static func current(interface: String = "en0") -> IPv4Subnet? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var cursor = list
        while let entry = cursor {
            cursor = entry.pointee.ifa_next
            guard let address = entry.pointee.ifa_addr, Int32(address.pointee.sa_family) == AF_INET,
                  let netmask = entry.pointee.ifa_netmask, String(cString: entry.pointee.ifa_name) == interface else { continue }
            let a = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let m = netmask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            if let subnet = IPv4Subnet(address: a, netmask: m) { return subnet }
        }
        return nil
    }
}
