import Foundation
import Observation

public struct AccountDeletionState: Equatable, Sendable {
    public var loading = true
    public var loadError: String? = nil
    public var info: AccountDeletionInfo? = nil
    public var checks: [PiksAccountDeletion.IdentityCheck] = []
    public var check: PiksAccountDeletion.IdentityCheck? = nil
    public var blocked: PiksAccountDeletion.Blocked? = nil
    /// The sign-in that was just repeated, Apple or Google.
    public var confirmedSignIn: PiksAccountDeletion.IdentityCheck? = nil
    public var signingIn = false
    public var deleting = false
    public var checkingOutcome = false
    /// The request was sent, but nobody could say yet what came of it.
    public var outcomeUnknown = false
    public var message: String? = nil

    public init() {}

    public var busy: Bool { deleting || checkingOutcome }

    public func canSubmit(password: String, typedWord: String) -> Bool {
        guard let word = info?.confirmationText, let check else { return false }
        let identified = check == .password ? !password.isEmpty : confirmedSignIn == check
        return !loading && !busy && !outcomeUnknown && blocked == nil && identified
            && PiksAccountDeletion.isConfirmed(typedWord, word: word)
    }
}

public enum IdentitySignInResult: Equatable, Sendable {
    case apple(idToken: String, nonce: String?, authorizationCode: String?)
    case google(idToken: String)
    case cancelled
    case failed(String)
}

public protocol AccountDeletionAPI {
    func getAccountDeletionInfo() async throws -> AccountDeletionInfo
    func deleteAccount(confirmation: String, proof: AccountDeletionProof) async throws -> AccountDeletionResult
    func me() async throws -> UserProfile
}

extension PiksApiClient: AccountDeletionAPI {}

@MainActor
public protocol AccountDeletionHost: AnyObject {
    var canUseGoogle: Bool { get }

    /// The value sign-in would send for this typed password.
    func accountSecret(typedPassword: String) async throws -> String

    /// Kept across restarts, so an answer that was missed still cleans up this device later.
    func setDeletionPending(_ pending: Bool)

    /// `forgetAccount` also removes what a normal sign-out keeps for the next sign-in.
    func signOutLocally(notice: PiksSignInNotice, forgetAccount: Bool) async
}

/// The steps of Settings > Delete Account. No state means the page is closed. Keep in step with Android.
@Observable
@MainActor
public final class AccountDeletionFlow {
    public private(set) var state: AccountDeletionState? = nil

    @ObservationIgnored private let api: any AccountDeletionAPI
    @ObservationIgnored private weak var host: (any AccountDeletionHost)?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let pause: (TimeInterval) async -> Void
    @ObservationIgnored private var signInProof: (proof: AccountDeletionProof, at: Date)? = nil

    public init(
        api: any AccountDeletionAPI,
        host: any AccountDeletionHost,
        now: @escaping () -> Date = Date.init,
        pause: @escaping (TimeInterval) async -> Void = { try? await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) }
    ) {
        self.api = api
        self.host = host
        self.now = now
        self.pause = pause
    }

    public func open() {
        guard state == nil else { return }
        state = AccountDeletionState()
        signInProof = nil
    }

    public func close() {
        guard state?.busy != true else { return }
        signInProof = nil
        state = nil
    }

    public func load() async {
        guard let current = state, !current.busy, !current.outcomeUnknown else { return }
        state = AccountDeletionState()
        do {
            let info = try await api.getAccountDeletionInfo()
            let checks = PiksAccountDeletion.identityChecks(
                serverMethods: info.reauthMethods,
                googleAvailable: host?.canUseGoogle ?? false
            )
            change {
                $0.loading = false
                $0.info = info
                $0.checks = checks
                $0.check = checks.first
                $0.blocked = PiksAccountDeletion.blocked(info: info, checks: checks)
            }
        } catch {
            // The page was closed meanwhile
            if Task.isCancelled { return }
            if (error as? ApiException)?.status == 401 {
                await finish(PiksAccountDeletion.sessionEndedNotice, forgetAccount: false)
            } else {
                change {
                    $0.loading = false
                    $0.loadError = PiksAccountDeletion.loadFailure(error)
                }
            }
        }
    }

    public func choose(_ check: PiksAccountDeletion.IdentityCheck) {
        guard state?.busy == false else { return }
        change {
            $0.check = check
            $0.message = nil
        }
    }

    /// False when a sign-in can't start now.
    @discardableResult
    public func beginSignIn() -> Bool {
        guard let state, !state.busy, !state.signingIn else { return false }
        change {
            $0.signingIn = true
            $0.message = nil
        }
        return true
    }

    public func finishSignIn(_ result: IdentitySignInResult) {
        switch result {
        case .apple(let idToken, let nonce, let code):
            signInProof = (.apple(idToken: idToken, nonce: nonce, authorizationCode: code), now())
            change { $0.confirmedSignIn = .apple }
        case .google(let idToken):
            signInProof = (.google(idToken: idToken), now())
            change { $0.confirmedSignIn = .google }
        case .cancelled:
            break
        case .failed(let message):
            change { $0.message = message }
        }
        change { $0.signingIn = false }
    }

    public func submit(password: String, typedWord: String) async {
        guard let current = state, let info = current.info, let check = current.check, let host,
              current.canSubmit(password: password, typedWord: typedWord) else { return }
        // Set before anything is awaited, so a second tap finds the page busy
        change {
            $0.deleting = true
            $0.message = nil
        }

        let proof: AccountDeletionProof
        if check == .password {
            do {
                proof = .password(try await host.accountSecret(typedPassword: password))
            } catch {
                onNotSent(error)
                return
            }
        } else if let signIn = signInProof,
                  now().timeIntervalSince(signIn.at) < PiksAccountDeletion.signInValidSeconds(check) {
            proof = signIn.proof
        } else {
            refuse(PiksAccountDeletion.signInExpired, signInAgain: true)
            return
        }

        host.setDeletionPending(true)
        do {
            let result = try await api.deleteAccount(confirmation: info.confirmationText, proof: proof)
            if result.ok {
                await finish(PiksAccountDeletion.deletedNotice(result: result, info: info), forgetAccount: true)
            } else {
                await settleOutcome()
            }
        } catch {
            await onFailed(PiksAccountDeletion.failure(error))
        }
    }

    private func onNotSent(_ error: Error) {
        switch PiksAccountDeletion.failure(error) {
        case .refused(let message, let signInAgain):
            refuse(message, signInAgain: signInAgain)
        default:
            let own = error is PiksAccountPassword.UnknownFormatError ? error.localizedDescription : nil
            refuse(own ?? PiksAccountDeletion.notSent)
        }
    }

    private func onFailed(_ failure: PiksAccountDeletion.Failure) async {
        switch failure {
        case .unclear:
            await settleOutcome()
        case .signedOut:
            await finish(PiksAccountDeletion.sessionEndedNotice, forgetAccount: false)
        case .notPossible(let reason):
            host?.setDeletionPending(false)
            change {
                $0.deleting = false
                $0.blocked = reason
            }
        case .refused(let message, let signInAgain):
            host?.setDeletionPending(false)
            refuse(message, signInAgain: signInAgain)
        }
    }

    private func refuse(_ message: String, signInAgain: Bool = false) {
        if signInAgain { signInProof = nil }
        change {
            $0.deleting = false
            $0.checkingOutcome = false
            if signInAgain { $0.confirmedSignIn = nil }
            $0.message = message
        }
    }

    public func checkOutcomeAgain() async {
        guard let state, state.outcomeUnknown, !state.busy else { return }
        await settleOutcome()
    }

    private enum Session { case active, ended, unknown }

    private func settleOutcome() async {
        change {
            $0.deleting = false
            $0.checkingOutcome = true
            $0.message = nil
        }
        var session = await currentSession()
        if session == .active {
            // The server may still be working on the request
            await pause(3)
            session = await currentSession()
        }
        switch session {
        case .active:
            host?.setDeletionPending(false)
            change { $0.outcomeUnknown = false }
            refuse(PiksAccountDeletion.stillExists)
        case .ended:
            await finish(PiksAccountDeletion.unconfirmedNotice, forgetAccount: true)
        case .unknown:
            change {
                $0.checkingOutcome = false
                $0.outcomeUnknown = true
                $0.message = PiksAccountDeletion.outcomeUnknown
            }
        }
    }

    private func currentSession() async -> Session {
        do {
            _ = try await api.me()
            return .active
        } catch {
            return (error as? ApiException)?.status == 401 ? .ended : .unknown
        }
    }

    private func finish(_ notice: PiksSignInNotice, forgetAccount: Bool) async {
        await host?.signOutLocally(notice: notice, forgetAccount: forgetAccount)
        signInProof = nil
        state = nil
    }

    /// Does nothing once the page is closed.
    private func change(_ transform: (inout AccountDeletionState) -> Void) {
        guard var next = state else { return }
        transform(&next)
        state = next
    }
}
