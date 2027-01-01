import SwiftUI

/// Closing mark at the very bottom of Settings: doomlabs, then Piks, then the app version.
struct PiksBrandFooter: View {
    @Environment(\.piksColors) private var c

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    var body: some View {
        VStack(spacing: 11) {
            PiksDoomlabsIcon(size: 44)
            PiksLogo(size: 44)
                .accessibilityElement()
                .accessibilityLabel("Piks")
                .accessibilityAddTraits(.isImage)
            Text("Piks v\(version)")
                .font(.piks(.caption2))
                .foregroundStyle(c.muted)
        }
        .frame(maxWidth: .infinity)
    }
}
