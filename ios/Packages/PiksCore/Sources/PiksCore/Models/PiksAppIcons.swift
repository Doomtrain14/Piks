import Foundation

/// One color of the Piks app icon: the same mark on a different solid ground.
public struct PiksAppIcon: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// Under the white mark.
    public let lightGround: UInt32
    /// Under the dark mark, when the phone is in dark mode.
    public let darkGround: UInt32
    /// Icon set in the asset catalog; nil is the app's own `AppIcon`.
    public let alternateIconName: String?
}

/// The app icon colors and who may pick them. Keep in step with `PiksAppIcons` on Android.
/// `ios/scripts/generate_app_icon.py` reads the colors from here; new ones also go into `project.yml`.
public enum PiksAppIcons {
    public static let standard = all[0]

    public static let all: [PiksAppIcon] = [
        PiksAppIcon(id: "blue", name: "Piks blue", lightGround: 0x3F7BF2, darkGround: 0x6BA0FF, alternateIconName: nil),
        PiksAppIcon(id: "blush", name: "Blush", lightGround: 0xE5628A, darkGround: 0xF8B4C2, alternateIconName: "AppIconBlush"),
        PiksAppIcon(id: "coral", name: "Coral", lightGround: 0xEA6130, darkGround: 0xFF9A76, alternateIconName: "AppIconCoral"),
        PiksAppIcon(id: "crimson", name: "Crimson", lightGround: 0xA5142F, darkGround: 0xE8485F, alternateIconName: "AppIconCrimson"),
        PiksAppIcon(id: "violet", name: "Violet", lightGround: 0x7A55E0, darkGround: 0xAD94FF, alternateIconName: "AppIconViolet"),
        PiksAppIcon(id: "green", name: "Green", lightGround: 0x1E8757, darkGround: 0x55C48D, alternateIconName: "AppIconGreen"),
        PiksAppIcon(id: "amber", name: "Amber", lightGround: 0xCC7D00, darkGround: 0xFFBC2E, alternateIconName: "AppIconAmber"),
        PiksAppIcon(id: "ink", name: "Ink", lightGround: 0x1E2030, darkGround: 0x9AA1B9, alternateIconName: "AppIconInk"),
    ]

    /// The icon for what the system reports as the alternate icon name.
    public static func icon(forAlternateName name: String?) -> PiksAppIcon {
        all.first { $0.alternateIconName == name } ?? standard
    }

    /// Colors to list in Settings; an empty list hides the picker. Self-hosted servers have no plans to buy, so people
    /// there only see it when they still have a color from elsewhere, to be able to go back to the default.
    public static func listed(current: PiksAppIcon, isCloudServer: Bool, isAdmin: Bool) -> [PiksAppIcon] {
        if isCloudServer || isAdmin { return all }
        return current == standard ? [] : [standard, current]
    }

    /// Colors come with any paid plan. Everyone may use the default and keep the icon they already have.
    public static func isLocked(_ icon: PiksAppIcon, current: PiksAppIcon, tier: String, isAdmin: Bool) -> Bool {
        icon != standard && icon != current && !isAdmin && PiksCloudPlans.plan(forTier: tier) == nil
    }
}
