import SwiftUI
import UIKit
import PiksCore

/// Full zero-knowledge Album Sharing sheet matching Android's ShareAlbumSheet 1:1:
/// - Invite other Piks users by exact @username (Can upload, Allow download, Include encrypted)
/// - Pending invitations management (toggle permissions or cancel)
/// - E2EE X25519 Album Share Key (ASK) wrapping, Sync Keys & Rotate Share Key
/// - Public Share Links with label, password, expiry, download toggle & guaranteed `#k=` URL-fragment key
public struct ShareAlbumSheet: View {
    @Environment(\.piksColors) private var c
    @Environment(\.dismiss) private var dismiss
    @Bindable var vm: PiksViewModel
    let album: AlbumSummary

    private enum ShareTab: String, CaseIterable {
        case people = "People"
        case links = "Public Links"
    }

    @State private var activeTab: ShareTab = .people
    @State private var details: AlbumShareDetails? = nil
    @State private var loading = true
    @State private var busy = false
    @State private var inviteUsername = ""
    @State private var inviteError: String? = nil

    // New recipient permissions
    @State private var newCanUpload = false
    @State private var newAllowDownload = true
    @State private var newIncludeEncrypted = true

    // Public link creation
    @State private var linkLabel = ""
    @State private var linkPassword = ""
    @State private var linkExpiryKey: String = "never" // "never" | "24h" | "7d" | "30d"
    @State private var linkAllowDownload = true
    @State private var linkIncludeEncrypted = true
    @State private var latestCreatedUrl: String? = nil
    @State private var showRotateKeyConfirm = false
    @State private var linkPendingRevoke: AlbumPublicLink? = nil
    @State private var recipientPendingRemove: AlbumShareRecipient? = nil
    @State private var invitationPendingCancel: PendingAlbumInvitation? = nil
    @State private var e2eeInfoExpanded = false
    @State private var didAutoSync = false

    private var encryptionRequired: Bool {
        vm.user?.requireEncryption ?? true
    }

    private var latestAlbum: AlbumSummary {
        vm.albums.first(where: { $0.id == album.id })
            ?? vm.sharedAlbums.first(where: { $0.id == album.id })
            ?? album
    }

    public var body: some View {
        NavigationStack {
            Form {
                if loading {
                    Section {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }
                } else if let details {
                    if details.encryptedItemCount > 0 {
                        Section("Zero-Knowledge Keys (v\(details.askVersion))") {
                            encryptedKeySectionContent(details)
                        }
                    }

                    Section {
                        Picker("Share Mode", selection: $activeTab) {
                            Text("People (\(details.recipients.count + (details.pendingInvitations?.count ?? 0)))").tag(ShareTab.people)
                            Text("Public Links (\(details.publicLinks.count))").tag(ShareTab.links)
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    }

                    if activeTab == .people {
                        Section {
                            TextField("Enter exact @username", text: $inviteUsername)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .onChange(of: inviteUsername) { _, _ in
                                    if inviteError != nil { inviteError = nil }
                                }
                            if let inviteError, !inviteError.isEmpty {
                                Text(inviteError)
                                    .font(.piks(12, weight: .medium))
                                    .foregroundStyle(c.danger)
                            }
                            Toggle("Can upload", isOn: $newCanUpload).tint(c.accent)
                            Toggle("Allow download", isOn: $newAllowDownload).tint(c.accent)
                            if encryptionRequired {
                                HStack {
                                    Label("Include encrypted items", systemImage: "lock.shield.fill")
                                        .font(.piks(14, weight: .medium))
                                        .foregroundStyle(c.ink)
                                    Spacer()
                                    Text("Included")
                                        .font(.piks(12.5, weight: .semibold))
                                        .foregroundStyle(c.success)
                                }
                            } else {
                                Toggle("Include encrypted items", isOn: $newIncludeEncrypted)
                                    .tint(c.accent)
                                    .disabled(!vm.vault.isUnlocked())
                            }

                            Button {
                                PiksHaptics.tap()
                                Task { await sendInvite() }
                            } label: {
                                HStack {
                                    Spacer()
                                    if busy {
                                        ProgressView().scaleEffect(0.85)
                                    } else {
                                        Label("Send Invitation", systemImage: "paperplane.fill")
                                            .font(.piks(14, weight: .semibold))
                                    }
                                    Spacer()
                                }
                            }
                            .disabled(busy || PiksAlbumSharing.cleanUsername(inviteUsername).isEmpty)
                            .toastsAvoid()
                        } header: {
                            Text("Invite by Username")
                        } footer: {
                            if let me = vm.user, !me.username.isEmpty {
                                HStack(spacing: 6) {
                                    Text("Your username is @\(me.username).")
                                    Button("Copy") {
                                        PiksHaptics.tap()
                                        UIPasteboard.general.string = "@\(me.username)"
                                        vm.showToast("Copied @\(me.username)")
                                    }
                                    .font(.piks(.caption, weight: .semibold))
                                }
                            }
                        }

                        let pendingInvitations = details.pendingInvitations ?? []
                        if !pendingInvitations.isEmpty {
                            Section("Pending Invitations (\(pendingInvitations.count))") {
                                ForEach(pendingInvitations) { inv in
                                    pendingInvitationRow(inv, hasEncryptedItems: details.encryptedItemCount > 0)
                                }
                            }
                        }

                        if !details.recipients.isEmpty {
                            Section("Shared With (\(details.recipients.count))") {
                                ForEach(details.recipients) { r in
                                    recipientRow(r, hasEncryptedItems: details.encryptedItemCount > 0)
                                }
                            }
                        }
                    } else {
                        Section {
                            TextField("Label (optional)", text: $linkLabel)
                                .textInputAutocapitalization(.words)
                            SecureField("Password protection (optional)", text: $linkPassword)
                            Picker("Expires", selection: $linkExpiryKey) {
                                Text("Never").tag("never")
                                Text("24 hours").tag("24h")
                                Text("7 days").tag("7d")
                                Text("30 days").tag("30d")
                            }
                            Toggle("Allow download", isOn: $linkAllowDownload).tint(c.accent)
                            if encryptionRequired {
                                HStack {
                                    Label("Include encrypted items (#k=…)", systemImage: "lock.shield.fill")
                                        .font(.piks(14, weight: .medium))
                                        .foregroundStyle(c.ink)
                                    Spacer()
                                    Text("Included")
                                        .font(.piks(12.5, weight: .semibold))
                                        .foregroundStyle(c.success)
                                }
                            } else {
                                Toggle("Include encrypted items (#k=…)", isOn: $linkIncludeEncrypted)
                                    .tint(c.accent)
                                    .disabled(!vm.vault.isUnlocked())
                            }

                            Button {
                                PiksHaptics.tap()
                                Task { await createPublicLink() }
                            } label: {
                                HStack {
                                    Spacer()
                                    if busy {
                                        ProgressView().scaleEffect(0.85)
                                    } else {
                                        Label("Create & Copy Public Link", systemImage: "link.badge.plus")
                                            .font(.piks(14, weight: .semibold))
                                    }
                                    Spacer()
                                }
                            }
                            .disabled(busy)
                            .toastsAvoid()
                        } header: {
                            HStack {
                                Text("Create Public Link")
                                Spacer()
                                Button(e2eeInfoExpanded ? "Hide E2EE Info" : "How E2EE Works") {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        e2eeInfoExpanded.toggle()
                                    }
                                }
                                .font(.caption)
                                .textCase(nil)
                            }
                        } footer: {
                            if e2eeInfoExpanded {
                                Text("Anyone with the link can view this album. For encrypted albums, Piks embeds the zero-knowledge Album Share Key in the URL fragment (#k=...) which browsers never send to the server.")
                            }
                        }

                        if let createdUrl = latestCreatedUrl {
                            Section("Latest Link") {
                                HStack(spacing: 10) {
                                    Text(createdUrl)
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(c.accent)
                                        .lineLimit(2)
                                    Spacer()
                                    Button {
                                        PiksHaptics.tap()
                                        UIPasteboard.general.string = createdUrl
                                        vm.showToast("Share link copied")
                                    } label: {
                                        Image(systemName: "doc.on.doc")
                                    }
                                    .buttonStyle(.borderless)
                                    if let u = URL(string: createdUrl) {
                                        ShareLink(item: u) {
                                            Image(systemName: "square.and.arrow.up")
                                        }
                                        .buttonStyle(.borderless)
                                    }
                                }
                                .toastsAvoid()
                            }
                        }

                        if !details.publicLinks.isEmpty {
                            Section("Active Links (\(details.publicLinks.count))") {
                                ForEach(details.publicLinks) { link in
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(link.label.isEmpty ? "Public Link" : link.label)
                                                .font(.piks(13.5, weight: .semibold))
                                                .foregroundStyle(c.ink)
                                            Text("\(link.allowDownload ? "Downloads on" : "View only")\(link.includeEncrypted ? " · E2EE" : "")\(link.hasPassword ? " · Password" : "")")
                                                .font(.piks(11.5))
                                                .foregroundStyle(c.muted)
                                        }
                                        Spacer()
                                        Button {
                                            PiksHaptics.tap()
                                            Task { await copyPublicLink(link) }
                                        } label: {
                                            Image(systemName: "doc.on.doc")
                                                .foregroundStyle(c.accent)
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Copy link")

                                        Button {
                                            PiksHaptics.tap()
                                            Task {
                                                if let u = await resolvedPublicLinkURL(link) {
                                                    PiksSharePresenter.present(items: [u])
                                                }
                                            }
                                        } label: {
                                            Image(systemName: "square.and.arrow.up")
                                                .foregroundStyle(c.accent)
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Share link")

                                        Button(role: .destructive) {
                                            PiksHaptics.tap()
                                            linkPendingRevoke = link
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Delete link")
                                    }
                                    .toastsAvoid()
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Share \"\(album.name)\"")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                newIncludeEncrypted = encryptionRequired
                linkIncludeEncrypted = encryptionRequired
                await reloadShares()
                await autoSyncPendingKeysIfNeeded()
            }
            .alert(
                "Remove from album?",
                isPresented: Binding(
                    get: { recipientPendingRemove != nil },
                    set: { if !$0 { recipientPendingRemove = nil } }
                ),
                presenting: recipientPendingRemove
            ) { target in
                Button("Cancel", role: .cancel) { recipientPendingRemove = nil }
                Button("Remove", role: .destructive) {
                    recipientPendingRemove = nil
                    Task { await removeRecipient(target.userId) }
                }
            } message: { target in
                let label = target.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "@\(target.username)"
                    : target.displayName
                Text("\(label) will immediately lose access to \"\(album.name)\". You can invite them again later if needed.")
            }
            .alert(
                "Cancel invitation?",
                isPresented: Binding(
                    get: { invitationPendingCancel != nil },
                    set: { if !$0 { invitationPendingCancel = nil } }
                ),
                presenting: invitationPendingCancel
            ) { target in
                Button("Keep", role: .cancel) { invitationPendingCancel = nil }
                Button("Cancel invitation", role: .destructive) {
                    invitationPendingCancel = nil
                    Task { await cancelInvitation(target) }
                }
            } message: { target in
                Text("@\(target.username) will no longer be able to accept this invitation to \"\(album.name)\".")
            }
            .alert(
                "Delete public link?",
                isPresented: Binding(
                    get: { linkPendingRevoke != nil },
                    set: { if !$0 { linkPendingRevoke = nil } }
                ),
                presenting: linkPendingRevoke
            ) { target in
                Button("Cancel", role: .cancel) { linkPendingRevoke = nil }
                Button("Delete link", role: .destructive) {
                    linkPendingRevoke = nil
                    Task { await revokePublicLink(target.id) }
                }
            } message: { target in
                let labelText = target.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "this public link"
                    : "\"\(target.label.trimmingCharacters(in: .whitespacesAndNewlines))\""
                Text("Anyone with \(labelText) will immediately lose access to this album. This cannot be undone.")
            }
            .alert("Rotate Album Share Key?", isPresented: $showRotateKeyConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Rotate Key", role: .destructive) {
                    Task { await syncOrRotateKeys(rotate: true) }
                }
            } message: {
                Text("Rotating generates a new zero-knowledge Album Share Key and re-wraps keys for current Piks recipients. Any existing public #k= share links for encrypted items will stop working and must be re-shared.")
            }
        }
    }

    @ViewBuilder
    private func encryptedKeySectionContent(_ d: AlbumShareDetails) -> some View {
        let missingKeys = d.encryptedItemCount - d.wrappedItemCount
        HStack {
            Image(systemName: "lock.shield.fill").foregroundStyle(missingKeys > 0 ? c.warning : c.success)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(d.wrappedItemCount)/\(d.encryptedItemCount) encrypted items synced")
                    .font(.piks(13.5, weight: .semibold))
                    .foregroundStyle(c.ink)
                if !vm.vault.isUnlocked() {
                    Text("Unlock Vault to sync or rotate keys")
                        .font(.piks(11.5))
                        .foregroundStyle(c.warning)
                }
            }
        }
        HStack(spacing: 12) {
            Button {
                PiksHaptics.tap()
                Task { await syncOrRotateKeys(rotate: false) }
            } label: {
                Label("Sync Keys", systemImage: "arrow.triangle.2.circlepath")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(!vm.vault.isUnlocked() || busy)

            Button {
                PiksHaptics.tap()
                showRotateKeyConfirm = true
            } label: {
                Label("Rotate Key", systemImage: "key.radiowaves.forward")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(!vm.vault.isUnlocked() || busy)
        }
    }

    private func pendingInvitationRow(_ inv: PendingAlbumInvitation, hasEncryptedItems: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                PiksAvatarView(
                    userId: inv.userId,
                    displayName: "@\(inv.username)",
                    hasAvatar: false,
                    avatarVersion: nil,
                    prefetcher: vm.container.prefetcher,
                    size: 34
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text("@\(inv.username)").font(.piks(13.5, weight: .semibold)).foregroundStyle(c.ink)
                    Text(PiksAlbumSharing.invitedOn(inv.createdAt)).font(.piks(11.5)).foregroundStyle(c.muted)
                }
                Spacer()
                Button {
                    PiksHaptics.tap()
                    invitationPendingCancel = inv
                } label: {
                    Image(systemName: "xmark.circle").foregroundStyle(c.danger)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel invitation")
            }
            HStack(spacing: 8) {
                permBadge("Upload", active: inv.canUpload) {
                    Task { await updateInvitation(inv, canUpload: !inv.canUpload) }
                }
                permBadge("Download", active: inv.allowDownload) {
                    Task { await updateInvitation(inv, allowDownload: !inv.allowDownload) }
                }
                permBadge("Encrypted", active: inv.includeEncrypted) {
                    if !(encryptionRequired && inv.includeEncrypted) {
                        Task { await updateInvitation(inv, includeEncrypted: !inv.includeEncrypted) }
                    }
                }
            }

            if hasEncryptedItems && inv.includeEncrypted && !inv.hasWrappedKey {
                if let pub = inv.sharePublicKeyB64, !pub.isEmpty {
                    Button {
                        PiksHaptics.tap()
                        Task { await syncOrRotateKeys(rotate: false) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.triangle.2.circlepath").font(.piks(11, weight: .semibold))
                            Text("Sync key").font(.piks(11.5, weight: .semibold))
                        }
                        .foregroundStyle(c.accentInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(c.accentSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .disabled(!vm.vault.isUnlocked() || busy)
                } else {
                    Text("Waiting for user to unlock Vault")
                        .font(.piks(11.5, weight: .medium))
                        .foregroundStyle(c.warning)
                }
            }
        }
        .padding(.vertical, 6)
        .toastsAvoid()
    }

    private func recipientRow(_ r: AlbumShareRecipient, hasEncryptedItems: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                PiksAvatarView(
                    userId: r.userId,
                    displayName: r.displayName,
                    hasAvatar: r.hasAvatar,
                    avatarVersion: r.avatarUpdatedAt,
                    prefetcher: vm.container.prefetcher,
                    size: 34
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.displayName).font(.piks(13.5, weight: .semibold)).foregroundStyle(c.ink)
                    Text("@\(r.username)").font(.piks(11.5)).foregroundStyle(c.muted)
                }
                Spacer()
                Button {
                    PiksHaptics.tap()
                    recipientPendingRemove = r
                } label: {
                    Image(systemName: "trash").foregroundStyle(c.danger)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                permBadge("Upload", active: r.canUpload) {
                    Task { await updateRecipient(r, canUpload: !r.canUpload) }
                }
                permBadge("Download", active: r.allowDownload) {
                    Task { await updateRecipient(r, allowDownload: !r.allowDownload) }
                }
                permBadge("Encrypted", active: r.includeEncrypted) {
                    if !(encryptionRequired && r.includeEncrypted) {
                        Task { await updateRecipient(r, includeEncrypted: !r.includeEncrypted) }
                    }
                }
            }

            if hasEncryptedItems && r.includeEncrypted && !r.hasWrappedAsk {
                if let pub = r.sharePublicKeyB64, !pub.isEmpty {
                    Button {
                        PiksHaptics.tap()
                        Task { await syncRecipientKey(r) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.triangle.2.circlepath").font(.piks(11, weight: .semibold))
                            Text("Sync key").font(.piks(11.5, weight: .semibold))
                        }
                        .foregroundStyle(c.accentInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(c.accentSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .disabled(!vm.vault.isUnlocked() || busy)
                } else {
                    Text("Waiting for user to unlock Vault")
                        .font(.piks(11.5, weight: .medium))
                        .foregroundStyle(c.warning)
                }
            }
        }
        .padding(.vertical, 6)
        .toastsAvoid()
    }

    private func permBadge(_ label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.piks(11.5, weight: .semibold))
                .foregroundStyle(active ? .white : c.muted)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(active ? c.accent : c.surfaceSubtle)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions & E2EE Key Management

    private func reloadShares() async {
        loading = true
        defer { loading = false }
        details = try? await vm.container.api.getAlbumShares(albumId: album.id)
    }

    private func ensureAlbumShareKey() async throws -> Data {
        if let existing = await vm.vault.resolveAlbumShareKey(album: latestAlbum) {
            return existing
        }
        guard let mk = vm.vault.getMasterKeyCopy() else {
            throw NSError(domain: "ShareAlbum", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unlock Vault first"])
        }
        let ask = PiksCryptoEngine.generateAlbumShareKey()
        let (ownerWrapped, ownerIv) = try PiksCryptoEngine.wrapAlbumShareKeyForOwner(masterKey: mk, albumShareKey: ask)
        details = try await vm.container.api.putAlbumShareKey(
            albumId: album.id,
            ownerWrappedAskB64: ownerWrapped,
            ownerAskIvB64: ownerIv
        )
        vm.vault.registerAlbumShareKey(albumId: album.id, ask: ask, version: details?.askVersion ?? 0)
        return ask
    }

    private func autoSyncPendingKeysIfNeeded() async {
        guard !didAutoSync, vm.vault.isUnlocked(), let d = details else { return }
        didAutoSync = true
        if PiksAlbumSharing.keysMissing(d) {
            await syncOrRotateKeys(rotate: false, silentToast: true)
        }
    }

    private func syncRecipientKey(_ r: AlbumShareRecipient) async {
        guard let pub = r.sharePublicKeyB64, !pub.isEmpty else { return }
        busy = true
        defer { busy = false }
        do {
            let ask = try await ensureAlbumShareKey()
            let wrapped = try PiksCryptoEngine.wrapAlbumShareKeyForRecipient(recipientPublicKeyB64: pub, albumShareKey: ask)
            details = try await vm.container.api.updateAlbumUserShare(
                albumId: album.id,
                targetUserId: r.userId,
                includeEncrypted: true,
                wrappedAsk: wrapped
            )
            await vm.loadAlbums()
            vm.showToast("Synced key for \(r.displayName)")
        } catch {
            vm.showToast("Key sync failed: \(error.localizedDescription)")
        }
    }

    private func fetchAllAlbumMediaPaginated() async -> [MediaItem] {
        var all: [MediaItem] = []
        var cursor: String? = nil
        var pages = 0
        while pages < 40 {
            pages += 1
            guard let page = try? await vm.container.api.listMedia(cursor: cursor, limit: 250, albumId: album.id) else {
                break
            }
            all.append(contentsOf: page.items)
            guard let next = page.nextCursor, !next.isEmpty, !page.items.isEmpty else { break }
            cursor = next
        }
        return all
    }

    private func syncOrRotateKeys(rotate: Bool, silentToast: Bool = false) async {
        guard let mk = vm.vault.getMasterKeyCopy(), let cur = details else { return }
        busy = true
        defer { busy = false }
        do {
            let ask: Data
            if rotate {
                ask = PiksCryptoEngine.generateAlbumShareKey()
            } else {
                ask = try await ensureAlbumShareKey()
            }
            let (ownerWrapped, ownerIv) = try PiksCryptoEngine.wrapAlbumShareKeyForOwner(masterKey: mk, albumShareKey: ask)

            // Cursor-paginated wrapping for ALL encrypted items in album (handles albums > 500 items)
            let albumMedia = await fetchAllAlbumMediaPaginated()
            var itemKeys: [(String, String, String)] = []
            for m in albumMedia where m.isEncrypted {
                if var fek = vm.vault.unwrapItemFileKey(m) {
                    defer { fek.zeroOut() }
                    let (wf, wiv) = try PiksCryptoEngine.wrapFileKeyForAlbum(albumShareKey: ask, fileKey: fek)
                    itemKeys.append((m.id, wf, wiv))
                }
            }

            // Re-wrap ASK for all eligible encrypted recipients AND pending invitations
            let targets = PiksAlbumSharing.keyTargets(cur, rotate: rotate)
            var recipKeys: [(String, PiksCryptoEngine.RecipientWrappedAsk)] = []
            for t in targets {
                if let wrapped = try? PiksCryptoEngine.wrapAlbumShareKeyForRecipient(recipientPublicKeyB64: t.sharePublicKeyB64, albumShareKey: ask) {
                    recipKeys.append((t.userId, wrapped))
                }
            }

            // Server accepts at most 2000 itemKeys per request — chunk if larger
            let chunkSize = PiksAlbumSharing.itemKeysPerRequest
            if itemKeys.count <= chunkSize {
                details = try await vm.container.api.putAlbumShareKey(
                    albumId: album.id,
                    ownerWrappedAskB64: ownerWrapped,
                    ownerAskIvB64: ownerIv,
                    rotate: rotate,
                    itemKeys: itemKeys,
                    recipientKeys: recipKeys
                )
            } else {
                var offset = 0
                var isFirst = true
                while offset < itemKeys.count {
                    let end = min(offset + chunkSize, itemKeys.count)
                    let slice = Array(itemKeys[offset..<end])
                    details = try await vm.container.api.putAlbumShareKey(
                        albumId: album.id,
                        ownerWrappedAskB64: ownerWrapped,
                        ownerAskIvB64: ownerIv,
                        rotate: isFirst ? rotate : false,
                        itemKeys: slice,
                        recipientKeys: isFirst ? recipKeys : []
                    )
                    offset = end
                    isFirst = false
                }
            }
            vm.vault.registerAlbumShareKey(albumId: album.id, ask: ask, version: details?.askVersion ?? 0)
            await vm.loadAlbums()
            if !silentToast {
                vm.showToast(rotate ? "Album share key rotated" : "Encrypted album keys synced")
            }
        } catch {
            if !silentToast {
                vm.showToast("Key sync failed: \(error.localizedDescription)")
            }
        }
    }

    private func sendInvite() async {
        let cleaned = PiksAlbumSharing.cleanUsername(inviteUsername)
        guard !cleaned.isEmpty else { return }
        if cleaned == vm.user?.username.lowercased() {
            inviteError = PiksAlbumSharing.ownName
            return
        }
        busy = true
        inviteError = nil
        defer { busy = false }
        let effectiveIncludeEncrypted = encryptionRequired || newIncludeEncrypted
        do {
            let (res, alreadyWaiting) = try await vm.container.api.inviteToAlbum(
                albumId: album.id,
                username: cleaned,
                canUpload: newCanUpload,
                allowDownload: newAllowDownload,
                includeEncrypted: effectiveIncludeEncrypted
            )
            details = res.shares
            inviteUsername = ""
            if effectiveIncludeEncrypted, vm.vault.isUnlocked() {
                await syncOrRotateKeys(rotate: false, silentToast: true)
            }
            await vm.loadAlbums()
            vm.showToast(alreadyWaiting ? PiksAlbumSharing.alreadyInvited(cleaned) : PiksAlbumSharing.invited(cleaned))
        } catch let err as ApiException where err.status == 404 && err.code == nil {
            // Fallback for older servers that don't expose /invitations yet
            await addRecipientFallback(username: cleaned, includeEncrypted: effectiveIncludeEncrypted)
        } catch {
            inviteError = PiksAlbumSharing.inviteProblem(error, username: cleaned)
        }
    }

    private func addRecipientFallback(username: String, includeEncrypted: Bool) async {
        do {
            let users = try await vm.container.api.searchShareableUsers(query: username)
            guard let candidate = PiksAlbumSharing.exactMatch(users, username: username) else {
                inviteError = PiksAlbumSharing.unknownName(username)
                return
            }
            var wrappedAsk: PiksCryptoEngine.RecipientWrappedAsk? = nil
            if includeEncrypted, let pub = candidate.sharePublicKeyB64, !pub.isEmpty {
                let ask = try await ensureAlbumShareKey()
                wrappedAsk = try PiksCryptoEngine.wrapAlbumShareKeyForRecipient(recipientPublicKeyB64: pub, albumShareKey: ask)
            }
            details = try await vm.container.api.upsertAlbumUserShare(
                albumId: album.id,
                userId: candidate.id,
                canUpload: newCanUpload,
                allowDownload: newAllowDownload,
                includeEncrypted: includeEncrypted,
                wrappedAsk: wrappedAsk
            )
            inviteUsername = ""
            if includeEncrypted, vm.vault.isUnlocked() {
                await syncOrRotateKeys(rotate: false, silentToast: true)
            }
            await vm.loadAlbums()
            vm.showToast(PiksAlbumSharing.added(candidate.username))
        } catch {
            inviteError = PiksAlbumSharing.problem(error)
        }
    }

    private func updateInvitation(
        _ inv: PendingAlbumInvitation,
        canUpload: Bool? = nil,
        allowDownload: Bool? = nil,
        includeEncrypted: Bool? = nil
    ) async {
        busy = true
        defer { busy = false }
        do {
            details = try await vm.container.api.updateAlbumInvitation(
                albumId: album.id,
                invitationId: inv.id,
                canUpload: canUpload,
                allowDownload: allowDownload,
                includeEncrypted: includeEncrypted
            )
            if includeEncrypted == true, vm.vault.isUnlocked() {
                await syncOrRotateKeys(rotate: false, silentToast: true)
            }
        } catch {
            vm.showToast(PiksAlbumSharing.problem(error))
        }
    }

    private func cancelInvitation(_ inv: PendingAlbumInvitation) async {
        busy = true
        defer { busy = false }
        do {
            details = try await vm.container.api.cancelAlbumInvitation(albumId: album.id, invitationId: inv.id)
            vm.showToast("Invitation cancelled")
        } catch {
            vm.showToast(PiksAlbumSharing.problem(error))
        }
    }

    private func updateRecipient(
        _ r: AlbumShareRecipient,
        canUpload: Bool? = nil,
        allowDownload: Bool? = nil,
        includeEncrypted: Bool? = nil
    ) async {
        busy = true
        defer { busy = false }
        do {
            var wrappedAsk: PiksCryptoEngine.RecipientWrappedAsk? = nil
            if includeEncrypted == true {
                if let pub = r.sharePublicKeyB64, !pub.isEmpty {
                    let ask = try await ensureAlbumShareKey()
                    wrappedAsk = try PiksCryptoEngine.wrapAlbumShareKeyForRecipient(recipientPublicKeyB64: pub, albumShareKey: ask)
                } else {
                    vm.showToast("\(r.displayName) needs to enable & unlock their Vault first")
                }
            }
            details = try await vm.container.api.updateAlbumUserShare(
                albumId: album.id,
                targetUserId: r.userId,
                canUpload: canUpload,
                allowDownload: allowDownload,
                includeEncrypted: includeEncrypted,
                wrappedAsk: wrappedAsk
            )
            if includeEncrypted == true {
                await syncOrRotateKeys(rotate: false)
            } else {
                await vm.loadAlbums()
            }
        } catch {
            vm.showToast("Update failed: \(error.localizedDescription)")
        }
    }

    private func removeRecipient(_ userId: String) async {
        do {
            details = try await vm.container.api.removeAlbumUserShare(albumId: album.id, targetUserId: userId)
            await vm.loadAlbums()
            vm.showToast("Removed recipient")
        } catch {
            vm.showToast("Remove failed: \(error.localizedDescription)")
        }
    }

    private func createPublicLink() async {
        let effectiveLinkEncrypted = encryptionRequired || linkIncludeEncrypted
        let preNeedsKey = effectiveLinkEncrypted && (vm.vault.hasVault() || (details?.encryptedItemCount ?? 0) > 0)
        if preNeedsKey && !vm.vault.isUnlocked() {
            vm.showToast("Unlock your Vault to create an encrypted public link")
            vm.handleVaultAction()
            return
        }
        busy = true
        defer { busy = false }
        do {
            var askForFragment: Data? = nil
            if preNeedsKey {
                askForFragment = try await ensureAlbumShareKey()
                await syncOrRotateKeys(rotate: false, silentToast: true)
            }
            var expIso: String? = nil
            switch linkExpiryKey {
            case "24h":
                expIso = ISO8601DateFormatter().string(from: Date().addingTimeInterval(24 * 3600))
            case "7d":
                expIso = ISO8601DateFormatter().string(from: Date().addingTimeInterval(7 * 86400))
            case "30d":
                expIso = ISO8601DateFormatter().string(from: Date().addingTimeInterval(30 * 86400))
            default:
                expIso = nil
            }
            let resp = try await vm.container.api.createAlbumPublicLink(
                albumId: album.id,
                label: linkLabel,
                password: linkPassword,
                expiresAt: expIso,
                allowDownload: linkAllowDownload,
                includeEncrypted: effectiveLinkEncrypted
            )
            details = resp.shares
            let needsKey = PiksAlbumSharing.linkNeedsKey(
                resp.link,
                encryptedItemCount: resp.shares.encryptedItemCount,
                hasVault: vm.vault.hasVault()
            )
            if needsKey && askForFragment == nil {
                guard vm.vault.isUnlocked() else {
                    vm.showToast("Link created — unlock your Vault before copying so the encryption key is included")
                    vm.handleVaultAction()
                    await vm.loadAlbums()
                    return
                }
                askForFragment = try await ensureAlbumShareKey()
                await syncOrRotateKeys(rotate: false, silentToast: true)
            }
            let keyB64Url = needsKey ? askForFragment.map { PiksCryptoEngine.toBase64Url($0) } : nil
            let url = PiksAlbumSharing.publicLinkUrl(
                baseUrl: vm.container.api.baseUrl(),
                token: resp.link.token,
                keyB64Url: keyB64Url
            )
            latestCreatedUrl = url
            UIPasteboard.general.string = url
            linkLabel = ""
            linkPassword = ""
            await vm.loadAlbums()
            vm.showToast("Public link created & copied")
        } catch {
            vm.showToast("Failed: \(error.localizedDescription)")
        }
    }

    private func resolvedPublicLinkURL(_ link: AlbumPublicLink) async -> URL? {
        let needsKey = PiksAlbumSharing.linkNeedsKey(
            link,
            encryptedItemCount: details?.encryptedItemCount ?? 0,
            hasVault: vm.vault.hasVault()
        )
        var keyB64Url: String? = nil
        if needsKey {
            if let existing = await vm.vault.resolveAlbumShareKey(album: latestAlbum) {
                keyB64Url = PiksCryptoEngine.toBase64Url(existing)
            } else if vm.vault.isUnlocked() {
                if let ensured = try? await ensureAlbumShareKey() {
                    keyB64Url = PiksCryptoEngine.toBase64Url(ensured)
                }
            }
            guard keyB64Url != nil else {
                vm.showToast("Unlock your Vault to copy this encrypted share link")
                vm.handleVaultAction()
                return nil
            }
        }
        let url = PiksAlbumSharing.publicLinkUrl(
            baseUrl: vm.container.api.baseUrl(),
            token: link.token,
            keyB64Url: keyB64Url
        )
        return URL(string: url)
    }

    private func copyPublicLink(_ link: AlbumPublicLink) async {
        guard let url = await resolvedPublicLinkURL(link) else { return }
        UIPasteboard.general.string = url.absoluteString
        vm.showToast("Share link copied")
    }

    private func revokePublicLink(_ linkId: String) async {
        do {
            details = try await vm.container.api.deleteAlbumPublicLink(albumId: album.id, linkId: linkId)
            await vm.loadAlbums()
            vm.showToast("Public link revoked")
        } catch {
            vm.showToast("Revoke failed: \(error.localizedDescription)")
        }
    }
}
