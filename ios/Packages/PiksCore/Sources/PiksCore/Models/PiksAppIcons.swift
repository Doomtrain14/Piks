import Foundation

/// One color of the Piks app icon: the white mark on a solid ground, or the dark mark on a lighter one.
public struct PiksAppIcon: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// Under the white mark.
    public let lightGround: UInt32
    /// Under the dark mark.
    public let darkGround: UInt32
}

public enum PiksAppIconTheme: String, CaseIterable, Sendable {
    /// Follows the light, dark or tinted look of the Home Screen.
    case auto = "Auto"
    case light = "Light"
    case dark = "Dark"

    public var label: String { rawValue }
}

/// What people pick: a color and a theme. Every combination has its own icon set in the asset catalog.
public struct PiksAppIconChoice: Equatable, Sendable {
    public let icon: PiksAppIcon
    public let theme: PiksAppIconTheme

    public init(icon: PiksAppIcon, theme: PiksAppIconTheme) {
        self.icon = icon
        self.theme = theme
    }

    /// Name of the icon set; nil is the app's own `AppIcon`.
    public var alternateIconName: String? {
        if self == PiksAppIcons.standardChoice { return nil }
        return "AppIcon\(icon.id.capitalized)\(theme == .auto ? "" : theme.label)"
    }
}

/// The app icons and who may pick them. Keep in step with `PiksAppIcons` on Android.
/// `ios/scripts/generate_app_icon.py` reads the colors from here; new ones also go into `project.yml`.
public enum PiksAppIcons {
    public static let standard = all[0]

    public static let all: [PiksAppIcon] = [
        PiksAppIcon(id: "blue", name: "Piks blue", lightGround: 0x3F7BF2, darkGround: 0x6BA0FF),
        PiksAppIcon(id: "blush", name: "Blush", lightGround: 0xE5628A, darkGround: 0xF8B4C2),
        PiksAppIcon(id: "coral", name: "Coral", lightGround: 0xEA6130, darkGround: 0xFF9A76),
        PiksAppIcon(id: "crimson", name: "Crimson", lightGround: 0xA5142F, darkGround: 0xE8485F),
        PiksAppIcon(id: "violet", name: "Violet", lightGround: 0x7A55E0, darkGround: 0xAD94FF),
        PiksAppIcon(id: "green", name: "Green", lightGround: 0x1E8757, darkGround: 0x55C48D),
        PiksAppIcon(id: "amber", name: "Amber", lightGround: 0xCC7D00, darkGround: 0xFFBC2E),
        PiksAppIcon(id: "ink", name: "Ink", lightGround: 0x1E2030, darkGround: 0x9AA1B9),
    ]

    public static let standardChoice = PiksAppIconChoice(icon: standard, theme: .auto)

    public static let choices: [PiksAppIconChoice] = all.flatMap { icon in
        PiksAppIconTheme.allCases.map { PiksAppIconChoice(icon: icon, theme: $0) }
    }

    /// The choice behind what the system reports as the alternate icon name.
    public static func choice(forAlternateName name: String?) -> PiksAppIconChoice {
        choices.first { $0.alternateIconName == name } ?? standardChoice
    }

    /// Colors to list in the app icon sheet; an empty list hides them. Self-hosted servers have no plans to buy, so
    /// people there only see them when they still have a color from elsewhere, to be able to go back to the default.
    public static func listed(current: PiksAppIcon, isCloudServer: Bool, isAdmin: Bool) -> [PiksAppIcon] {
        if isCloudServer || isAdmin { return all }
        return current == standard ? [] : [standard, current]
    }

    /// Colors come with any paid plan. Everyone may use the default and keep the color they already have. Themes are
    /// never locked.
    public static func isLocked(_ icon: PiksAppIcon, current: PiksAppIcon, tier: String, isAdmin: Bool) -> Bool {
        icon != standard && icon != current && !isAdmin && PiksCloudPlans.plan(forTier: tier) == nil
    }
}
