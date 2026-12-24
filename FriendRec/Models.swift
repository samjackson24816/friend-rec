import Foundation

struct Person: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var username: String
    var friendIDs: [String]
    /// When false, other people can't see who this person is friends with.
    var showsFriends: Bool
    /// A small square JPEG. Nil shows initials instead.
    var photo: Data?
}

enum Audience: Codable, Hashable {
    /// Everyone the author is friends with now, plus anyone they add later.
    case allFriends
    /// Only these friends, until the author edits the post.
    case only([String])
}

enum Reaction: CaseIterable {
    case eyes, heart

    var emoji: String { self == .eyes ? "👀" : "❤️" }
    /// Only spoken by VoiceOver, never shown.
    var spokenName: String { self == .eyes ? "Tried it" : "Loved it" }
    /// Who reacted this way.
    var people: WritableKeyPath<Recommendation, [String]> { self == .eyes ? \.triedBy : \.lovedBy }
}

struct Recommendation: Identifiable, Codable, Hashable {
    var id = UUID()
    let authorID: String
    var type: MediaType
    /// Nil for things recommended by name only, like a movie.
    var url: URL?
    var title: String
    var note: String
    var audience: Audience
    let date: Date
    /// People who tapped 👀.
    var triedBy: [String] = []
    /// People who tapped ❤️.
    var lovedBy: [String] = []
    var comments: [Comment] = []
}

struct Comment: Identifiable, Codable, Hashable {
    var id = UUID()
    let authorID: String
    let text: String
    let date: Date
}

extension Recommendation {
    /// Written by hand so posts saved before reactions and comments existed still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        authorID = try c.decode(String.self, forKey: .authorID)
        type = try c.decode(MediaType.self, forKey: .type)
        url = try c.decodeIfPresent(URL.self, forKey: .url)
        title = try c.decode(String.self, forKey: .title)
        note = try c.decode(String.self, forKey: .note)
        audience = try c.decode(Audience.self, forKey: .audience)
        date = try c.decode(Date.self, forKey: .date)
        triedBy = try c.decodeIfPresent([String].self, forKey: .triedBy) ?? []
        lovedBy = try c.decodeIfPresent([String].self, forKey: .lovedBy) ?? []
        comments = try c.decodeIfPresent([Comment].self, forKey: .comments) ?? []
    }
}

enum LinkParser {
    /// Accepts "example.com/x" as well as full web URLs. Returns nil for anything else.
    static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
        let full = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: full),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host(), host.contains("."),
              !host.hasPrefix("."), !host.hasSuffix(".")
        else { return nil }
        return url
    }
}

extension URL {
    var displayHost: String {
        let host = host() ?? absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
