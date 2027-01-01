import SwiftUI
import PiksCore

/// Full-screen prompt shown to newly created Google/Apple accounts so they can pick their `@username`
/// before entering the gallery (preserves their one-time username change for later in Settings).
public struct ChooseUsernameScreen: View {
    @Environment(\.piksColors) private var c
    @Bindable var vm: PiksViewModel

    @State private var draft: String = ""
    @State private var checking = false
    @State private var availability: UsernameAvailabilityResponse? = nil
    @State private var submitting = false
    @State private var errorMessage: String? = nil
    @State private var checkTask: Task<Void, Never>? = nil

    private var cleaned: String {
        PiksAlbumSharing.cleanUsernamePreservingCase(draft)
    }

    private var formatValid: Bool {
        PiksAlbumSharing.isValidUsernameFormat(cleaned)
    }

    private var availMatches: UsernameAvailabilityResponse? {
        guard let a = availability, a.username.caseInsensitiveCompare(cleaned) == .orderedSame else { return nil }
        return a
    }

    public var body: some View {
        ZStack {
            c.canvas.ignoresSafeArea()
            RadialGradient(
                colors: [c.accent.opacity(c.isDark ? 0.18 : 0.11), Color.clear],
                center: .center,
                startRadius: 0,
                endRadius: 460
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 56)

                    VStack(spacing: 0) {
                        AnimatedPiksLogo(size: 62, continuousPulse: submitting)
                        Spacer().frame(height: 16)
                        Text("Choose your username")
                            .font(.piks(26, weight: .bold))
                            .foregroundStyle(c.ink)
                            .multilineTextAlignment(.center)
                        Spacer().frame(height: 6)
                        Text("People use your @username to invite you to shared albums. You can change it once later in Settings.")
                            .font(.piks(13.5))
                            .foregroundStyle(c.muted)
                            .multilineTextAlignment(.center)

                        Spacer().frame(height: 22)

                        PiksCard {
                            VStack(alignment: .leading, spacing: 14) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Username")
                                        .font(.piks(12, weight: .medium))
                                        .foregroundStyle(c.muted)
                                    PiksTextField("e.g. maria.s", text: $draft, autocapitalization: .never)
                                        .disabled(submitting)
                                        .onChange(of: draft) { _, _ in scheduleAvailabilityCheck() }
                                }

                                HStack(spacing: 6) {
                                    if cleaned.isEmpty {
                                        Text("3–32 characters: letters, numbers, dots, hyphens or underscores.")
                                            .font(.piks(12))
                                            .foregroundStyle(c.subtle)
                                    } else if !formatValid {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.piks(13))
                                            .foregroundStyle(c.danger)
                                        Text("3–32 characters starting with a letter or number.")
                                            .font(.piks(12))
                                            .foregroundStyle(c.danger)
                                    } else if checking {
                                        ProgressView().controlSize(.mini).tint(c.accent)
                                        Text("Checking @\(cleaned)…")
                                            .font(.piks(12))
                                            .foregroundStyle(c.muted)
                                    } else if let a = availMatches, a.available {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.piks(13))
                                            .foregroundStyle(c.success)
                                        Text("@\(cleaned) is available")
                                            .font(.piks(12, weight: .semibold))
                                            .foregroundStyle(c.success)
                                    } else if let a = availMatches, !a.available {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.piks(13))
                                            .foregroundStyle(c.danger)
                                        Text(a.message ?? "That username is already taken.")
                                            .font(.piks(12))
                                            .foregroundStyle(c.danger)
                                    }
                                }
                                .frame(minHeight: 18, alignment: .leading)

                                if let err = errorMessage, !err.isEmpty {
                                    Text(err)
                                        .font(.piks(12.5, weight: .medium))
                                        .foregroundStyle(c.danger)
                                        .padding(10)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(c.dangerSoft)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }

                                PiksPrimaryButton(
                                    title: submitting ? "Saving…" : "Continue as @\(cleaned.isEmpty ? (vm.user?.username ?? "") : cleaned)",
                                    loading: submitting,
                                    disabled: submitting || !formatValid || (availMatches != nil && !(availMatches?.available ?? true))
                                ) {
                                    PiksHaptics.tap()
                                    Task { await submitUsername() }
                                }

                                Button {
                                    PiksHaptics.tap()
                                    Task { await vm.logout() }
                                } label: {
                                    Text("Sign out")
                                        .font(.piks(13, weight: .medium))
                                        .foregroundStyle(c.muted)
                                        .frame(maxWidth: .infinity)
                                        .padding(.top, 2)
                                }
                                .buttonStyle(.plain)
                                .disabled(submitting)
                            }
                        }
                    }
                    .frame(maxWidth: 420)

                    Spacer(minLength: 32)
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            if draft.isEmpty {
                draft = vm.user?.username ?? ""
                scheduleAvailabilityCheck()
            }
        }
    }

    private func scheduleAvailabilityCheck() {
        checkTask?.cancel()
        errorMessage = nil
        let candidate = cleaned
        guard !candidate.isEmpty, formatValid else {
            availability = nil
            checking = false
            return
        }
        checking = true
        checkTask = Task {
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard !Task.isCancelled else { return }
            let res = await vm.checkUsernameAvailable(candidate)
            await MainActor.run {
                if cleaned.caseInsensitiveCompare(candidate) == .orderedSame {
                    availability = res
                    checking = false
                }
            }
        }
    }

    private func submitUsername() async {
        guard formatValid, !submitting else { return }
        submitting = true
        errorMessage = nil
        defer { submitting = false }
        if let err = await vm.updateUsername(cleaned) {
            errorMessage = err
        }
    }
}
