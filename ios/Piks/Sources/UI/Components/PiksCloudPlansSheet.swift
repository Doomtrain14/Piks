import SwiftUI
import PiksCore

/// The Piks Cloud plans page, opened from Settings and from the storage offer in the profile menu.
struct PiksCloudPlansSheet: View {
    @Environment(\.piksColors) private var c
    @Bindable var vm: PiksViewModel
    @Binding var isPresented: Bool

    @State private var cloudBillingYearly = false
    @State private var cloudCardsVisible = false

    var body: some View {
        let currentTier = (vm.user?.subscriptionTier ?? "free").lowercased()
        let isAdmin = vm.user?.isAdmin == true
        let defaultFreeBytes = vm.setupStatus?.effectiveFreeQuotaBytes ?? 1_073_741_824
        let effectiveGrantedBytes = vm.user.flatMap { u in
            PiksCloudPlans.resolvedAdminGrantedQuotaBytes(
                tier: u.subscriptionTier,
                isAdmin: u.isAdmin,
                quotaBytes: u.quotaBytes,
                adminGrantedQuotaBytes: u.adminGrantedQuotaBytes,
                defaultFreeQuotaBytes: defaultFreeBytes
            )
        }
        let freeQuotaLabel = SetupStatusResponse.formatCompactQuota(defaultFreeBytes)

        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        // Animated Piks Cloud Hero Illustration
                        PiksCloudPlansHeroGraphic()

                        Text("All Piks Cloud plans include zero-knowledge AES-256-GCM encryption, shared albums, and access on iOS, Android & Web.")
                            .font(.piks(13))
                            .foregroundStyle(c.muted)

                        // Billing cadence toggle
                        PiksSegmentedBar(
                            options: [(false, "Monthly"), (true, "Yearly · 2 mos free")],
                            selected: cloudBillingYearly
                        ) { yearly in
                            PiksHaptics.tap()
                            withAnimation(.snappy(duration: 0.25)) {
                                cloudBillingYearly = yearly
                            }
                        }

                        // Admin account banner card
                        if isAdmin {
                            let adminCap = (vm.user?.quotaBytes ?? 0) > 0
                                ? SetupStatusResponse.formatCompactQuota(vm.user?.quotaBytes ?? 0)
                                : "Unlimited Storage"
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Admin · \(adminCap)")
                                        .font(.piks(15, weight: .bold))
                                        .foregroundStyle(c.ink)
                                    Spacer()
                                    PiksStatusBadge(text: "ADMIN", fg: c.accentInk, bg: c.accentSoft)
                                }
                                Text("Administrator account — full cloud storage managed directly by your server.")
                                    .font(.piks(12.5))
                                    .foregroundStyle(c.muted)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(c.accentSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(c.accent, lineWidth: 1.5)
                            )
                        } else if let granted = effectiveGrantedBytes {
                            let grantLabel = granted == 0 ? "Unlimited" : SetupStatusResponse.formatCompactQuota(granted)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Free Grant · \(grantLabel)")
                                        .font(.piks(15, weight: .bold))
                                        .foregroundStyle(c.ink)
                                    Spacer()
                                    PiksStatusBadge(text: "GRANTED", fg: c.success, bg: c.successSoft)
                                }
                                Text(
                                    granted == 0
                                        ? "You were granted unlimited storage for free. You can still upgrade to a paid plan anytime."
                                        : "You were granted \(grantLabel) for free. You can still upgrade to a paid plan anytime."
                                )
                                .font(.piks(12.5))
                                .foregroundStyle(c.muted)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(c.successSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(c.success.opacity(0.45), lineWidth: 1.5)
                            )
                        } else {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Free · \(freeQuotaLabel)")
                                        .font(.piks(14, weight: .semibold))
                                        .foregroundStyle(c.ink)
                                    Spacer()
                                    if currentTier == "free" {
                                        Text("CURRENT")
                                            .font(.piks(11.5, weight: .bold))
                                            .foregroundStyle(c.accent)
                                    }
                                }
                                Text("$0 · Included with Piks Cloud sign-up")
                                    .font(.piks(12.5))
                                    .foregroundStyle(c.muted)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(currentTier == "free" ? c.accentSoft : c.surfaceSubtle)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(currentTier == "free" ? c.accent : c.border, lineWidth: currentTier == "free" ? 1.5 : 1)
                            )
                        }

                        // Paid StoreKit 2 subscription tiers with staggered entrance + tier icons + smooth price transition
                        ForEach(Array(PiksCloudPlans.paid.enumerated()), id: \.element.id) { idx, tier in
                            let isCurrent = !isAdmin && currentTier == tier.id
                            let tierTint = Color(hex: PiksPlanColors(planId: tier.id).ringLight)
                            let pid = PiksCloudProductID.productId(tier: tier.id, yearly: cloudBillingYearly)
                            let storeProduct = pid.flatMap { vm.billing.product(for: $0) }
                            let priceText: String = {
                                if let p = storeProduct {
                                    return "\(p.displayPrice) / \(cloudBillingYearly ? "yr" : "mo")"
                                }
                                return "\(cloudBillingYearly ? tier.yearlyPrice : tier.monthlyPrice) / \(cloudBillingYearly ? "yr" : "mo")"
                            }()
                            let isThisPurchasing = vm.billing.isPurchasing && vm.billing.purchasingProductId == pid?.rawValue

                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 11) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(
                                                LinearGradient(
                                                    colors: [tierTint.opacity(0.95), tierTint.opacity(0.68)],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 38, height: 38)
                                        Image(systemName: icon(forPlan: tier.id))
                                            .font(.piks(16, weight: .semibold))
                                            .foregroundStyle(.white)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(tier.title)
                                                .font(.piks(15, weight: .bold))
                                                .foregroundStyle(c.ink)
                                            if tier.recommended && !isCurrent {
                                                Text("BEST VALUE")
                                                    .font(.piks(10.5, weight: .bold))
                                                    .foregroundStyle(.white)
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 2)
                                                    .background(tierTint)
                                                    .clipShape(Capsule())
                                            }
                                        }
                                        Text(tier.tagline)
                                            .font(.piks(12))
                                            .foregroundStyle(c.muted)
                                            .lineLimit(2)
                                    }
                                    Spacer(minLength: 4)
                                    if isCurrent {
                                        PiksStatusBadge(text: "CURRENT", fg: c.accentInk, bg: c.accentSoft)
                                    } else {
                                        Text(priceText)
                                            .font(.piks(14, weight: .bold))
                                            .foregroundStyle(c.ink)
                                            .contentTransition(.numericText())
                                    }
                                }

                                if !isCurrent {
                                    PiksPrimaryButton(
                                        title: isThisPurchasing ? "Processing…" : "Subscribe · \(priceText)",
                                        loading: isThisPurchasing,
                                        disabled: vm.billing.isPurchasing
                                    ) {
                                        PiksHaptics.tap()
                                        Task {
                                            await vm.purchaseCloudPlan(tier: tier.id, yearly: cloudBillingYearly)
                                        }
                                    }
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isCurrent ? c.accentSoft : c.surfaceSubtle)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(
                                        isCurrent ? c.accent : (tier.recommended ? tierTint.opacity(0.75) : c.border),
                                        lineWidth: (isCurrent || tier.recommended) ? 1.5 : 1
                                    )
                            )
                            .opacity(cloudCardsVisible ? 1 : 0)
                            .offset(y: cloudCardsVisible ? 0 : 12)
                            .animation(
                                .spring(response: 0.42, dampingFraction: 0.82).delay(Double(idx) * 0.045),
                                value: cloudCardsVisible
                            )
                        }

                        if vm.billing.isLoadingProducts {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Loading App Store prices…")
                                    .font(.piks(12.5))
                                    .foregroundStyle(c.muted)
                            }
                        }

                        if let err = vm.billing.lastError, !err.isEmpty {
                            Text(err)
                                .font(.piks(12.5, weight: .medium))
                                .foregroundStyle(c.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(c.dangerSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }

                        HStack(spacing: 10) {
                            PiksSecondaryButton(
                                title: "Restore Purchases",
                                icon: "arrow.clockwise"
                            ) {
                                PiksHaptics.tap()
                                Task { await vm.restoreCloudPurchases() }
                            }
                            .disabled(vm.billing.isPurchasing)

                            PiksSecondaryButton(
                                title: "Manage",
                                icon: "creditcard"
                            ) {
                                PiksHaptics.tap()
                                Task { await vm.billing.openManageSubscriptions() }
                            }
                        }

                        Text("Subscriptions automatically renew unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in your Apple Account Settings.")
                            .font(.piks(11.5))
                            .foregroundStyle(c.subtle)
                            .padding(.top, 2)

                        // The App Store requires the terms and the privacy policy where subscriptions are sold
                        PiksLegalLinks()
                    }
                    .padding(20)
                }
                .background(c.surface)

                // Animated Thank You Celebration Dialog overlay right inside the sheet (avoids iOS dual-sheet conflict!)
                if let info = vm.recentSubscriptionThankYou {
                    PiksSubscriptionThankYouOverlay(info: info) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            vm.recentSubscriptionThankYou = nil
                            isPresented = false
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    .zIndex(20)
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.8), value: vm.recentSubscriptionThankYou?.id)
            .navigationTitle("Piks Cloud Plans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        vm.recentSubscriptionThankYou = nil
                        isPresented = false
                    }
                }
            }
        }
        .presentationDetents([.large])
        .onAppear {
            cloudCardsVisible = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                cloudCardsVisible = true
            }
            if vm.billing.productsById.isEmpty {
                Task { await vm.billing.loadProducts() }
            }
        }
        .onDisappear {
            cloudCardsVisible = false
        }
    }

    private func icon(forPlan planId: String) -> String {
        switch planId {
        case "starter": return "cloud.fill"
        case "plus": return "icloud.and.arrow.up.fill"
        case "pro": return "sparkles"
        case "proplus": return "bolt.shield.fill"
        default: return "crown.fill"
        }
    }
}

/// Animated editorial hero graphic for the Piks Cloud Plans modal.
private struct PiksCloudPlansHeroGraphic: View {
    @Environment(\.piksColors) private var c
    @State private var floatUp = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(hex: 0x2979FF).opacity(c.isDark ? 0.36 : 0.20),
                            Color(hex: 0x6366F1).opacity(c.isDark ? 0.30 : 0.16),
                            c.surfaceRaised,
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(c.accent.opacity(0.28), lineWidth: 1)
                )

            // Gently pulsing concentric halo rings
            Circle()
                .stroke(c.accent.opacity(pulse ? 0.12 : 0.26), lineWidth: 1.2)
                .frame(width: pulse ? 176 : 148, height: pulse ? 176 : 148)
            Circle()
                .stroke(Color(hex: 0x6366F1).opacity(pulse ? 0.08 : 0.20), lineWidth: 1)
                .frame(width: pulse ? 132 : 108, height: pulse ? 132 : 108)

            // Orbiting twinkling sparkles
            Image(systemName: "sparkle")
                .font(.piks(13, weight: .bold))
                .foregroundStyle(Color(hex: 0x60A5FA))
                .offset(x: -78, y: floatUp ? -32 : -22)
                .opacity(pulse ? 1.0 : 0.45)
            Image(systemName: "sparkle")
                .font(.piks(16, weight: .bold))
                .foregroundStyle(Color(hex: 0xA78BFA))
                .offset(x: 82, y: floatUp ? -28 : -38)
                .opacity(pulse ? 0.55 : 1.0)
            Image(systemName: "lock.shield.fill")
                .font(.piks(14, weight: .semibold))
                .foregroundStyle(Color(hex: 0x10B981))
                .offset(x: 74, y: floatUp ? 28 : 20)

            // Levitating frosted cloud with the Piks logo
            VStack(spacing: 6) {
                ZStack {
                    Image(systemName: "cloud.fill")
                        .font(.piks(70, weight: .regular))
                        .foregroundStyle(c.isDark ? Color.white.opacity(0.16) : c.accent.opacity(0.18))
                        .offset(y: 4)

                    PiksLogo(size: 32)
                        .offset(y: 8)
                }
                .offset(y: floatUp ? -5 : 4)

                Text("Private Zero-Knowledge Cloud")
                    .font(.piks(13, weight: .bold))
                    .foregroundStyle(c.ink)
            }
        }
        .frame(height: 144)
        .clipped()
        .onAppear {
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                floatUp = true
            }
            withAnimation(.easeInOut(duration: 2.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

/// Animated Thank You celebration dialog displayed immediately after a successful subscription.
private struct PiksSubscriptionThankYouOverlay: View {
    @Environment(\.piksColors) private var c
    let info: CloudSubscriptionThankYouInfo
    let onDismiss: () -> Void

    @State private var popped = false
    @State private var ringExpanded = false

    private var tint: Color { Color(hex: info.accentHex) }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(spacing: 18) {
                // Bursting halo ring + spring-popping checkmark badge
                ZStack {
                    Circle()
                        .stroke(tint.opacity(ringExpanded ? 0.0 : 0.45), lineWidth: 3)
                        .frame(width: ringExpanded ? 124 : 64, height: ringExpanded ? 124 : 64)
                    Circle()
                        .fill(tint.opacity(0.16))
                        .frame(width: 84, height: 84)
                        .scaleEffect(popped ? 1.0 : 0.6)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [tint, tint.opacity(0.75)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 64, height: 64)
                        .shadow(color: tint.opacity(0.35), radius: 12, y: 4)
                        .overlay {
                            Image(systemName: "checkmark")
                                .font(.piks(28, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .scaleEffect(popped ? 1.0 : 0.35)

                    // Celebratory floating sparkles
                    ForEach(0..<4, id: \.self) { i in
                        let angles: [Double] = [-45, -135, 35, 145]
                        let rad = angles[i] * .pi / 180.0
                        let dist: CGFloat = popped ? 52 : 18
                        Image(systemName: "sparkle")
                            .font(.piks(i % 2 == 0 ? 14 : 11, weight: .bold))
                            .foregroundStyle(i % 2 == 0 ? tint : Color(hex: 0xF59E0B))
                            .offset(x: cos(rad) * dist, y: sin(rad) * dist)
                            .opacity(popped ? 1 : 0)
                    }
                }
                .frame(height: 112)

                VStack(spacing: 6) {
                    Text("Thank You for Subscribing!")
                        .font(.piks(20, weight: .bold))
                        .foregroundStyle(c.ink)
                        .multilineTextAlignment(.center)
                    Text("Your encrypted cloud storage is active right away.")
                        .font(.piks(13))
                        .foregroundStyle(c.muted)
                        .multilineTextAlignment(.center)
                }

                // Subscription Availed summary card
                VStack(spacing: 10) {
                    HStack {
                        Text("Plan")
                            .font(.piks(13))
                            .foregroundStyle(c.muted)
                        Spacer()
                        Text(info.planName)
                            .font(.piks(14, weight: .bold))
                            .foregroundStyle(c.ink)
                    }
                    Rectangle().fill(c.border).frame(height: 1)
                    HStack {
                        Text("Storage Unlocked")
                            .font(.piks(13))
                            .foregroundStyle(c.muted)
                        Spacer()
                        Text("\(info.storageLabel) Encrypted")
                            .font(.piks(14, weight: .bold))
                            .foregroundStyle(tint)
                    }
                    if !info.priceLabel.isEmpty {
                        Rectangle().fill(c.border).frame(height: 1)
                        HStack {
                            Text("Billing")
                                .font(.piks(13))
                                .foregroundStyle(c.muted)
                            Spacer()
                            Text(info.priceLabel)
                                .font(.piks(13.5, weight: .semibold))
                                .foregroundStyle(c.ink)
                        }
                    }
                    Rectangle().fill(c.border).frame(height: 1)
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                            .font(.piks(13, weight: .semibold))
                            .foregroundStyle(c.success)
                        Text("Zero-Knowledge AES-256-GCM Vault Included")
                            .font(.piks(12, weight: .medium))
                            .foregroundStyle(c.success)
                        Spacer()
                    }
                }
                .padding(14)
                .background(c.surfaceSubtle)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(tint.opacity(0.35), lineWidth: 1))

                PiksPrimaryButton(title: "Start Using My Storage", icon: "checkmark.circle.fill") {
                    PiksHaptics.tap()
                    onDismiss()
                }
            }
            .padding(22)
            .background(c.surfaceRaised)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(c.borderStrong, lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                popped = true
            }
            withAnimation(.easeOut(duration: 0.9)) {
                ringExpanded = true
            }
        }
    }
}
