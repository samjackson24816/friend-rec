import Foundation
import Observation

/// Local stand-in for a backend. Everything lives in one JSON file on the device.
@Observable
final class Store {
    static let myID = "me"

    private struct Snapshot: Codable {
        var people: [Person]
        var recommendations: [Recommendation]
        /// Posts I archived. Only I know about it. Optional so older saved data still loads.
        var archivedIDs: Set<UUID>?
        /// People who asked to be my friend, and people I asked, oldest first. Optional for the same reason.
        var incoming: [String]?
        var outgoing: [String]?
        var hasChosenUsername: Bool?
    }

    private var data: Snapshot { didSet { save() } }
    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL = .documentsDirectory.appending(path: "friendrec.json")) {
        self.fileURL = fileURL
        if let saved = try? Data(contentsOf: fileURL),
           let snapshot = try? JSONDecoder().decode(Snapshot.self, from: saved) {
            data = snapshot
        } else {
            data = Self.sample
        }
    }

    private static var sample: Snapshot {
        Snapshot(people: SampleData.people, recommendations: SampleData.recommendations, incoming: SampleData.incoming)
    }

    private func save() {
        do {
            try JSONEncoder().encode(data).write(to: fileURL, options: .atomic)
        } catch {
            print("Could not save: \(error)")
        }
    }

    func resetToSampleData() { data = Self.sample }

    // MARK: People

    var me: Person { person(Self.myID)! }
    var friends: [Person] { people(me.friendIDs) }

    /// People who aren't friends yet, by name or the start of a username. Nobody can list everyone.
    func search(_ text: String) -> [Person] {
        let term = Self.cleanUsername(text)
        guard term.count >= 2 else { return [] }
        return data.people
            .filter { $0.id != Self.myID && !isFriend($0.id) }
            .filter { $0.username.hasPrefix(term) || $0.name.lowercased().contains(term) }
            .sorted { $0.name < $1.name }
    }

    func person(_ id: String) -> Person? { data.people.first { $0.id == id } }

    func people(_ ids: [String]) -> [Person] {
        ids.compactMap(person).sorted { $0.name < $1.name }
    }

    func isFriend(_ id: String) -> Bool { me.friendIDs.contains(id) }

    /// Nil when their list is private: even the mutual count would reveal part of it.
    func friendCounts(of id: String) -> (total: Int, mutual: Int)? {
        guard let person = person(id), person.showsFriends else { return nil }
        return (person.friendIDs.count, person.friendIDs.filter(isFriend).count)
    }

    var incoming: [String] { data.incoming ?? [] }
    var outgoing: [String] { data.outgoing ?? [] }

    /// Asks to be friends. If they already asked me, this accepts.
    func requestFriend(_ id: String) {
        guard id != Self.myID, person(id) != nil, !isFriend(id), !outgoing.contains(id) else { return }
        if incoming.contains(id) { acceptFriend(id) } else { data.outgoing = outgoing + [id] }
    }

    func acceptFriend(_ id: String) {
        guard incoming.contains(id) else { return }
        declineRequest(id)
        cancelRequest(id)
        update(Self.myID) { $0.friendIDs.append(id) }
        update(id) { $0.friendIDs.append(Self.myID) }
    }

    func declineRequest(_ id: String) { data.incoming = incoming.filter { $0 != id } }
    func cancelRequest(_ id: String) { data.outgoing = outgoing.filter { $0 != id } }

    func removeFriend(_ id: String) {
        update(Self.myID) { $0.friendIDs.removeAll { $0 == id } }
        update(id) { $0.friendIDs.removeAll { $0 == Self.myID } }
    }

    func setShowsFriends(_ value: Bool) { update(Self.myID) { $0.showsFriends = value } }

    static func cleanUsername(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed.hasPrefix("@") ? String(trimmed.dropFirst()) : trimmed
    }

    /// Why I can't use this username, or nil when it's fine.
    func usernameProblem(_ text: String) -> String? {
        let username = Self.cleanUsername(text)
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789._")
        if !username.allSatisfy(allowed.contains) { return "Use only letters, numbers, periods and underscores." }
        if !(3...20).contains(username.count) { return "Use 3 to 20 characters." }
        if data.people.contains(where: { $0.id != Self.myID && $0.username == username }) {
            return "@\(username) is taken."
        }
        return nil
    }

    var hasChosenUsername: Bool { data.hasChosenUsername ?? false }

    func chooseUsername(_ username: String) {
        guard usernameProblem(username) == nil else { return }
        update(Self.myID) { $0.username = Self.cleanUsername(username) }
        data.hasChosenUsername = true
    }

    func updateProfile(name: String, username: String, photo: Data?) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, usernameProblem(username) == nil else { return }
        update(Self.myID) {
            $0.name = name
            $0.username = Self.cleanUsername(username)
            $0.photo = photo
        }
    }

    private func update(_ id: String, _ change: (inout Person) -> Void) {
        guard let index = data.people.firstIndex(where: { $0.id == id }) else { return }
        change(&data.people[index])
    }

    // MARK: Recommendations

    var forMe: [Recommendation] { fromOthers.filter { !isArchived($0.id) } }
    var archived: [Recommendation] { fromOthers.filter { isArchived($0.id) } }

    private var fromOthers: [Recommendation] {
        newestFirst { $0.authorID != Self.myID && canSee($0, viewerID: Self.myID) }
    }

    func isArchived(_ recID: UUID) -> Bool { data.archivedIDs?.contains(recID) ?? false }

    func toggleArchived(_ rec: Recommendation) {
        guard rec.authorID != Self.myID else { return }
        data.archivedIDs = (data.archivedIDs ?? []).symmetricDifference([rec.id])
    }

    var mine: [Recommendation] { newestFirst { $0.authorID == Self.myID } }

    func recommendations(from authorID: String, visibleTo viewerID: String) -> [Recommendation] {
        newestFirst { $0.authorID == authorID && canSee($0, viewerID: viewerID) }
    }

    /// The one visibility rule. "All friends" checks the current friend list, so new friends
    /// also see older posts, and removed friends stop seeing everything.
    func canSee(_ rec: Recommendation, viewerID: String) -> Bool {
        if rec.authorID == viewerID { return true }
        guard let author = person(rec.authorID), author.friendIDs.contains(viewerID) else { return false }
        switch rec.audience {
        case .allFriends: return true
        case .only(let ids): return ids.contains(viewerID)
        }
    }

    func post(type: MediaType, url: URL?, title: String, note: String, audience: Audience) {
        data.recommendations.append(Recommendation(
            authorID: Self.myID, type: type, url: url, title: title, note: note, audience: audience, date: .now))
    }

    /// Keeps the date, comments and reactions. Anyone dropped from the audience stops seeing it.
    func edit(_ recID: UUID, type: MediaType, url: URL?, title: String, note: String, audience: Audience) {
        update(recID) { rec in
            guard rec.authorID == Self.myID else { return }
            rec.type = type
            rec.url = url
            rec.title = title
            rec.note = note
            rec.audience = audience
        }
    }

    func delete(_ rec: Recommendation) {
        data.recommendations.removeAll { $0.id == rec.id }
    }

    /// Nil when it was deleted or the viewer can't see it (any more).
    func recommendation(_ id: UUID, visibleTo viewerID: String) -> Recommendation? {
        data.recommendations.first { $0.id == id && canSee($0, viewerID: viewerID) }
    }

    // MARK: Reactions and comments. Anyone who can see a post can see and add these.

    func toggle(_ reaction: Reaction, on recID: UUID) {
        update(recID) { rec in
            guard rec.authorID != Self.myID else { return }
            if rec[keyPath: reaction.people].contains(Self.myID) {
                rec[keyPath: reaction.people].removeAll { $0 == Self.myID }
            } else {
                rec[keyPath: reaction.people].append(Self.myID)
            }
        }
    }

    func addComment(_ text: String, to recID: UUID) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        update(recID) { $0.comments.append(Comment(authorID: Self.myID, text: trimmed, date: .now)) }
    }

    /// You can delete your own comments, and any comment on your own post.
    func canDelete(_ comment: Comment, on rec: Recommendation) -> Bool {
        comment.authorID == Self.myID || rec.authorID == Self.myID
    }

    func delete(_ comment: Comment, from recID: UUID) {
        update(recID) { rec in
            guard canDelete(comment, on: rec) else { return }
            rec.comments.removeAll { $0.id == comment.id }
        }
    }

    private func update(_ recID: UUID, _ change: (inout Recommendation) -> Void) {
        guard var rec = recommendation(recID, visibleTo: Self.myID),
              let index = data.recommendations.firstIndex(where: { $0.id == recID }) else { return }
        change(&rec)
        data.recommendations[index] = rec
    }

    private func newestFirst(_ include: (Recommendation) -> Bool) -> [Recommendation] {
        data.recommendations.filter(include).sorted { $0.date > $1.date }
    }
}
