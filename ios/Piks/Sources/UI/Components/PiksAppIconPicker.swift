import SwiftUI
import UIKit
import PiksCore

/// Settings row with the app icon in use. A tap opens the sheet to pick another one.
struct PiksAppIconRow: View {
    private enum NextStep {
        case apply(PiksAppIconChoice)
        case showPlans
    }

    @Environment(\.piksColors) private var c
    let tier: String
    let isAdmin: Bool
    let isCloudServer: Bool
    let onLockedTap: () -> Void
    let onError: (String) -> Void

    /// Always read back from the system, so the row can't be wrong.
    @State private var current = PiksAppIcons.choice(forAlternateName: UIApplication.shared.alternateIconName)
    @State private var showSheet = false
    /// Waits for the sheet to close, because iOS confirms a new icon with its own alert.
    @State private var nextStep: NextStep?

    var body: some View {
        if UIApplication.shared.supportsAlternateIcons {
            VStack(spacing: 0) {
                Button {
                    PiksHaptics.tap()
                    showSheet = true
                } label: {
                    HStack(spacing: 12) {
                        PiksAppIconPreview(icon: current.icon, dark: current.theme.isDark, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("App icon")
                                .font(.piks(14, weight: .semibold))
                                .foregroundStyle(c.ink)
                            Text("\(current.icon.name) · \(current.theme.label)")
                                .font(.piks(12))
                                .foregroundStyle(c.muted)
                        }
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.right")
                            .font(.piks(12, weight: .semibold))
                            .foregroundStyle(c.subtle)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Changes the app icon")
                Rectangle().fill(c.border).frame(height: 1).padding(.horizontal, 14)
            }
            .piksSheet(isPresented: $showSheet, onDismiss: runNextStep) {
                PiksAppIconSheet(
                    current: current,
                    colors: PiksAppIcons.listed(current: current.icon, isCloudServer: isCloudServer, isAdmin: isAdmin),
                    isLocked: { PiksAppIcons.isLocked($0, current: current.icon, tier: tier, isAdmin: isAdmin) },
                    onLockedTap: { close(then: .showPlans) },
                    onApply: { close(then: .apply($0)) }
                )
            }
        }
    }

    private func close(then step: NextStep) {
        nextStep = step
        showSheet = false
    }

    private func runNextStep() {
        let step = nextStep
        nextStep = nil
        switch step {
        case .apply(let choice): apply(choice)
        case .showPlans: onLockedTap()
        case nil: break
        }
    }

    private func apply(_ choice: PiksAppIconChoice) {
        Task { @MainActor in
            do {
                try await UIApplication.shared.setAlternateIconName(choice.alternateIconName)
            } catch {
                onError("Couldn't change the app icon. Try again.")
            }
            current = PiksAppIcons.choice(forAlternateName: UIApplication.shared.alternateIconName)
        }
    }
}

/// Picks the app icon's theme and color. Nothing changes until "Apply", so iOS shows its alert only once.
private struct PiksAppIconSheet: View {
    @Environment(\.piksColors) private var c
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
    let current: PiksAppIconChoice
    /// Empty hides the colors; the theme is always there.
    let colors: [PiksAppIcon]
    let isLocked: (PiksAppIcon) -> Bool
    let onLockedTap: () -> Void
    let onApply: (PiksAppIconChoice) -> Void

    @State private var draft: PiksAppIconChoice

    init(
        current: PiksAppIconChoice,
        colors: [PiksAppIcon],
        isLocked: @escaping (PiksAppIcon) -> Bool,
        onLockedTap: @escaping () -> Void,
        onApply: @escaping (PiksAppIconChoice) -> Void
    ) {
        self.current = current
        self.colors = colors
        self.isLocked = isLocked
        self.onLockedTap = onLockedTap
        self.onApply = onApply
        self._draft = State(initialValue: current)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(spacing: 8) {
                        PiksAppIconPreview(icon: draft.icon, dark: draft.theme.isDark, size: 76)
                        Text("\(draft.icon.name) · \(draft.theme.label)")
                            .font(.piks(15, weight: .semibold))
                            .foregroundStyle(c.ink)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 8) {
                        sectionTitle("Icon theme")
                        PiksSegmentedBar(
                            options: PiksAppIconTheme.allCases.map { ($0, $0.label) },
                            selected: draft.theme
                        ) { theme in
                            draft = PiksAppIconChoice(icon: draft.icon, theme: theme)
                        }
                        note(themeNote)
                    }

                    if !colors.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            sectionTitle("Icon color")
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(colors) { icon in
                                    option(icon)
                                }
                            }
                            if colors.contains(where: isLocked) {
                                note("Colors come with any paid plan.")
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(c.surface)
            .navigationTitle("App icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { onApply(draft) }
                        .fontWeight(.semibold)
                        .disabled(draft == current)
                }
            }
        }
        .presentationDetents([.fraction(0.75), .large])
    }

    private var themeNote: String {
        if #available(iOS 18, *) {
            return "Auto follows the light or dark look of your Home Screen. Light and Dark always stay the same."
        }
        return "Auto looks light on this iOS version and follows your Home Screen from iOS 18 on. Light and Dark always stay the same."
    }

    private var columns: [GridItem] {
        // Large text needs the room for the names
        Array(repeating: GridItem(.flexible(), spacing: 8), count: textSize.isAccessibilitySize ? 2 : 4)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.piks(13, weight: .semibold))
            .foregroundStyle(c.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.piks(12.5))
            .foregroundStyle(c.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func option(_ icon: PiksAppIcon) -> some View {
        let selected = icon == draft.icon
        let locked = isLocked(icon)
        return Button {
            if locked {
                PiksHaptics.tap()
                onLockedTap()
            } else {
                PiksHaptics.tick()
                draft = PiksAppIconChoice(icon: icon, theme: draft.theme)
            }
        } label: {
            VStack(spacing: 6) {
                PiksAppIconPreview(icon: icon, dark: draft.theme.isDark, size: 52)
                    .opacity(locked ? 0.42 : 1)
                    .padding(4)
                    .overlay {
                        if selected {
                            RoundedRectangle(cornerRadius: 15.5, style: .continuous).strokeBorder(c.accent, lineWidth: 2)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            badge("checkmark", tint: .white, ground: c.accent)
                        } else if locked {
                            badge("lock.fill", tint: c.ink, ground: c.surfaceSubtle)
                        }
                    }
                Text(icon.name)
                    .font(.piks(11.5, weight: selected ? .bold : .medium))
                    .foregroundStyle(selected ? c.ink : c.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(icon.name) app icon")
        .accessibilityValue(locked ? "Locked, comes with any paid plan" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func badge(_ symbol: String, tint: Color, ground: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 20, height: 20)
            .background(ground)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(c.surface, lineWidth: 1.5))
            .offset(x: 4, y: -4)
    }
}

private extension PiksAppIconTheme {
    /// Whether the icon has its dark look right now. iOS only changes icons for dark mode from iOS 18 on.
    @MainActor var isDark: Bool {
        switch self {
        case .light: return false
        case .dark: return true
        case .auto:
            guard #available(iOS 18, *) else { return false }
            // The phone's setting, which can differ from the theme picked inside Piks
            return UIScreen.main.traitCollection.userInterfaceStyle == .dark
        }
    }
}
