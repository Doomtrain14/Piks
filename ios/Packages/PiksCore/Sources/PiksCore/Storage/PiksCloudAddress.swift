import Foundation

/// Hosts Piks Cloud used before. Phones keep the address they first connected to, so an old one has to lead to the current
/// one. Otherwise people who update lose their sign-in, and the app takes their account for a different one.
enum PiksCloudAddress {
    private static let moved = ["piks.doomtrain.org": "piks.doomlabs.cc"]

    /// `normalizedUrl`, or today's address when it is one Piks Cloud no longer uses.
    static func current(_ normalizedUrl: String) -> String {
        guard let scheme = normalizedUrl.range(of: "://"),
              let host = moved[String(normalizedUrl[scheme.upperBound...])] else { return normalizedUrl }
        return "https://\(host)"
    }

    static func currentHost(_ host: String) -> String {
        moved[host.lowercased()] ?? host
    }
}
