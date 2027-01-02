#if DEBUG
import Foundation
import SwiftUI
import UIKit
import PiksCore

extension PiksViewModel {
    private static func demoArgValue(_ flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    /// Populates the live SwiftUI screens with deterministic local demo media & unlocked Vault state
    /// when launched with `-PIKS_SCREENSHOT_DEMO`. Compiled out of all Release / App Store builds.
    @MainActor
    func applyDebugScreenshotDemo() async {
        let scene = Self.demoArgValue("-PIKS_DEMO_SCENE") ?? "timeline"
        let themeArg = Self.demoArgValue("-PIKS_DEMO_THEME") ?? (scene == "timeline_light" ? "light" : "dark")
        let isLight = themeArg == "light"

        settings.setThemeMode(isLight ? .light : .dark)
        settings.setMapTheme(isLight ? .light : .dark)
        settings.setAccentColorHex("#448AFF")
        settings.setGridDensity(.comfortable)
        settings.setGridSpacing(.tight)
        settings.setRoundedGridCorners(true)
        settings.setAlbumGridColumns(2)
        settings.setSmartSearchEnabled(true)

        serverUrl = PiksCoreInfo.defaultCloudURL
        serverConnected = true
        serverUnreachable = false
        isOnline = true
        showInitialSetupWizard = false
        isAppLocked = false
        loadingMedia = false
        refreshing = false

        vault.seedDebugDemoUnlocked(autoLockMinutes: 30)

        let demoUser = UserProfile(
            id: "demo-user-alex",
            username: "alex",
            displayName: "Alex Rivera",
            email: "alex@example.com",
            role: "user",
            quotaBytes: 250 * 1024 * 1024 * 1024,
            usedBytes: 48_600_000_000,
            photoBytes: 31_200_000_000,
            videoBytes: 17_400_000_000,
            serverVersion: "0.1.66",
            encryptByDefault: true,
            autoLockMinutes: 30,
            themePreference: isLight ? "light" : "dark",
            accentColor: "#448AFF",
            gridDensity: "comfortable",
            albumGridColumns: 2,
            gridAspect: "square",
            gridSpacing: "tight",
            roundedGridCorners: true,
            mapTheme: isLight ? "light" : "dark",
            hasAvatar: false,
            hasVault: true,
            hasPassword: true,
            requireEncryption: true,
            needsUsername: false,
            setupWizardCompleted: true,
            subscriptionTier: "pro",
            createdAt: "2025-04-12T09:00:00Z",
            trashCount: 3,
            trashSizeBytes: 14_200_000,
            trashRetentionDays: 14
        )
        user = demoUser

        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let mediaDir = docsDir.appendingPathComponent("demo_media", isDirectory: true)
        let peopleDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("demo_people", isDirectory: true)
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("demo_people", isDirectory: true)
        try? FileManager.default.createDirectory(at: peopleDir, withIntermediateDirectories: true)

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        let now = Date()
        func isoOffset(days: Double, hours: Double = 0) -> String {
            iso.string(from: now.addingTimeInterval(-(days * 86_400 + hours * 3_600)))
        }

        struct PhotoSpec {
            let id: String
            let file: String
            let filename: String
            let isVideo: Bool
            let duration: Double?
            let daysAgo: Double
            let hoursAgo: Double
            let favorite: Bool
            let place: String
            let lat: Double
            let lng: Double
            let tags: [String]
            let albumIds: [String]
            let fallbackColors: (UInt32, UInt32)
        }

        let specs: [PhotoSpec] = [
            PhotoSpec(id: "demo-m01", file: "photo_01.jpg", filename: "IMG_4821.HEIC", isVideo: false, duration: nil, daysAgo: 0, hoursAgo: 1, favorite: true, place: "Positano, Italy", lat: 40.6281, lng: 14.4850, tags: ["amalfi", "sunset", "coast"], albumIds: ["demo-alb-1"], fallbackColors: (0xFF6B6B, 0x3B82F6)),
            PhotoSpec(id: "demo-m02", file: "photo_02.jpg", filename: "IMG_4818.HEIC", isVideo: false, duration: nil, daysAgo: 0, hoursAgo: 2, favorite: true, place: "Kyoto, Japan", lat: 35.0116, lng: 135.7681, tags: ["kyoto", "autumn", "travel"], albumIds: ["demo-alb-2"], fallbackColors: (0xD97706, 0x7C2D12)),
            PhotoSpec(id: "demo-m03", file: "photo_03.jpg", filename: "MOV_4815.MOV", isVideo: true, duration: 42, daysAgo: 0, hoursAgo: 3, favorite: false, place: "Positano, Italy", lat: 40.6310, lng: 14.4892, tags: ["video", "ocean"], albumIds: ["demo-alb-1"], fallbackColors: (0x0891B2, 0x1E3A8A)),
            PhotoSpec(id: "demo-m04", file: "photo_04.jpg", filename: "IMG_4811.HEIC", isVideo: false, duration: nil, daysAgo: 0, hoursAgo: 5, favorite: false, place: "Interlaken, Switzerland", lat: 46.6863, lng: 7.8632, tags: ["mountains", "hike"], albumIds: ["demo-alb-3"], fallbackColors: (0x38BDF8, 0x1E293B)),
            PhotoSpec(id: "demo-m05", file: "photo_05.jpg", filename: "IMG_4804.HEIC", isVideo: false, duration: nil, daysAgo: 0, hoursAgo: 6, favorite: true, place: "Big Sur, California", lat: 36.2704, lng: -121.8081, tags: ["sunset", "roadtrip"], albumIds: ["demo-alb-4"], fallbackColors: (0xF97316, 0x312E81)),
            PhotoSpec(id: "demo-m06", file: "photo_06.jpg", filename: "IMG_4799.HEIC", isVideo: false, duration: nil, daysAgo: 0, hoursAgo: 8, favorite: false, place: "Kyoto, Japan", lat: 35.0037, lng: 135.7785, tags: ["street", "night"], albumIds: ["demo-alb-2"], fallbackColors: (0xEC4899, 0x1E1B4B)),
            PhotoSpec(id: "demo-m07", file: "photo_07.jpg", filename: "IMG_4782.HEIC", isVideo: false, duration: nil, daysAgo: 1, hoursAgo: 2, favorite: true, place: "Ravello, Italy", lat: 40.6490, lng: 14.6128, tags: ["amalfi", "cafe"], albumIds: ["demo-alb-1"], fallbackColors: (0xF59E0B, 0x78350F)),
            PhotoSpec(id: "demo-m08", file: "photo_08.jpg", filename: "MOV_4776.MOV", isVideo: true, duration: 19, daysAgo: 1, hoursAgo: 4, favorite: false, place: "Zermatt, Switzerland", lat: 46.0207, lng: 7.7491, tags: ["alps", "video"], albumIds: ["demo-alb-3"], fallbackColors: (0x60A5FA, 0x0F172A)),
            PhotoSpec(id: "demo-m09", file: "photo_09.jpg", filename: "IMG_4768.HEIC", isVideo: false, duration: nil, daysAgo: 1, hoursAgo: 6, favorite: false, place: "Lisbon, Portugal", lat: 38.7223, lng: -9.1393, tags: ["architecture", "city"], albumIds: ["demo-alb-4"], fallbackColors: (0xE11D48, 0x4C1D95)),
            PhotoSpec(id: "demo-m10", file: "photo_10.jpg", filename: "IMG_4755.HEIC", isVideo: false, duration: nil, daysAgo: 1, hoursAgo: 9, favorite: true, place: "Reykjavik, Iceland", lat: 64.1466, lng: -21.9426, tags: ["nature", "water"], albumIds: ["demo-alb-3"], fallbackColors: (0x10B981, 0x064E3B)),
            PhotoSpec(id: "demo-m11", file: "photo_11.jpg", filename: "IMG_4741.HEIC", isVideo: false, duration: nil, daysAgo: 4, hoursAgo: 3, favorite: false, place: "Tokyo, Japan", lat: 35.6762, lng: 139.6503, tags: ["food", "travel"], albumIds: ["demo-shared-1"], fallbackColors: (0xFB7185, 0x881337)),
            PhotoSpec(id: "demo-m12", file: "photo_12.jpg", filename: "IMG_4733.HEIC", isVideo: false, duration: nil, daysAgo: 4, hoursAgo: 5, favorite: true, place: "Tokyo, Japan", lat: 35.6595, lng: 139.7004, tags: ["city", "neon"], albumIds: ["demo-shared-1"], fallbackColors: (0x818CF8, 0x1E1B4B)),
            PhotoSpec(id: "demo-m13", file: "photo_13.jpg", filename: "IMG_4720.HEIC", isVideo: false, duration: nil, daysAgo: 4, hoursAgo: 7, favorite: false, place: "Big Sur, California", lat: 36.2450, lng: -121.7890, tags: ["ocean", "beach"], albumIds: ["demo-alb-4"], fallbackColors: (0x06B6D4, 0x164E63)),
            PhotoSpec(id: "demo-m14", file: "photo_14.jpg", filename: "IMG_4709.HEIC", isVideo: false, duration: nil, daysAgo: 9, hoursAgo: 2, favorite: true, place: "Amalfi, Italy", lat: 40.6340, lng: 14.6027, tags: ["sunset", "boats"], albumIds: ["demo-alb-1"], fallbackColors: (0xFBBF24, 0x9A3412)),
            PhotoSpec(id: "demo-m15", file: "photo_15.jpg", filename: "IMG_4692.HEIC", isVideo: false, duration: nil, daysAgo: 9, hoursAgo: 6, favorite: false, place: "Banff, Canada", lat: 51.1784, lng: -115.5708, tags: ["lake", "mountains"], albumIds: ["demo-alb-3"], fallbackColors: (0x2DD4BF, 0x134E4A)),
            PhotoSpec(id: "demo-m16", file: "photo_16.jpg", filename: "IMG_4680.HEIC", isVideo: false, duration: nil, daysAgo: 14, hoursAgo: 3, favorite: false, place: "Kyoto, Japan", lat: 35.0170, lng: 135.6761, tags: ["forest", "bamboo"], albumIds: ["demo-alb-2"], fallbackColors: (0x22C55E, 0x14532D)),
            PhotoSpec(id: "demo-m17", file: "photo_17.jpg", filename: "IMG_4664.HEIC", isVideo: false, duration: nil, daysAgo: 365, hoursAgo: 2, favorite: true, place: "Santorini, Greece", lat: 36.3932, lng: 25.4615, tags: ["memories", "summer"], albumIds: ["demo-shared-2"], fallbackColors: (0x3B82F6, 0x1D4ED8)),
            PhotoSpec(id: "demo-m18", file: "photo_18.jpg", filename: "IMG_4650.HEIC", isVideo: false, duration: nil, daysAgo: 730, hoursAgo: 3, favorite: true, place: "Kyoto, Japan", lat: 35.0210, lng: 135.7556, tags: ["memories", "spring"], albumIds: ["demo-shared-2"], fallbackColors: (0xF472B6, 0x9D174D)),
        ]

        var builtItems: [MediaItem] = []
        for spec in specs {
            let srcURL = mediaDir.appendingPathComponent(spec.file)
            let fullData: Data
            if let disk = try? Data(contentsOf: srcURL), !disk.isEmpty {
                fullData = disk
            } else {
                fullData = Self.makeFallbackJPEG(size: CGSize(width: 1200, height: 1500), topHex: spec.fallbackColors.0, bottomHex: spec.fallbackColors.1)
            }
            let thumbData = Self.makeThumbJPEG(from: fullData, maxDim: 480) ?? fullData
            container.mediaCache.put(key: PiksMediaCache.photoThumbKey(spec.id), bytes: thumbData, vault: true)
            container.mediaCache.put(key: PiksMediaCache.photoFullKey(spec.id), bytes: fullData, vault: true)

            let exif = MediaExifInfo(
                cameraMake: "Apple",
                cameraModel: "iPhone 16 Pro",
                lensModel: "24 mm f/1.78",
                focalLength: "24 mm",
                aperture: "f/1.78",
                iso: 64,
                exposureTime: "1/1250s",
                latitude: spec.lat,
                longitude: spec.lng,
                orientation: 1
            )
            let meta = EncryptedMediaMetadata(
                filename: spec.filename,
                mimeType: spec.isVideo ? "video/mp4" : "image/jpeg",
                originalSize: Int64(fullData.count),
                durationSec: spec.duration,
                exif: exif,
                tags: spec.tags,
                description: spec.place,
                uploadQuality: "original"
            )
            vault.putCachedMetadata(mediaId: spec.id, meta: meta, notify: false)

            let ts = isoOffset(days: spec.daysAgo, hours: spec.hoursAgo)
            builtItems.append(
                MediaItem(
                    id: spec.id,
                    userId: demoUser.id,
                    mediaType: spec.isVideo ? "video" : "photo",
                    isEncrypted: true,
                    filename: spec.filename,
                    mimeType: spec.isVideo ? "video/mp4" : "image/jpeg",
                    sizeBytes: Int64(max(fullData.count, 2_400_000)),
                    encryptedSizeBytes: Int64(max(fullData.count, 2_400_000)),
                    width: 1200,
                    height: 1500,
                    durationSec: spec.duration,
                    takenAt: ts,
                    createdAt: ts,
                    isFavorite: spec.favorite,
                    hasThumb: true,
                    storageStatus: "synced",
                    uploadQuality: "original",
                    exif: exif,
                    tags: spec.tags,
                    cryptoVersion: 1,
                    albumIds: spec.albumIds,
                    placeName: spec.place
                )
            )
        }

        let timelineItems = Array(builtItems.prefix(16))
        items = timelineItems
        photosTabItems = timelineItems
        totalCount = timelineItems.count
        photosTabTotalCount = timelineItems.count
        placesItems = builtItems

        memories = [
            MemoryYearGroup(year: 2026, yearsAgo: 1, items: [builtItems[16], builtItems[0]]),
            MemoryYearGroup(year: 2025, yearsAgo: 2, items: [builtItems[17], builtItems[1]]),
        ]

        let members = [
            AlbumMemberAvatar(userId: "demo-u-elena", username: "elena", displayName: "Elena Park"),
            AlbumMemberAvatar(userId: "demo-u-maya", username: "maya", displayName: "Maya Lin"),
            AlbumMemberAvatar(userId: "demo-u-liam", username: "liam", displayName: "Liam Chen"),
        ]

        let amalfiAlbum = AlbumSummary(
            id: "demo-alb-1",
            name: "Amalfi Coast",
            description: "Summer coastal trip photos",
            coverMediaId: "demo-m01",
            coverIsEncrypted: true,
            itemCount: 48,
            createdAt: isoOffset(days: 14),
            updatedAt: isoOffset(days: 0, hours: 1),
            isShared: true,
            shareCount: 3,
            hasPublicLink: true,
            isSharedWithMe: false,
            ownerId: demoUser.id,
            ownerUsername: demoUser.username,
            ownerDisplayName: demoUser.displayName,
            canUpload: true,
            allowDownload: true,
            includeEncrypted: true,
            askVersion: 1,
            sharedMembers: members
        )

        albums = [
            amalfiAlbum,
            AlbumSummary(
                id: "demo-alb-2",
                name: "Kyoto Autumn",
                description: "Temples, lanterns & maple leaves",
                coverMediaId: "demo-m02",
                coverIsEncrypted: true,
                itemCount: 74,
                createdAt: isoOffset(days: 30),
                updatedAt: isoOffset(days: 1),
                isShared: true,
                shareCount: 2,
                hasPublicLink: false,
                askVersion: 1,
                sharedMembers: Array(members.prefix(2))
            ),
            AlbumSummary(
                id: "demo-alb-3",
                name: "Alpine Weekend",
                description: "Trails & mountain lakes",
                coverMediaId: "demo-m04",
                coverIsEncrypted: true,
                itemCount: 36,
                createdAt: isoOffset(days: 45),
                updatedAt: isoOffset(days: 4),
                isShared: false,
                shareCount: 0,
                askVersion: 1
            ),
            AlbumSummary(
                id: "demo-alb-4",
                name: "Golden Hour",
                description: "Favorite sunset shots",
                coverMediaId: "demo-m05",
                coverIsEncrypted: true,
                itemCount: 29,
                createdAt: isoOffset(days: 60),
                updatedAt: isoOffset(days: 6),
                isShared: false,
                shareCount: 0,
                askVersion: 1
            ),
        ]

        sharedAlbums = [
            AlbumSummary(
                id: "demo-shared-1",
                name: "Tokyo Trip 2026",
                description: "Shared by Elena",
                coverMediaId: "demo-m12",
                coverIsEncrypted: true,
                itemCount: 62,
                createdAt: isoOffset(days: 22),
                updatedAt: isoOffset(days: 2),
                isShared: true,
                shareCount: 4,
                isSharedWithMe: true,
                ownerId: "demo-u-elena",
                ownerUsername: "elena",
                ownerDisplayName: "Elena Park",
                canUpload: true,
                allowDownload: true,
                includeEncrypted: true,
                askVersion: 1,
                sharedMembers: members
            ),
            AlbumSummary(
                id: "demo-shared-2",
                name: "Family Moments",
                description: "Shared by Maya",
                coverMediaId: "demo-m17",
                coverIsEncrypted: true,
                itemCount: 118,
                createdAt: isoOffset(days: 90),
                updatedAt: isoOffset(days: 5),
                isShared: true,
                shareCount: 5,
                isSharedWithMe: true,
                ownerId: "demo-u-maya",
                ownerUsername: "maya",
                ownerDisplayName: "Maya Lin",
                canUpload: true,
                allowDownload: true,
                includeEncrypted: true,
                askVersion: 1,
                sharedMembers: members
            ),
        ]

        vault.registerAlbumShareKey(albumId: amalfiAlbum.id, ask: Data(repeating: 0x33, count: 32), version: 1)
        chatCache[amalfiAlbum.id] = AlbumCommentsResponse(
            comments: [
                AlbumComment(
                    id: "demo-c1",
                    albumId: amalfiAlbum.id,
                    userId: "demo-u-elena",
                    username: "elena",
                    displayName: "Elena Park",
                    body: "Just uploaded the sunset shots from Positano! The light over the cliffside was unreal.",
                    isEncrypted: true,
                    askVersion: 1,
                    mediaId: "demo-m01",
                    mediaIsEncrypted: true,
                    reactions: [AlbumCommentReaction(emoji: "❤️", count: 2, userIds: [demoUser.id, "demo-u-maya"], reactedByMe: true)],
                    createdAt: isoOffset(days: 0, hours: 3)
                ),
                AlbumComment(
                    id: "demo-c2",
                    albumId: amalfiAlbum.id,
                    userId: demoUser.id,
                    username: demoUser.username,
                    displayName: demoUser.displayName,
                    body: "That first frame is wallpaper material. Glad everything is synced in original quality!",
                    isEncrypted: true,
                    askVersion: 1,
                    reactions: [AlbumCommentReaction(emoji: "🔥", count: 1, userIds: ["demo-u-elena"], reactedByMe: false)],
                    createdAt: isoOffset(days: 0, hours: 2)
                ),
                AlbumComment(
                    id: "demo-c3",
                    albumId: amalfiAlbum.id,
                    userId: "demo-u-maya",
                    username: "maya",
                    displayName: "Maya Lin",
                    body: "Adding my Ravello cafe photos now — plus a private link for my parents to view them.",
                    isEncrypted: true,
                    askVersion: 1,
                    mediaId: "demo-m07",
                    mediaIsEncrypted: true,
                    reactions: [],
                    createdAt: isoOffset(days: 0, hours: 1)
                ),
            ],
            unreadCount: 0,
            receipts: []
        )

        // Seed named People clusters with crisp portrait crops on disk
        let personDefs: [(id: String, name: String, file: String, mediaIds: [String], colors: (UInt32, UInt32))] = [
            ("demo-p1", "Elena", "person_01.jpg", ["demo-m01", "demo-m07", "demo-m11", "demo-m14"], (0xE11D48, 0xFB7185)),
            ("demo-p2", "Maya", "person_02.jpg", ["demo-m02", "demo-m06", "demo-m12"], (0x7C3AED, 0xA78BFA)),
            ("demo-p3", "Liam", "person_03.jpg", ["demo-m04", "demo-m08", "demo-m15"], (0x0891B2, 0x38BDF8)),
            ("demo-p4", "Noah", "person_04.jpg", ["demo-m05", "demo-m09", "demo-m13"], (0xD97706, 0xFBBF24)),
            ("demo-p5", "Chloe", "person_05.jpg", ["demo-m10", "demo-m16", "demo-m17"], (0x059669, 0x34D399)),
        ]
        var clusters: [PersonCluster] = []
        for p in personDefs {
            let src = mediaDir.appendingPathComponent(p.file)
            let dst = peopleDir.appendingPathComponent(p.file)
            if let data = try? Data(contentsOf: src), !data.isEmpty {
                try? data.write(to: dst)
            } else {
                let fallback = Self.makeFallbackJPEG(size: CGSize(width: 240, height: 240), topHex: p.colors.0, bottomHex: p.colors.1)
                try? fallback.write(to: dst)
            }
            clusters.append(
                PersonCluster(
                    id: p.id,
                    name: p.name,
                    cropPath: dst.path,
                    mediaIds: p.mediaIds,
                    embedding: [],
                    customCover: true,
                    coverMediaId: p.mediaIds.first
                )
            )
        }
        container.faceClustering.people = clusters

        // Route to requested capture scene
        switch scene {
        case "timeline", "timeline_light":
            section = .photos
        case "vault":
            section = .photos
            showVaultUnlockOverlay = true
        case "applock":
            section = .photos
            isAppLocked = true
        case "lightbox":
            section = .photos
            lightboxIndex = 0
        case "albums":
            section = .albums
        case "album_chat":
            section = .albums
            openAlbumChat(album: amalfiAlbum)
        case "library":
            section = .library
        case "search":
            section = .search
        case "editor":
            section = .photos
            activeSheet = .photoEditor(timelineItems[1])
        case "plans":
            section = .photos
            debugShowCloudPlansSheet = true
        case "walkthrough":
            section = .photos
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 3_600_000_000)
                withAnimation(.easeInOut(duration: 0.3)) { self.lightboxIndex = 0 }
                try? await Task.sleep(nanoseconds: 3_500_000_000)
                withAnimation(.easeInOut(duration: 0.25)) {
                    self.lightboxIndex = nil
                    self.activeSheet = .photoEditor(timelineItems[1])
                }
                try? await Task.sleep(nanoseconds: 3_600_000_000)
                withAnimation(.easeInOut(duration: 0.25)) {
                    self.activeSheet = nil
                    self.section = .albums
                }
                try? await Task.sleep(nanoseconds: 3_400_000_000)
                self.openAlbumChat(album: amalfiAlbum)
                try? await Task.sleep(nanoseconds: 3_500_000_000)
                self.closeAlbumChat()
                withAnimation(.easeInOut(duration: 0.25)) { self.section = .library }
                try? await Task.sleep(nanoseconds: 3_600_000_000)
                withAnimation(.easeInOut(duration: 0.25)) { self.section = .search }
            }
        default:
            section = .photos
        }
    }

    private static func makeThumbJPEG(from data: Data, maxDim: CGFloat) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1.0, maxDim / max(image.size.width, image.size.height, 1))
        let target = CGSize(
            width: max(1, (image.size.width * scale).rounded()),
            height: max(1, (image.size.height * scale).rounded())
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.85)
    }

    private static func makeFallbackJPEG(size: CGSize, topHex: UInt32, bottomHex: UInt32) -> Data {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let c1 = UIColor(
                red: CGFloat((topHex >> 16) & 0xFF) / 255,
                green: CGFloat((topHex >> 8) & 0xFF) / 255,
                blue: CGFloat(topHex & 0xFF) / 255,
                alpha: 1
            )
            let c2 = UIColor(
                red: CGFloat((bottomHex >> 16) & 0xFF) / 255,
                green: CGFloat((bottomHex >> 8) & 0xFF) / 255,
                blue: CGFloat(bottomHex & 0xFF) / 255,
                alpha: 1
            )
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c1.cgColor, c2.cgColor] as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
        }
        return img.jpegData(compressionQuality: 0.85) ?? Data()
    }
}
#endif
