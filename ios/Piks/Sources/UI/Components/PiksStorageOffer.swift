import SwiftUI
import PiksCore

/// Kuro offering the next plan up. Goes last in the storage box, edge to edge with no padding below it, so he peeks
/// up from the box's bottom edge. The box clips him with its rounded corners.
struct PiksStorageOffer: View {
    @Environment(\.piksColors) private var c
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let plan: PiksCloudPlan
    /// Localized App Store price when it is loaded, otherwise the built-in one.
    let price: String
    let action: () -> Void

    private let headline = "Kuro wants more room."
    private var offer: String { "\(plan.storageLabel) for \(price) a month" }

    var body: some View {
        // At accessibility text sizes the words need the full width, so Kuro moves below them
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))

        Button {
            PiksHaptics.tap()
            action()
        } label: {
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(headline)
                        .font(.piks(.caption, weight: .semibold))
                        .foregroundStyle(c.ink)
                    // The chevron is part of the text, so it follows the last word when the line wraps
                    Text("\(offer)\u{00A0}\(Image(systemName: "chevron.right"))")
                        .font(.piks(.caption, weight: .medium))
                        .foregroundStyle(c.accentInk)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
                .padding(.bottom, 12)

                PiksKuroPeeking()
                    .padding(.top, dynamicTypeSize.isAccessibilitySize ? 0 : 10)
            }
            .padding(.leading, 12)
            .padding(.trailing, 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(headline) \(offer)")
        .accessibilityHint("Shows plans")
    }
}
