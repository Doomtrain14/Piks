import Foundation

/// What people confirm before anything leaves Trash for good. Keep in step with `PiksPermanentDeletion` on Android.
public enum PiksPermanentDeletion {
    public static let word = "delete"

    public static func isConfirmed(_ input: String) -> Bool {
        input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == word
    }

    /// `size` is the formatted storage the items take, when known.
    public static func message(itemCount: Int, size: String? = nil) -> String {
        let items: String
        switch itemCount {
        case ..<1: items = "Everything in Trash"
        case 1: items = "1 item"
        default: items = "\(itemCount) items"
        }
        return "\(items)\(size.map { " (\($0))" } ?? "") will be deleted forever. This can't be undone."
    }
}
