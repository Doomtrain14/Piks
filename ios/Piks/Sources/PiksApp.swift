import SwiftUI
import UIKit
import PiksCore

final class PiksAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        if identifier == BackgroundURLSessionUploader.sessionIdentifier {
            BackgroundURLSessionUploader.shared.setSystemCompletionHandler(completionHandler)
        } else {
            completionHandler()
        }
    }
}

@main
struct PiksApp: App {
    @UIApplicationDelegateAdaptor(PiksAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var container: AppContainer
    @State private var viewModel: PiksViewModel

    init() {
        BackgroundURLSessionUploader.shared.warmUp()
        PiksNotificationManager.shared.registerDelegate()
        let c = AppContainer()
        c.backupCoordinator.registerBackgroundTasks()
        let vm = PiksViewModel(container: c)
        PiksNotificationManager.shared.onOpenAlbumChat = { [weak vm] albumId in
            vm?.openAlbumChatById(albumId)
        }
        PiksNotificationManager.shared.onOpenAlbumInvitations = { [weak vm] in
            vm?.openAlbumInvitations()
        }
        PiksNotificationManager.shared.onOpenAlbum = { [weak vm] albumId in
            vm?.openAlbumById(albumId)
        }
        _container = State(initialValue: c)
        _viewModel = State(initialValue: vm)
    }

    var body: some Scene {
        WindowGroup {
            PiksRootView(vm: viewModel)
                .task {
                    await viewModel.boot()
                }
                .onOpenURL { url in
                    viewModel.handleIncomingURL(url)
                }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        viewModel.onAppForegrounded()
                    case .background:
                        viewModel.onAppBackgrounded()
                    default:
                        break
                    }
                }
        }
    }
}

private struct PiksRootView: View {
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Bindable var vm: PiksViewModel
    @State private var minSplashDone = false

    /// Mirrors PiksAppShell's iPad sidebar layout, where the chat lives in the detail pane.
    private var usesIPadSidebar: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular
            && vm.user != nil && !vm.showInitialSetupWizard
    }

    /// The device's own appearance. Right after switching back to System, the environment still reports
    /// the theme that was forced until then, so ask the window scene first.
    private var deviceIsDark: Bool {
        let environmentIsDark = systemScheme == .dark // Read every time so device changes update this view
        let sceneStyle = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.traitCollection.userInterfaceStyle
        guard let sceneStyle, sceneStyle != .unspecified else { return environmentIsDark }
        return sceneStyle == .dark
    }

    private var effectiveDark: Bool {
        switch vm.settings.themeMode {
        case .system: return deviceIsDark
        case .light: return false
        case .dark: return true
        }
    }

    private var preferredScheme: ColorScheme? {
        switch vm.settings.themeMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    private var colorTokens: PiksColorTokens {
        PiksColorTokens.resolved(isDark: effectiveDark, accentHex: vm.settings.accentColorHex)
    }

    var body: some View {
        ZStack {
            if vm.booting || !minSplashDone {
                bootView
                    .transition(.opacity)
            } else if vm.user == nil {
                AuthScreen(vm: vm)
                    .piksToastPage(atTop: true)
                    .transition(.opacity)
            } else if vm.user?.needsUsername == true {
                ChooseUsernameScreen(vm: vm)
                    .piksToastPage(atTop: true)
                    .transition(.opacity)
            } else if vm.showInitialSetupWizard {
                InitialSetupWizardScreen(vm: vm)
                    .piksToastPage(atTop: true)
                    .transition(.opacity)
            } else {
                PiksAppShell(vm: vm)
            }

            // Full-screen Lightbox overlay with Android-matching scale 0.94 -> 1.0 + fade enter/exit
            if let lbIndex = vm.lightboxIndex {
                let sourceItems = vm.customLightboxItems ?? vm.displayedItems
                if !sourceItems.isEmpty {
                    LightboxScreen(vm: vm, items: sourceItems, initialIndex: lbIndex)
                        .piksToastPage()
                        .transition(
                            .asymmetric(
                                insertion: .scale(scale: 0.94).combined(with: .opacity),
                                removal: .scale(scale: 0.95).combined(with: .opacity)
                            )
                        )
                        .zIndex(50)
                }
            }

            // Full-screen shared album conversation, pushed in from the right above Lightbox
            // (on iPad with the sidebar, PiksAppShell shows it in the detail pane instead)
            if let chat = vm.chatTarget, vm.user != nil, !usesIPadSidebar {
                // The chat slides itself in and out (see AlbumChatSheet) so its messages move with the page
                AlbumChatSheet(vm: vm, album: chat.album, initialMedia: chat.media)
                    .id(chat.id)
                    .piksToastPage(atTop: true)
                    .transition(.identity)
                    .zIndex(60)
            }

            // Delete Account, above everything that belongs to the account and below the Vault and App Lock
            if let deletion = vm.accountDeletion.state, let user = vm.user {
                DeleteAccountScreen(vm: vm, state: deletion, username: user.username)
                    .piksToastPage(atTop: true)
                    .transition(.move(edge: .trailing))
                    .zIndex(70)
            }

            // Vault Unlock centered modal overlay (above Gallery, Drawer, and Lightbox)
            if vm.showVaultUnlockOverlay {
                VaultUnlockSheet(vm: vm)
                    .transition(.opacity)
                    .zIndex(90)
            }
        }
        .background {
            AppLockWindow(
                isShown: !vm.booting && minSplashDone && vm.isAppLocked && vm.user != nil,
                style: effectiveDark ? .dark : .light
            ) {
                AppLockScreen(vm: vm)
                    .tint(colorTokens.accent)
                    .environment(\.piksColors, colorTokens)
            }
        }
        .preferredColorScheme(preferredScheme)
        .tint(colorTokens.accent)
        .animation(.easeInOut(duration: 0.25), value: vm.booting || !minSplashDone)
        .animation(.easeInOut(duration: 0.2), value: vm.lightboxIndex != nil)
        .animation(.easeInOut(duration: 0.25), value: vm.accountDeletion.state != nil)
        .animation(.easeInOut(duration: 0.18), value: vm.showVaultUnlockOverlay)
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-PIKS_SCREENSHOT_DEMO") {
                minSplashDone = true
                return
            }
            #endif
            // Give the logo a full clean moment to draw itself (matching Android)
            try? await Task.sleep(nanoseconds: 1_550_000_000)
            minSplashDone = true
        }
        #if DEBUG
        .piksSheet(isPresented: $vm.debugShowCloudPlansSheet) {
            PiksCloudPlansSheet(vm: vm, isPresented: $vm.debugShowCloudPlansSheet)
                .environment(\.piksColors, colorTokens)
                .preferredColorScheme(preferredScheme)
        }
        #endif
        .piksSheet(item: $vm.activeSheet, onDismiss: { vm.flushPendingSheetAfterDismiss() }) { sheet in
            let isDarkStudioSheet: Bool = {
                if case .photoEditor = sheet { return true }
                return false
            }()
            Group {
                switch sheet {
                case .upload:
                    UploadQueueSheet(vm: vm)
                case .vaultSetup:
                    VaultSetupSheet(vm: vm)
                case .vaultUnlock:
                    VaultUnlockSheet(vm: vm)
                case .rotatePassphrase:
                    VaultRotatePassphraseSheet(vm: vm)
                case .passwordConfirm(let req):
                    PasswordConfirmSheet(vm: vm, request: req)
                case .photoEditor(let media):
                    PhotoEditorScreen(vm: vm, item: media)
                case .shareAlbum(let album):
                    ShareAlbumSheet(vm: vm, album: album)
                case .albumPicker(let ids):
                    AlbumPickerSheet(vm: vm, mediaIds: ids)
                }
            }
            .environment(\.piksColors, colorTokens)
            .preferredColorScheme(isDarkStudioSheet ? .dark : preferredScheme)
        }
        // After the sheet, so that it gets these as well
        .environment(\.piksColors, colorTokens)
        .environment(\.piksToasts, vm.toasts)
        .environment(vm)
    }

    /// Exact 1:1 Android splash screen: self-drawing logo + "piks." + "Private. Fast. Simple." (no spinner)
    private var bootView: some View {
        VStack(spacing: 0) {
            AnimatedPiksLogo(size: 84, continuousPulse: true)
            Spacer().frame(height: 20)
            Text("piks.")
                .font(.piks(36, weight: .bold))
                .tracking(-0.8)
                .foregroundStyle(colorTokens.ink)
            Spacer().frame(height: 6)
            Text("Private. Fast. Simple.")
                .font(.piks(13.5, weight: .medium))
                .tracking(0.4)
                .foregroundStyle(colorTokens.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                .font(.piks(12, weight: .medium))
                .foregroundStyle(colorTokens.subtle)
                .padding(.bottom, 24)
        }
        .background(colorTokens.canvas.ignoresSafeArea())
    }
}

