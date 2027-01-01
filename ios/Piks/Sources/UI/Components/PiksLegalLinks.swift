import SwiftUI
import PiksCore

/// Small links to Piks's terms, privacy policy and support page.
struct PiksLegalLinks: View {
    @Environment(\.piksColors) private var c

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) { links }
            VStack(spacing: 0) { links }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var links: some View {
        link("Terms of Service", to: PiksLinks.terms)
        link("Privacy Policy", to: PiksLinks.privacy)
        link("Support", to: PiksLinks.support)
    }

    private func link(_ title: String, to url: URL) -> some View {
        Link(destination: url) {
            Text(title)
                .font(.piks(.caption2, weight: .medium))
                .foregroundStyle(c.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
    }
}
