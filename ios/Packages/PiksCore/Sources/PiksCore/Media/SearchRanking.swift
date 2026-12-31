import Foundation

// MARK: - Search Relevance

/// Why a search result matched and how well. Results are ordered by `tier` first and by
/// `similarity` within a tier, and the badge shows exactly the value used for that ordering.
public struct SearchRelevance: Equatable, Sendable {
    /// Best first.
    public enum Tier: Int, Comparable, Sendable {
        case person
        case textPhrase
        case textWords
        case details
        case visual
        case partialDetails
        case unverified

        public static func < (lhs: Tier, rhs: Tier) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public enum Field: String, Sendable {
        case tag = "Tag"
        case album = "Album"
        case place = "Place"
        case description = "Description"
        case filename = "Name"
        case camera = "Camera"
        case other = "Details"
    }

    /// Lowest image/text similarity Smart Search treats as a confident visual match.
    public static let confidentSimilarity: Float = 0.175

    public let tier: Tier
    public let field: Field?
    /// Cosine similarity between the query and the photo, when Smart Search computed one.
    public let similarity: Float?

    public init(tier: Tier, field: Field? = nil, similarity: Float? = nil) {
        self.tier = tier
        self.field = field
        self.similarity = similarity
    }

    public static func percent(_ similarity: Float) -> Int {
        min(100, max(0, Int((similarity * 100).rounded())))
    }

    /// Visual matches show their similarity. Literal matches either match or they don't, so they
    /// show what matched instead of a made-up number. Unverified items show nothing.
    public var badgeText: String? {
        switch tier {
        case .person: return "Person"
        case .textPhrase, .textWords: return "Text"
        case .details, .partialDetails: return (field ?? .other).rawValue
        case .visual: return similarity.map { "\(Self.percent($0))%" }
        case .unverified: return nil
        }
    }

    public var isSmartMatch: Bool {
        tier == .visual || tier == .textPhrase || tier == .textWords
    }
}

// MARK: - Filename, Tag & Detail Matching

/// Everything written about an item that a query can match literally.
public struct SearchableDetails: Equatable, Sendable {
    public var tags: [String]
    public var albumNames: [String]
    public var places: [String]
    public var description: String?
    public var filename: String?
    public var camera: [String]

    public init(
        tags: [String] = [],
        albumNames: [String] = [],
        places: [String] = [],
        description: String? = nil,
        filename: String? = nil,
        camera: [String] = []
    ) {
        self.tags = tags
        self.albumNames = albumNames
        self.places = places
        self.description = description
        self.filename = filename
        self.camera = camera
    }

    /// Whole-word matches rank above visual matches. Partial ones ("cat" in "vacation.jpg") and
    /// camera or lens names rank below them. Returns nil when nothing matches.
    public func relevance(query: String, similarity: Float? = nil) -> SearchRelevance? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return nil }

        let fields: [(SearchRelevance.Field, [String])] = [
            (.tag, tags),
            (.album, albumNames),
            (.place, places),
            (.description, [description].compactMap { $0 }),
            (.filename, [filename].compactMap { $0 }),
        ]
        var partial: SearchRelevance.Field? = nil
        for (field, values) in fields {
            for value in values {
                let text = value.lowercased()
                guard text.contains(q) else { continue }
                if Self.containsWholeWords(q, in: text, allowPartialEnd: field == .filename && q.contains(where: \.isNumber)) {
                    return SearchRelevance(tier: .details, field: field, similarity: similarity)
                }
                if partial == nil { partial = field }
            }
        }
        if partial == nil, camera.contains(where: { $0.lowercased().contains(q) }) { partial = .camera }
        return partial.map { SearchRelevance(tier: .partialDetails, field: $0, similarity: similarity) }
    }

    /// `allowPartialEnd` lets a half-typed file number ("img_12") count as a name match.
    static func containsWholeWords(_ query: String, in text: String, allowPartialEnd: Bool = false) -> Bool {
        var from = text.startIndex
        while from < text.endIndex, let range = text.range(of: query, range: from..<text.endIndex) {
            let startsWord = range.lowerBound == text.startIndex
                || !isWordCharacter(text[text.index(before: range.lowerBound)])
            let endsWord = range.upperBound == text.endIndex || !isWordCharacter(text[range.upperBound])
            if startsWord && (endsWord || allowPartialEnd) { return true }
            from = text.index(after: range.lowerBound)
        }
        return false
    }

    private static func isWordCharacter(_ ch: Character) -> Bool { ch.isLetter || ch.isNumber }
}

// MARK: - Ranking

public enum SearchRanker {
    /// Orders candidates best match first. People matches keep the order they came in (newest first);
    /// every other tier is ordered by similarity, then by the order they came in.
    public static func rank<Element>(
        _ candidates: [(element: Element, relevance: SearchRelevance)]
    ) -> [(element: Element, relevance: SearchRelevance)] {
        candidates.enumerated().sorted { a, b in
            let ra = a.element.relevance
            let rb = b.element.relevance
            if ra.tier != rb.tier { return ra.tier < rb.tier }
            if ra.tier != .person {
                let sa = ra.similarity ?? -1
                let sb = rb.similarity ?? -1
                if sa != sb { return sa > sb }
            }
            return a.offset < b.offset
        }.map(\.element)
    }
}
