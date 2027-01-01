import SwiftUI
import UIKit
import PiksCore

// MARK: - Unified Haptics Helper

public enum PiksHaptics {
    @MainActor
    public static func tap() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
    }

    @MainActor
    public static func medium() {
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
    }

    @MainActor
    public static func tick() {
        let gen = UISelectionFeedbackGenerator()
        gen.selectionChanged()
    }

    @MainActor
    public static func success() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
    }

    @MainActor
    public static func error() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.error)
    }
}

// MARK: - Uniform Compact 42pt Inputs & Big-Dot Password Field

public struct PiksTextField: View {
    @Environment(\.piksColors) private var c
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var autocapitalization: TextInputAutocapitalization = .never
    var leadingIcon: String? = nil

    public init(
        _ placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default,
        autocapitalization: TextInputAutocapitalization = .never,
        leadingIcon: String? = nil
    ) {
        self.placeholder = placeholder
        self._text = text
        self.keyboard = keyboard
        self.autocapitalization = autocapitalization
        self.leadingIcon = leadingIcon
    }

    public var body: some View {
        HStack(spacing: 8) {
            if let icon = leadingIcon {
                Image(systemName: icon)
                    .font(.piks(14, weight: .medium))
                    .foregroundStyle(c.muted)
            }
            TextField(placeholder, text: $text)
                .font(.piks(14))
                .foregroundStyle(c.ink)
                .keyboardType(keyboard)
                .textInputAutocapitalization(autocapitalization)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(c.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(c.borderStrong, lineWidth: 1)
        )
    }
}

public struct PiksPasswordField: View {
    @Environment(\.piksColors) private var c
    let placeholder: String
    @Binding var text: String
    var onSubmitAction: (() -> Void)? = nil
    @State private var revealed = false

    public init(_ placeholder: String, text: Binding<String>, onSubmit: (() -> Void)? = nil) {
        self.placeholder = placeholder
        self._text = text
        self.onSubmitAction = onSubmit
    }

    public var body: some View {
        HStack(spacing: 8) {
            if revealed {
                TextField(placeholder, text: $text)
                    .font(.piks(14))
                    .foregroundStyle(c.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { onSubmitAction?() }
            } else {
                SecureField(placeholder, text: $text)
                    .font(.piks(16, weight: .semibold))
                    .foregroundStyle(c.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { onSubmitAction?() }
            }
            Button {
                revealed.toggle()
            } label: {
                Image(systemName: revealed ? "eye.slash" : "eye")
                    .font(.piks(14))
                    .foregroundStyle(c.muted)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(c.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(c.borderStrong, lineWidth: 1)
        )
    }
}

/// Masked numeric PIN field (4–6 ASCII digits only) for App Lock setup, change, and verification.
public struct PiksPinField: View {
    @Environment(\.piksColors) private var c
    let placeholder: String
    @Binding var text: String
    var leadingIcon: String? = "lock"
    var onSubmitAction: (() -> Void)? = nil
    @State private var revealed = false

    public init(
        _ placeholder: String,
        text: Binding<String>,
        leadingIcon: String? = "lock",
        onSubmit: (() -> Void)? = nil
    ) {
        self.placeholder = placeholder
        self._text = text
        self.leadingIcon = leadingIcon
        self.onSubmitAction = onSubmit
    }

    public var body: some View {
        HStack(spacing: 8) {
            if let icon = leadingIcon {
                Image(systemName: icon)
                    .font(.piks(14, weight: .medium))
                    .foregroundStyle(c.muted)
            }
            if revealed {
                TextField(placeholder, text: $text)
                    .font(.piks(15, weight: .semibold))
                    .foregroundStyle(c.ink)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { onSubmitAction?() }
            } else {
                SecureField(placeholder, text: $text)
                    .font(.piks(16, weight: .semibold))
                    .foregroundStyle(c.ink)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { onSubmitAction?() }
            }
            Button {
                revealed.toggle()
            } label: {
                Image(systemName: revealed ? "eye.slash" : "eye")
                    .font(.piks(14))
                    .foregroundStyle(c.muted)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(c.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(c.borderStrong, lineWidth: 1)
        )
        .onChange(of: text) { _, updated in
            let sanitized = PinHasher.sanitizePinInput(updated)
            if sanitized != updated {
                text = sanitized
            }
        }
    }
}

// MARK: - Adaptive Grid Columns (iPad & landscape)

/// Grid column count that keeps tiles about phone-sized: the configured count on phone-width
/// containers, proportionally more on iPad and in landscape.
public enum PiksAdaptiveGrid {
    /// Widest iPhone in portrait.
    private static let phoneReferenceWidth: CGFloat = 440
    private static let maxColumns = 16

    public static func columns(base: Int, width: CGFloat) -> Int {
        guard width > 0 else { return base }
        let scaled = Int((width * CGFloat(base) / phoneReferenceWidth).rounded(.down))
        return min(max(base, scaled), max(base, maxColumns))
    }
}

// MARK: - Crisp Spring Bubble-Grow Grid Reveal

public struct PiksBubbleRevealModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let itemKey: String
    let revealKey: String
    let staggerIndex: Int
    let isFastScrolling: () -> Bool
    let isDeleting: Bool

    @State private var revealed = false
    @State private var fastReveal = false

    public func body(content: Content) -> some View {
        let initialScale: CGFloat = fastReveal ? 0.86 : 0.62
        let initialOpacity: Double = fastReveal ? 0.25 : 0.0
        let targetScale: CGFloat = {
            if reduceMotion { return isDeleting ? 0.85 : 1.0 }
            if isDeleting { return 0.42 }
            return revealed ? 1.0 : initialScale
        }()
        let targetOpacity: Double = {
            if isDeleting { return 0.0 }
            if reduceMotion { return 1.0 }
            return revealed ? 1.0 : initialOpacity
        }()
        content
            .scaleEffect(targetScale)
            .opacity(targetOpacity)
            .animation(.easeIn(duration: 0.21), value: isDeleting)
            .task(id: "\(itemKey)_\(revealKey)") {
                if reduceMotion {
                    revealed = true
                    return
                }
                let fast = isFastScrolling()
                fastReveal = fast
                revealed = false
                if !fast && staggerIndex > 0 && staggerIndex <= 14 {
                    try? await Task.sleep(nanoseconds: UInt64(staggerIndex) * 24_000_000)
                }
                guard !Task.isCancelled else { return }
                let anim: Animation = fast
                    ? .spring(response: 0.22, dampingFraction: 0.85)
                    : .spring(response: 0.38, dampingFraction: 0.64)
                withAnimation(anim) {
                    revealed = true
                }
            }
    }
}

public extension View {
    func piksBubbleReveal(
        itemKey: String,
        revealKey: String,
        staggerIndex: Int = 0,
        isFastScrolling: @escaping () -> Bool = { false },
        isDeleting: Bool = false
    ) -> some View {
        modifier(PiksBubbleRevealModifier(
            itemKey: itemKey,
            revealKey: revealKey,
            staggerIndex: staggerIndex,
            isFastScrolling: isFastScrolling,
            isDeleting: isDeleting
        ))
    }
}

// MARK: - Buttons & Cards

public struct PiksPrimaryButton: View {
    @Environment(\.piksColors) private var c
    let title: String
    var icon: String? = nil
    var loading: Bool = false
    var danger: Bool = false
    var disabled: Bool = false
    let action: () -> Void

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if loading {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(0.8)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.piks(14, weight: .semibold))
                }
                Text(title)
                    .font(.piks(14, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background((danger ? c.danger : c.accent).opacity(disabled || loading ? 0.5 : 1.0))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .disabled(disabled || loading)
        .buttonStyle(.plain)
    }
}

public struct PiksSecondaryButton: View {
    @Environment(\.piksColors) private var c
    let title: String
    var icon: String? = nil
    var danger: Bool = false
    let action: () -> Void

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.piks(13, weight: .semibold))
                }
                Text(title)
                    .font(.piks(13.5, weight: .semibold))
            }
            .foregroundStyle(danger ? c.danger : c.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(danger ? c.dangerSoft : c.surfaceSubtle)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(danger ? c.danger.opacity(0.35) : c.borderStrong, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

public struct PiksSegmentedBar<Value: Hashable>: View {
    public let options: [(Value, String)]
    public let selected: Value
    public let onSelect: (Value) -> Void

    public init(options: [(Value, String)], selected: Value, onSelect: @escaping (Value) -> Void) {
        self.options = options
        self.selected = selected
        self.onSelect = onSelect
    }

    public var body: some View {
        Picker("", selection: Binding(
            get: { selected },
            set: { next in
                if next != selected { PiksHaptics.tick() }
                onSelect(next)
            }
        )) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, pair in
                Text(pair.1).tag(pair.0)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

public struct PiksCard<Content: View>: View {
    @Environment(\.piksColors) private var c
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(c.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(c.border, lineWidth: 1)
        )
    }
}

/// Small colored label such as "CURRENT" or "ADMIN".
struct PiksStatusBadge: View {
    let text: String
    let fg: Color
    let bg: Color

    var body: some View {
        Text(text)
            .font(.piks(11.5, weight: .bold))
            .foregroundStyle(fg)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

// MARK: - Media Thumbnail & Avatar Views

public struct PiksAvatarView: View {
    @Environment(\.piksColors) private var c
    let userId: String
    let displayName: String
    let hasAvatar: Bool
    let avatarVersion: String?
    let prefetcher: MediaPrefetcher
    var size: CGFloat = 36
    var showsBorder: Bool = true

    @State private var image: UIImage?

    public var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    c.accentSoft
                    Text(FormatUtils.initials(displayName))
                        .font(.piks(size * 0.38, weight: .bold))
                        .foregroundStyle(c.accentInk)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            if showsBorder {
                Circle().stroke(c.borderStrong, lineWidth: 1)
            }
        }
        .task(id: "\(userId)_\(avatarVersion ?? "")_\(hasAvatar)") {
            guard hasAvatar else { image = nil; return }
            image = await prefetcher.loadAvatar(userId: userId, version: avatarVersion)
        }
    }
}

public struct PiksMediaThumbView: View {
    @Environment(\.piksColors) private var c
    let item: MediaItem
    let prefetcher: MediaPrefetcher
    let vaultUnlocked: Bool
    var shareKeyVersion: Int64 = 0
    var maxPixelSize: Int = 360

    @State private var uiImage: UIImage?
    @State private var loaded = false

    public var body: some View {
        let isLocked = item.isEncrypted && !vaultUnlocked
        let resolvedImage: UIImage? = isLocked
            ? nil
            : (uiImage ?? prefetcher.cachedThumbnail(mediaId: item.id, isEncrypted: item.isEncrypted))

        Color.clear
            .background(isLocked ? c.surfaceRaised : c.surfaceSubtle)
            .overlay {
                if isLocked {
                    Image(systemName: "lock")
                        .font(.piks(22, weight: .medium))
                        .foregroundStyle(c.warning)
                        .accessibilityLabel("Locked encrypted item")
                } else if let resolvedImage {
                    Image(uiImage: resolvedImage)
                        .resizable()
                        .scaledToFill()
                } else if loaded {
                    Image(systemName: item.isVideo ? "video.fill" : "photo")
                        .font(.piks(20))
                        .foregroundStyle(c.subtle)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: "\(item.id)_\(vaultUnlocked)_\(shareKeyVersion)") {
                if item.isEncrypted && !vaultUnlocked {
                    uiImage = nil
                    loaded = true
                    return
                }
                if let cached = prefetcher.cachedThumbnail(mediaId: item.id, isEncrypted: item.isEncrypted) {
                    if uiImage !== cached { uiImage = cached }
                    loaded = true
                    return
                }
                loaded = false
                let fetched = await prefetcher.loadThumbnail(for: item, maxPixelSize: maxPixelSize)
                guard !Task.isCancelled else { return }
                uiImage = fetched
                loaded = true
            }
    }
}

public struct PiksAlbumCoverView: View {
    @Environment(\.piksColors) private var c
    let coverMediaId: String
    let isEncrypted: Bool
    let prefetcher: MediaPrefetcher
    let vaultUnlocked: Bool
    var shareKeyVersion: Int64 = 0
    var maxPixelSize: Int = 420

    @State private var uiImage: UIImage?
    @State private var loaded = false

    public var body: some View {
        let isLocked = isEncrypted && !vaultUnlocked
        let resolvedImage: UIImage? = isLocked
            ? nil
            : (uiImage ?? prefetcher.cachedThumbnail(mediaId: coverMediaId, isEncrypted: isEncrypted))

        Color.clear
            .background(isLocked ? c.surfaceRaised : c.surfaceSubtle)
            .overlay {
                if isLocked {
                    Image(systemName: "lock")
                        .font(.piks(24, weight: .medium))
                        .foregroundStyle(c.warning)
                        .accessibilityLabel("Locked encrypted album cover")
                } else if let resolvedImage {
                    Image(uiImage: resolvedImage)
                        .resizable()
                        .scaledToFill()
                } else if loaded {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.piks(24))
                        .foregroundStyle(c.subtle)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: "\(coverMediaId)_\(vaultUnlocked)_\(shareKeyVersion)") {
                if isEncrypted && !vaultUnlocked {
                    uiImage = nil
                    loaded = true
                    return
                }
                if let cached = prefetcher.cachedThumbnail(mediaId: coverMediaId, isEncrypted: isEncrypted) {
                    if uiImage !== cached { uiImage = cached }
                    loaded = true
                    return
                }
                loaded = false
                let fetched = await prefetcher.loadAlbumCover(
                    coverMediaId: coverMediaId,
                    isEncrypted: isEncrypted,
                    maxPixelSize: maxPixelSize
                )
                guard !Task.isCancelled else { return }
                uiImage = fetched
                loaded = true
            }
    }
}

public struct ShimmerBlock: View {
    @Environment(\.piksColors) private var c
    @State private var phase: CGFloat = -1

    public var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [c.surfaceSubtle, c.surfaceRaised.opacity(0.9), c.surfaceSubtle],
                    startPoint: UnitPoint(x: phase, y: 0),
                    endPoint: UnitPoint(x: phase + 1, y: 1)
                )
            )
            .onAppear {
                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                    phase = 1.5
                }
            }
    }
}

// MARK: - Global 5-Second Undo Countdown Toast Banner

public struct ToastBannerState: Equatable, Identifiable {
    public let id: Int64
    public let message: String
    public let undoLabel: String?
    public let durationMs: Int64
    public let expiresAtMs: Int64
    public let onUndo: (() -> Void)?

    public static func == (lhs: ToastBannerState, rhs: ToastBannerState) -> Bool {
        lhs.id == rhs.id && lhs.message == rhs.message && lhs.expiresAtMs == rhs.expiresAtMs
    }
}

public struct PiksToastBanner: View {
    @Environment(\.piksColors) private var c
    let toast: ToastBannerState
    let onDismiss: () -> Void

    @State private var remainingSec: Int = 5

    private var hasUndo: Bool {
        toast.undoLabel != nil && toast.onUndo != nil
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(toast.message)
                    .font(.piks(13.5, weight: .medium))
                    .foregroundStyle(c.ink)
                    .lineLimit(2)
                Spacer(minLength: 4)
                if let undoLabel = toast.undoLabel, let onUndo = toast.onUndo {
                    Button {
                        PiksHaptics.tap()
                        onDismiss()
                        onUndo()
                    } label: {
                        Text("\(undoLabel) (\(max(1, remainingSec))s)")
                            .font(.piks(12.5, weight: .bold))
                            .foregroundStyle(c.accentInk)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(c.accentSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(c.accent.opacity(0.35), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    PiksHaptics.tap()
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.piks(13, weight: .semibold))
                        .foregroundStyle(c.subtle)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .padding(.vertical, 10)

            // Smooth 60-120fps GPU-driven linear countdown bar
            if hasUndo {
                TimelineView(.animation) { timeline in
                    let nowMs = timeline.date.timeIntervalSince1970 * 1000.0
                    let remMs = max(0.0, Double(toast.expiresAtMs) - nowMs)
                    let frac = min(1.0, max(0.0, remMs / Double(max(1, toast.durationMs))))
                    ZStack(alignment: .leading) {
                        Rectangle().fill(c.surfaceSubtle)
                        Rectangle()
                            .fill(c.accent)
                            .scaleEffect(x: CGFloat(frac), y: 1.0, anchor: .leading)
                    }
                    .frame(height: 3)
                }
            }
        }
        .background(c.surfaceRaised)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(c.borderStrong, lineWidth: 1))
        .shadow(color: .black.opacity(0.24), radius: 10, y: 4)
        .padding(.horizontal, 14)
        .task(id: toast.id) {
            while !Task.isCancelled {
                let now = Int64(Date().timeIntervalSince1970 * 1000)
                let rem = max(0, toast.expiresAtMs - now)
                let nextSec = max(1, Int(ceil(Double(rem) / 1000.0)))
                if remainingSec != nextSec { remainingSec = nextSec }
                if rem <= 0 {
                    onDismiss()
                    break
                }
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
    }
}

// MARK: - Smart Tag Editor (PiksTagEditorSection + TagEditorSheet, matches Android TagEditorComponents.kt 1:1)

public enum PiksTagContextSuggestions {
    public static let starterTags: [String] = [
        "family",
        "travel",
        "friends",
        "food",
        "nature",
        "pets",
        "work",
        "receipts",
        "memories",
        "favorites",
    ]

    public static func forItem(
        _ item: MediaItem,
        decryptedMeta: EncryptedMediaMetadata? = nil,
        placeName: String? = nil
    ) -> [String] {
        var out: [String] = []
        let exif = item.isEncrypted ? decryptedMeta?.exif : item.exif

        if let rawPlace = placeName ?? item.placeName {
            let primary = rawPlace.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
            if primary.count >= 2 && primary.count <= 28 {
                out.append(primary)
            }
        }

        let year = String(item.takenAt.prefix(4))
        if year.count == 4 && year.allSatisfy(\.isNumber) {
            out.append(year)
        }

        if let model = exif?.cameraModel?.trimmingCharacters(in: .whitespacesAndNewlines),
           model.count >= 2 && model.count <= 32 {
            out.append(model)
        }

        if item.isVideo {
            out.append("video")
        }

        return out
    }
}

/// Shared smart tagging UI with live filtering, recently used tags, 10 starter tags, and context-aware suggestions.
public struct PiksTagEditorSection: View {
    @Environment(\.piksColors) private var c

    public let currentTags: [String]
    public let recentTags: [String]
    public let libraryTags: [String]
    public var contextSuggestions: [String] = []
    public var placeholder: String = "Add a tag (e.g. travel)"
    public let onAddTag: (String) -> Void
    public var onRemoveTag: ((String) -> Void)? = nil

    @State private var inputText: String = ""

    public init(
        currentTags: [String],
        recentTags: [String],
        libraryTags: [String],
        contextSuggestions: [String] = [],
        placeholder: String = "Add a tag (e.g. travel)",
        onAddTag: @escaping (String) -> Void,
        onRemoveTag: ((String) -> Void)? = nil
    ) {
        self.currentTags = currentTags
        self.recentTags = recentTags
        self.libraryTags = libraryTags
        self.contextSuggestions = contextSuggestions
        self.placeholder = placeholder
        self.onAddTag = onAddTag
        self.onRemoveTag = onRemoveTag
    }

    private var query: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var currentLower: Set<String> {
        Set(currentTags.map { $0.lowercased() })
    }

    private var filteredRecent: [String] {
        recentTags
            .filter { !currentLower.contains($0.lowercased()) }
            .filter { query.isEmpty || $0.lowercased().contains(query) }
            .prefix(8)
            .map { $0 }
    }

    private var filteredSuggestions: [String] {
        let recentLower = Set(filteredRecent.map { $0.lowercased() })
        var seen = Set<String>()
        var merged: [String] = []

        func appendCandidate(_ raw: String, minLen: Int = 1, maxLen: Int = 32) {
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard clean.count >= minLen && clean.count <= maxLen else { return }
            let key = clean.lowercased()
            guard !seen.contains(key) else { return }
            seen.insert(key)
            merged.append(clean)
        }

        for tag in contextSuggestions { appendCandidate(tag, minLen: 2, maxLen: 32) }
        for tag in libraryTags { appendCandidate(tag, minLen: 1, maxLen: 32) }
        for tag in PiksTagContextSuggestions.starterTags { appendCandidate(tag, minLen: 1, maxLen: 32) }

        return merged
            .filter { !currentLower.contains($0.lowercased()) && !recentLower.contains($0.lowercased()) }
            .filter { query.isEmpty || $0.lowercased().contains(query) }
            .prefix(10)
            .map { $0 }
    }

    private func submitInput() {
        let clean = inputText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !currentLower.contains(clean.lowercased()) else { return }
        PiksHaptics.tap()
        onAddTag(clean)
        inputText = ""
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !currentTags.isEmpty {
                FlowChipsView(items: currentTags) { tag in
                    HStack(spacing: 4) {
                        Text("#\(tag)")
                            .font(.piks(12.5, weight: .semibold))
                        if let onRemoveTag {
                            Button {
                                PiksHaptics.tap()
                                onRemoveTag(tag)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.piks(10.5, weight: .bold))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(tag)")
                        }
                    }
                    .foregroundStyle(c.accentInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(c.accentSoft)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(c.accent.opacity(0.28), lineWidth: 1))
                }
            }

            HStack(spacing: 8) {
                PiksTextField(placeholder, text: $inputText, leadingIcon: "tag")
                    .onSubmit { submitInput() }
                let canAdd = !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button {
                    submitInput()
                } label: {
                    Image(systemName: "plus")
                        .font(.piks(16, weight: .bold))
                        .foregroundStyle(canAdd ? .white : c.subtle)
                        .frame(width: 42, height: 42)
                        .background(canAdd ? c.accent : c.surfaceSubtle)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(!canAdd)
                .accessibilityLabel("Add tag")
            }

            if !filteredRecent.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.piks(12, weight: .semibold))
                            .foregroundStyle(c.muted)
                        Text("Recently used")
                            .font(.piks(11.5, weight: .semibold))
                            .foregroundStyle(c.muted)
                    }
                    FlowChipsView(items: filteredRecent) { tag in
                        suggestionPill(label: tag, highlighted: true)
                    }
                }
            }

            if !filteredSuggestions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Image(systemName: "tag")
                            .font(.piks(12, weight: .semibold))
                            .foregroundStyle(c.muted)
                        Text("Suggested")
                            .font(.piks(11.5, weight: .semibold))
                            .foregroundStyle(c.muted)
                    }
                    FlowChipsView(items: filteredSuggestions) { tag in
                        suggestionPill(label: tag, highlighted: false)
                    }
                }
            }
        }
    }

    private func suggestionPill(label: String, highlighted: Bool) -> some View {
        Button {
            PiksHaptics.tap()
            onAddTag(label)
            inputText = ""
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.piks(10.5, weight: .bold))
                    .foregroundStyle(highlighted ? c.accent : c.muted)
                Text(label)
                    .font(.piks(12, weight: .medium))
                    .foregroundStyle(highlighted ? c.accentInk : c.ink)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(highlighted ? c.accentSoft : c.surfaceSubtle)
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(highlighted ? c.accent.opacity(0.28) : c.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

public struct TagEditorSheet: View {
    @Environment(\.piksColors) private var c
    @Environment(\.dismiss) private var dismiss

    let title: String
    let initialTags: [String]
    let recentTags: [String]
    let suggestedTags: [String]
    let contextSuggestions: [String]
    let onSave: ([String]) -> Void

    @State private var tags: [String] = []

    public init(
        title: String,
        initialTags: [String],
        recentTags: [String],
        suggestedTags: [String],
        contextSuggestions: [String] = [],
        onSave: @escaping ([String]) -> Void
    ) {
        self.title = title
        self.initialTags = initialTags
        self.recentTags = recentTags
        self.suggestedTags = suggestedTags
        self.contextSuggestions = contextSuggestions
        self.onSave = onSave
        self._tags = State(initialValue: initialTags)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                PiksTagEditorSection(
                    currentTags: tags,
                    recentTags: recentTags,
                    libraryTags: suggestedTags,
                    contextSuggestions: contextSuggestions,
                    onAddTag: { tag in
                        if !tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
                            tags.append(tag)
                        }
                    },
                    onRemoveTag: { tag in
                        tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
                    }
                )
                .padding(16)
            }
            .background(c.canvas)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(tags)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

public struct FlowChipsView<Item: Hashable, Content: View>: View {
    let items: [Item]
    let content: (Item) -> Content

    public init(items: [Item], @ViewBuilder content: @escaping (Item) -> Content) {
        self.items = items
        self.content = content
    }

    public var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                content(item)
            }
        }
    }
}

public struct FlowLayout: Layout {
    public var spacing: CGFloat = 8

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0
        for sv in subviews {
            let sz = sv.sizeThatFits(.unspecified)
            if x > 0 && x + sz.width > maxW {
                x = 0
                y += rowH + spacing
                rowH = 0
            }
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
        return CGSize(width: maxW.isFinite ? maxW : x, height: y + rowH)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowH: CGFloat = 0
        for sv in subviews {
            let sz = sv.sizeThatFits(.unspecified)
            if x > bounds.minX && x + sz.width > bounds.maxX {
                x = bounds.minX
                y += rowH + spacing
                rowH = 0
            }
            sv.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
    }
}

// MARK: - Native UIActivityViewController Share Presenter

/// Presents `UIActivityViewController` directly on the topmost active `UIViewController`
/// instead of wrapping it inside a SwiftUI `.sheet`, which can silently fail to present or
/// leave SwiftUI's root modal state stuck and block subsequent sheets (such as Tagging).
@MainActor
public enum PiksSharePresenter {
    public static func present(items: [Any], onComplete: (() -> Void)? = nil) {
        guard !items.isEmpty else {
            onComplete?()
            return
        }
        guard let topVC = topViewController() else {
            onComplete?()
            return
        }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, _, _, _ in
            DispatchQueue.main.async {
                onComplete?()
            }
        }
        if let pop = vc.popoverPresentationController {
            pop.sourceView = topVC.view
            pop.sourceRect = CGRect(
                x: topVC.view.bounds.midX,
                y: topVC.view.bounds.midY,
                width: 1,
                height: 1
            )
            pop.permittedArrowDirections = []
        }
        topVC.present(vc, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .sorted { a, _ in a.activationState == .foregroundActive }
        let window = scenes
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
            ?? scenes.first?.windows.first
        guard var current = window?.rootViewController else { return nil }
        while let next = current.presentedViewController, !next.isBeingDismissed {
            current = next
        }
        return current
    }
}
