import SwiftUI
import PiksCore

/// Brand colors of a paid plan.
struct PiksPlanColors {
    let ringLight: UInt32
    let ringDark: UInt32
    let pill: UInt32
    let onPill: UInt32

    init(planId: String) {
        switch planId {
        case "starter": (ringLight, ringDark, pill, onPill) = (0x0E7490, 0x2FB0CF, 0x0E7490, 0xFFFFFF)
        case "plus": (ringLight, ringDark, pill, onPill) = (0x2979FF, 0x5B9BFF, 0x1F66E0, 0xFFFFFF)
        case "pro": (ringLight, ringDark, pill, onPill) = (0x6366F1, 0x8F91FA, 0x5457E0, 0xFFFFFF)
        case "proplus": (ringLight, ringDark, pill, onPill) = (0x059669, 0x2BC08C, 0x047857, 0xFFFFFF)
        default: (ringLight, ringDark, pill, onPill) = (0xF59E0B, 0xFBB732, 0xF59E0B, 0x1E2030)
        }
    }
}

/// Ring and badge proportions, in units of a photo that is 51 wide.
private enum PlanAvatarSpec {
    static let photo: CGFloat = 51
    static let ringOuter: CGFloat = 62.2
    static let ringStroke: CGFloat = 3.2
    static let heightWithBadge: CGFloat = 70.1
    static let badgeHeight: CGFloat = 15
    static let badgeOutline: CGFloat = 2
    static let badgePadding: CGFloat = 5
    static let badgeText: CGFloat = 11
}

/// Photo size that makes the ring's outer edge exactly `outerSize` wide.
func planAvatarPhotoSize(outerSize: CGFloat) -> CGFloat {
    outerSize * PlanAvatarSpec.photo / PlanAvatarSpec.ringOuter
}

/// A round profile photo inside its paid plan's ring, optionally with the plan name on the bottom edge.
/// Without a plan this is just the photo. `cutoutColor` is the background behind the avatar. It outlines the badge
/// so the badge looks cut out of the ring.
struct PiksPlanAvatar<Photo: View>: View {
    @Environment(\.piksColors) private var c
    let plan: PiksCloudPlan?
    let displayName: String
    let photoSize: CGFloat
    let showBadge: Bool
    let cutoutColor: Color
    @ViewBuilder let photo: () -> Photo

    var body: some View {
        if let plan {
            let colors = PiksPlanColors(planId: plan.id)
            let unit = photoSize / PlanAvatarSpec.photo
            let ringSize = unit * PlanAvatarSpec.ringOuter
            photo()
                .frame(width: ringSize, height: ringSize)
                .overlay {
                    Circle().strokeBorder(
                        Color(hex: c.isDark ? colors.ringDark : colors.ringLight),
                        lineWidth: unit * PlanAvatarSpec.ringStroke
                    )
                }
                .frame(height: showBadge ? unit * PlanAvatarSpec.heightWithBadge : ringSize, alignment: .top)
                .overlay(alignment: .bottom) {
                    if showBadge {
                        badge(plan.name, colors: colors, unit: unit)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(displayName), \(plan.name) plan")
        } else {
            photo()
        }
    }

    /// Part of the picture, so it keeps its size when the system text size grows.
    private func badge(_ name: String, colors: PiksPlanColors, unit: CGFloat) -> some View {
        Text(name)
            .font(Font.custom("Outfit", fixedSize: unit * PlanAvatarSpec.badgeText).weight(.bold))
            .foregroundStyle(Color(hex: colors.onPill))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, unit * PlanAvatarSpec.badgePadding)
            .frame(height: unit * PlanAvatarSpec.badgeHeight)
            .background(Color(hex: colors.pill), in: Capsule())
            .padding(unit * PlanAvatarSpec.badgeOutline)
            .background(cutoutColor, in: Capsule())
    }
}
