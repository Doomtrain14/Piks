import SwiftUI
import UIKit
import PiksCore

/// Settings row to pick the app icon's color. Shows nothing where there is nothing to pick.
struct PiksAppIconPicker: View {
    @Environment(\.piksColors) private var c
    let tier: String
    let isAdmin: Bool
    let isCloudServer: Bool
    let onLockedTap: () -> Void
    let onError: (String) -> Void

    /// Always read back from the system, so the check mark can't be wrong.
    @State private var current = PiksAppIcons.icon(forAlternateName: UIApplication.shared.alternateIconName)

    var body: some View {
        let icons = UIApplication.shared.supportsAlternateIcons
            ? PiksAppIcons.listed(current: current, isCloudServer: isCloudServer, isAdmin: isAdmin)
            : []
        if !icons.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("App icon")
                        .font(.piks(14, weight: .medium))
                        .foregroundStyle(c.ink)
                    Spacer(minLength: 0)
                    Text(current.name)
                        .font(.piks(14))
                        .foregroundStyle(c.muted)
                        .multilineTextAlignment(.trailing)
                }
                ViewThatFits(in: .horizontal) {
                    swatches(icons, perRow: 8)
                    swatches(icons, perRow: 4)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(c.surfaceSubtle)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                if icons.contains(where: isLocked) {
                    Text("Colors come with any paid plan.")
                        .font(.piks(12.5))
                        .foregroundStyle(c.muted)
                }
            }
            .padding(14)
            Rectangle().fill(c.border).frame(height: 1).padding(.horizontal, 14)
        }
    }

    private func isLocked(_ icon: PiksAppIcon) -> Bool {
        PiksAppIcons.isLocked(icon, current: current, tier: tier, isAdmin: isAdmin)
    }

    private func swatches(_ icons: [PiksAppIcon], perRow: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(stride(from: 0, to: icons.count, by: perRow)), id: \.self) { start in
                HStack(spacing: 0) {
                    ForEach(start..<(start + perRow), id: \.self) { index in
                        if index < icons.count {
                            swatch(icons[index])
                        } else {
                            // A short list keeps the same spacing as the full one
                            Color.clear.frame(minWidth: 34, idealWidth: 34, maxWidth: .infinity).frame(height: 44)
                        }
                    }
                }
            }
        }
    }

    private func swatch(_ icon: PiksAppIcon) -> some View {
        let selected = icon == current
        let locked = isLocked(icon)
        return Button {
            if locked {
                PiksHaptics.tap()
                onLockedTap()
            } else if !selected {
                PiksHaptics.tick()
                select(icon)
            }
        } label: {
            ZStack {
                if selected {
                    Circle().strokeBorder(c.accent, lineWidth: 2).frame(width: 34, height: 34)
                }
                Circle()
                    .fill(Color(hex: c.isDark ? icon.darkGround : icon.lightGround).opacity(locked ? 0.42 : 1))
                    .overlay(Circle().strokeBorder(c.border, lineWidth: 1))
                    .frame(width: 26, height: 26)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(c.isDark ? Color(hex: 0x1E2030) : Color.white)
                } else if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(c.ink)
                }
            }
            .frame(minWidth: 34, idealWidth: 34, maxWidth: .infinity)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(icon.name) app icon")
        .accessibilityValue(locked ? "Locked, comes with any paid plan" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func select(_ icon: PiksAppIcon) {
        Task { @MainActor in
            do {
                try await UIApplication.shared.setAlternateIconName(icon.alternateIconName)
            } catch {
                onError("Couldn't change the app icon. Try again.")
            }
            current = PiksAppIcons.icon(forAlternateName: UIApplication.shared.alternateIconName)
        }
    }
}
