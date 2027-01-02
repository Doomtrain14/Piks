import PiksCore
import SwiftUI
import UIKit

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

    fileprivate var secondsLeft: Double {
        max(0, Double(expiresAtMs) / 1000 - Date().timeIntervalSince1970)
    }
}

/// The toast to show, and the open pages and sheets that can show it. The one opened last is in front, so it does.
@Observable
@MainActor
public final class PiksToasts {
    private(set) var current: ToastBannerState?
    private var pages: [ToastPage] = []
    @ObservationIgnored private var expiry: Task<Void, Never>?

    func show(_ toast: ToastBannerState) {
        current = toast
        UIAccessibility.post(notification: .announcement, argument: toast.message)
        expiry?.cancel()
        expiry = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(0, toast.durationMs)) * 1_000_000)
            guard !Task.isCancelled else { return }
            self?.dismiss(toast.id)
        }
    }

    func dismiss(_ id: Int64) {
        if current?.id == id { current = nil }
    }

    fileprivate func isInFront(_ page: ToastPage) -> Bool {
        pages.last === page
    }

    fileprivate func opened(_ page: ToastPage) {
        if !pages.contains(where: { $0 === page }) { pages.append(page) }
    }

    fileprivate func closed(_ page: ToastPage) {
        pages.removeAll { $0 === page }
    }
}

/// One page or sheet, and where the controls are that its toasts must not cover, in window coordinates.
@Observable
@MainActor
private final class ToastPage {
    /// Bars can come and go while a toast is showing, and it makes room for them.
    private(set) var bars: [UUID: CGRect] = [:]
    @ObservationIgnored private var buttons: [UUID: CGRect] = [:]
    @ObservationIgnored private var placed: (toast: Int64, buttons: [CGRect]) = (-1, [])

    func place(_ control: UUID, at frame: CGRect, isBar: Bool) {
        guard !frame.isEmpty else { return remove(control) }
        if isBar { bars[control] = frame } else { buttons[control] = frame }
    }

    func remove(_ control: UUID) {
        if bars[control] != nil { bars[control] = nil }
        buttons[control] = nil
    }

    /// Where the buttons were when this toast appeared. It shouldn't hop around while they scroll past it.
    func buttons(whenShowing toast: Int64) -> [CGRect] {
        if placed.toast != toast { placed = (toast, Array(buttons.values)) }
        return placed.buttons
    }
}

private struct PiksToastsKey: EnvironmentKey {
    static let defaultValue: PiksToasts? = nil
}

private struct ToastPageKey: EnvironmentKey {
    static let defaultValue: ToastPage? = nil
}

extension EnvironmentValues {
    var piksToasts: PiksToasts? {
        get { self[PiksToastsKey.self] }
        set { self[PiksToastsKey.self] = newValue }
    }

    fileprivate var toastPage: ToastPage? {
        get { self[ToastPageKey.self] }
        set { self[ToastPageKey.self] = newValue }
    }
}

extension View {
    /// A page that shows toasts itself while it's in front, clear of its bars and buttons. Pages that are forms or have their
    /// buttons at the bottom show them at the top.
    func piksToastPage(atTop: Bool = false) -> some View {
        modifier(ToastPageModifier(atTop: atTop))
    }

    /// A sheet that shows its own toasts and the Vault prompt, because those of the page behind it would be hidden.
    func piksSheet<SheetContent: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> SheetContent
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) { content().modifier(ToastPageModifier(isSheet: true)) }
    }

    func piksSheet<Item: Identifiable, SheetContent: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> SheetContent
    ) -> some View {
        sheet(item: item, onDismiss: onDismiss) { content($0).modifier(ToastPageModifier(isSheet: true)) }
    }

    /// For a bar with controls at the edge of a page, such as its header. Toasts stay clear of it, also when it comes or goes.
    func toastsStayClear() -> some View {
        modifier(ToastControlModifier(isBar: true))
    }

    /// For important controls in the content. Toasts appear where they don't cover them.
    func toastsAvoid() -> some View {
        modifier(ToastControlModifier(isBar: false))
    }
}

private struct ToastControlModifier: ViewModifier {
    @Environment(\.toastPage) private var page
    @State private var id = UUID()
    let isBar: Bool

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                page?.place(id, at: frame, isBar: isBar)
            }
            .onDisappear { page?.remove(id) }
    }
}

private struct ToastPageModifier: ViewModifier {
    @Environment(\.piksToasts) private var toasts
    @Environment(PiksViewModel.self) private var vm: PiksViewModel?
    @State private var page = ToastPage()
    var atTop = false
    var isSheet = false

    func body(content: Content) -> some View {
        content
            .environment(\.toastPage, page)
            .overlay {
                if let toasts, toasts.isInFront(page) {
                    ToastLayer(toasts: toasts, page: page, atTop: atTop)
                    if isSheet, let vm, vm.showVaultUnlockOverlay {
                        VaultUnlockSheet(vm: vm)
                            .transition(.opacity)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.18), value: vm?.showVaultUnlockOverlay)
            .onAppear { toasts?.opened(page) }
            .onDisappear { toasts?.closed(page) }
    }
}

private struct ToastLayer: View {
    let toasts: PiksToasts
    let page: ToastPage
    let atTop: Bool
    @State private var height: CGFloat = 62

    var body: some View {
        // Leaves out the system bars, the tab bar and the keyboard
        GeometryReader { proxy in
            ZStack(alignment: atTop ? .topTrailing : .bottom) {
                Color.clear.allowsHitTesting(false)
                if let toast = toasts.current {
                    let distance = PiksToastPlacement.distance(
                        free: proxy.frame(in: .global),
                        bars: Array(page.bars.values),
                        buttons: page.buttons(whenShowing: toast.id),
                        height: height,
                        atTop: atTop
                    )
                    PiksToastBanner(toast: toast, atTop: atTop) { toasts.dismiss(toast.id) }
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.size.height
                        } action: { newHeight in
                            height = newHeight
                        }
                        .offset(y: atTop ? distance : -distance)
                        .animation(.spring(response: 0.34, dampingFraction: 0.9), value: distance)
                        .id(toast.id)
                        .transition(.offset(y: atTop ? -28 : 28).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: toasts.current?.id)
        }
    }
}

/// A message with an optional Undo button that counts down. Swiping it towards its edge dismisses it.
private struct PiksToastBanner: View {
    @Environment(\.piksColors) private var c
    let toast: ToastBannerState
    let atTop: Bool
    let onDismiss: () -> Void

    @State private var secondsLeft = 5
    @State private var swipe: CGFloat = 0

    private var hasUndo: Bool {
        toast.undoLabel != nil && toast.onUndo != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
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
                        Text("\(undoLabel) (\(secondsLeft)s)")
                            .font(.piks(12.5, weight: .bold))
                            .foregroundStyle(c.accentInk)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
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
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .padding(.vertical, 5)

            if hasUndo {
                TimelineView(.animation) { _ in
                    let left = min(1, toast.secondsLeft * 1000 / Double(max(1, toast.durationMs)))
                    ZStack(alignment: .leading) {
                        Rectangle().fill(c.surfaceSubtle)
                        Rectangle()
                            .fill(c.accent)
                            .scaleEffect(x: left, y: 1, anchor: .leading)
                    }
                    .frame(height: 3)
                }
            }
        }
        .background(c.surfaceRaised)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(c.borderStrong, lineWidth: 1))
        .shadow(color: .black.opacity(0.24), radius: 10, y: 4)
        .offset(y: swipe)
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    swipe = atTop ? min(0, value.translation.height) : max(0, value.translation.height)
                }
                .onEnded { value in
                    let towardsEdge = atTop ? -value.predictedEndTranslation.height : value.predictedEndTranslation.height
                    if towardsEdge > 40 {
                        onDismiss()
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { swipe = 0 }
                    }
                }
        )
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: 440)
        .task {
            while hasUndo && !Task.isCancelled {
                secondsLeft = max(1, Int(toast.secondsLeft.rounded(.up)))
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
    }
}
