import AuthenticationServices
import PiksCore
import SwiftUI
import UIKit

/// Settings > Delete Account: what goes, who's asking, the typed word, and one red button.
struct DeleteAccountScreen: View {
    @Environment(\.piksColors) private var c
    @Environment(\.openURL) private var openURL
    let vm: PiksViewModel
    let state: AccountDeletionState
    let username: String

    @State private var password = ""
    @State private var typedWord = ""
    @State private var appleNonce = ""

    private static let bottomId = "deleteAccountBottom"

    private var flow: AccountDeletionFlow { vm.accountDeletion }
    private var editable: Bool { !state.busy && !state.outcomeUnknown }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        content
                        Color.clear
                            .frame(height: 1)
                            .id(Self.bottomId)
                    }
                    .frame(maxWidth: 560)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: state.message) { _, message in
                    guard let message else { return }
                    withAnimation { proxy.scrollTo(Self.bottomId, anchor: .bottom) }
                    UIAccessibility.post(notification: .announcement, argument: message)
                }
                .onChange(of: state.busy) { _, busy in
                    if busy { withAnimation { proxy.scrollTo(Self.bottomId, anchor: .bottom) } }
                }
            }
        }
        .background(c.canvas.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { flow.close() }
        .task { await flow.load() }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Button {
                flow.close()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.piks(17, weight: .semibold))
                    .foregroundStyle(state.busy ? c.subtle : c.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(state.busy)
            .accessibilityLabel("Back to Settings")
            Text("Delete Account")
                .font(.piks(18, weight: .semibold))
                .foregroundStyle(c.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .toastsStayClear()
    }

    @ViewBuilder
    private var content: some View {
        if state.loading {
            ProgressView()
                .tint(c.accent)
                .frame(maxWidth: .infinity)
                .padding(.top, 72)
        } else if let error = state.loadError {
            notice(title: "Couldn't load this page", text: error) {
                DeleteAccountButton(title: "Try again") {
                    Task { await flow.load() }
                }
            }
        } else if let blocked = state.blocked {
            blockedNotice(blocked)
        } else if let info = state.info {
            form(info)
        }
    }

    // MARK: - Not possible

    @ViewBuilder
    private func blockedNotice(_ reason: PiksAccountDeletion.Blocked) -> some View {
        switch reason {
        case .adminAccount:
            notice(
                title: "Administrator accounts cannot be deleted",
                text: "Deleting an administrator account from Delete Account is not permitted."
            ) { EmptyView() }
        case .lastAdmin:
            notice(
                title: "You're the only administrator",
                text: "This server needs at least one administrator, so your account can't be deleted yet. "
                    + "Open Admin, make someone else an administrator, then come back here."
            ) { EmptyView() }
        case .noIdentityCheck:
            notice(
                title: "We can't confirm it's you here",
                text: "This account has no password, and this server can't check another sign-in. "
                    + "Ask the server's administrator to delete it, or see our support page for help."
            ) {
                DeleteAccountButton(title: "Open support page") { openURL(PiksAccountDeletion.supportURL) }
            }
        }
    }

    private func notice<Action: View>(
        title: String,
        text: String,
        @ViewBuilder action: () -> Action
    ) -> some View {
        PiksCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.piks(16, weight: .semibold))
                    .foregroundStyle(c.ink)
                Text(text)
                    .font(.piks(14))
                    .foregroundStyle(c.muted)
            }
            .accessibilityElement(children: .combine)
            action()
        }
    }

    // MARK: - Form

    @ViewBuilder
    private func form(_ info: AccountDeletionInfo) -> some View {
        Text(verbatim: "This deletes the account @\(username) and everything in it for good. It can't be undone.")
            .font(.piks(15))
            .foregroundStyle(c.ink)

        PiksCard {
            sectionTitle("What gets deleted")
            ForEach(PiksAccountDeletion.whatIsDeleted(info), id: \.self) { line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: "•")
                        .foregroundStyle(c.danger)
                        .accessibilityHidden(true)
                    Text(line)
                        .foregroundStyle(c.ink)
                }
                .font(.piks(14))
            }
            Text(
                "Want to keep your photos? Download them before you go on. "
                    + "Photos in this device's Photos app stay where they are."
            )
            .font(.piks(14))
            .foregroundStyle(c.muted)
        }

        if let subscription = info.activeSubscription {
            subscriptionWarning(subscription)
        }

        PiksCard {
            sectionTitle("Confirm it's you")
            if state.checks.count > 1, let check = state.check {
                PiksSegmentedBar(
                    options: state.checks.map { ($0, Self.label($0)) },
                    selected: check,
                    onSelect: { flow.choose($0) }
                )
                .disabled(!editable || state.signingIn)
            }
            identityCheck
        }

        if let message = state.message {
            Text(message)
                .font(.piks(14, weight: .medium))
                .foregroundStyle(state.outcomeUnknown ? c.ink : c.danger)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(state.outcomeUnknown ? c.warningSoft : c.dangerSoft)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }

        if state.outcomeUnknown {
            DeleteAccountButton(
                title: state.checkingOutcome ? "Checking…" : "Check again",
                loading: state.checkingOutcome
            ) {
                Task { await flow.checkOutcomeAgain() }
            }
        } else {
            DeleteAccountButton(
                title: submitTitle,
                danger: true,
                loading: state.busy,
                disabled: !state.canSubmit(password: password, typedWord: typedWord)
            ) {
                let (password, typedWord) = (password, typedWord)
                Task { await flow.submit(password: password, typedWord: typedWord) }
            }
            if state.busy {
                Text("Keep Piks open until this is done.")
                    .font(.piks(12.5))
                    .foregroundStyle(c.muted)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var submitTitle: String {
        if state.deleting { return "Deleting your account…" }
        return state.checkingOutcome ? "Checking your account…" : "Delete my account"
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.piks(16, weight: .semibold))
            .foregroundStyle(c.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func subscriptionWarning(_ subscription: AccountSubscription) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "creditcard")
                    .font(.piks(16, weight: .semibold))
                    .foregroundStyle(c.warning)
                    .accessibilityHidden(true)
                sectionTitle("Cancel your subscription too")
            }
            Text(PiksAccountDeletion.subscriptionWarning(subscription))
                .font(.piks(14))
                .foregroundStyle(c.ink)
            if let url = subscription.manageUrl.flatMap({ URL(string: $0) }) {
                DeleteAccountButton(title: "Manage subscriptions") { openURL(url) }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(c.warningSoft)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(c.warning.opacity(0.45), lineWidth: 1))
    }

    // MARK: - Identity check

    private static func label(_ check: PiksAccountDeletion.IdentityCheck) -> String {
        switch check {
        case .apple: return "Apple"
        case .google: return "Google"
        case .password: return "Password"
        }
    }

    @ViewBuilder
    private var identityCheck: some View {
        if let check = state.check {
            if check == .password {
                PiksPasswordField("Account password", text: $password)
                    .disabled(!editable)
            } else if state.confirmedSignIn == check {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(c.success)
                        .accessibilityHidden(true)
                    Text("Signed in with \(Self.label(check))")
                        .foregroundStyle(c.ink)
                }
                .font(.piks(14, weight: .medium))
                .frame(minHeight: 44)
            } else if check == .apple {
                appleButton
            } else {
                DeleteAccountButton(
                    title: "Sign in again with Google",
                    loading: state.signingIn,
                    disabled: !editable
                ) {
                    Task { await vm.confirmDeletionWithGoogle() }
                }
            }
        }
    }

    private var appleButton: some View {
        SignInWithAppleButton(.continue) { request in
            flow.beginSignIn()
            vm.container.appLockManager.suppressNextLockOnce()
            let nonce = AuthScreen.randomURLSafeNonce()
            appleNonce = nonce
            request.nonce = AuthScreen.sha256Hex(nonce)
        } onCompletion: { result in
            flow.finishSignIn(appleResult(result))
            appleNonce = ""
        }
        .signInWithAppleButtonStyle(c.isDark ? .white : .black)
        .frame(height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .disabled(!editable || state.signingIn)
    }

    private func appleResult(_ result: Result<ASAuthorization, Error>) -> IdentitySignInResult {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let idToken = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
                return .failed("Apple didn't confirm the sign-in. Please try again.")
            }
            return .apple(
                idToken: idToken,
                nonce: appleNonce,
                authorizationCode: credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            )
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code == .canceled { return .cancelled }
            return .failed("Signing in with Apple didn't work. Please try again.")
        }
    }
}

/// Grows with large text, unlike the fixed height of the buttons in lists and dialogs.
private struct DeleteAccountButton: View {
    @Environment(\.piksColors) private var c
    let title: String
    var danger = false
    var loading = false
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if loading {
                    ProgressView()
                        .tint(danger ? .white : c.accent)
                }
                Text(title)
                    .font(.piks(14, weight: .semibold))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(danger ? Color.white : c.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background((danger ? c.danger : c.surface).opacity(disabled || loading ? 0.5 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(danger ? Color.clear : c.borderStrong, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(disabled || loading)
    }
}
