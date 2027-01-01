import Foundation

/// The switch for signing in to a person's own Piks server. Off for now, so new sign-ins always use Piks Cloud.
public enum SelfHosting {
    /// True brings back the choice and the address field on the sign-in screen.
    public static let isOffered = false

    /// Where a sign-in goes. While the choice is off that is Piks Cloud, or the server this app already used: sessions end
    /// after a while, and people with their own server must be able to sign in to it again.
    public static func signInServer(_ requested: String, saved: String, offered: Bool = isOffered) -> String {
        let url = SettingsStore.normalizeServerUrl(requested)
        let isSaved = !url.isEmpty && url == SettingsStore.normalizeServerUrl(saved)
        return offered || isSaved ? url : PiksCoreInfo.defaultCloudURL
    }
}
