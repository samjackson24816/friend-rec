import Foundation

/// Made-up people and posts so the app can be tried without a backend.
enum SampleData {
    static let people = [
        Person(id: "me", name: "You", username: "you", friendIDs: ["maya", "leo", "priya"], showsFriends: true),
        Person(id: "maya", name: "Maya Torres", username: "maya", friendIDs: ["me", "leo", "jonah"], showsFriends: true),
        Person(id: "leo", name: "Leo Park", username: "leop", friendIDs: ["me", "maya"], showsFriends: false),
        Person(id: "priya", name: "Priya Nair", username: "priyan", friendIDs: ["me", "jonah"], showsFriends: true),
        Person(id: "jonah", name: "Jonah Reed", username: "jonah", friendIDs: ["maya", "priya"], showsFriends: true),
        Person(id: "elise", name: "Elise Martin", username: "elisem", friendIDs: [], showsFriends: false),
    ]

    static let incoming = ["jonah"]

    static var recommendations: [Recommendation] {
        [
            rec("maya", .movie, nil, "Spirited Away",
                "Rewatched it last night and the train scene still gets me. Watch it on the biggest screen you can.",
                .allFriends, hoursAgo: 2,
                triedBy: ["leo"], comments: [("leo", "The soot sprites are the best part.", 1)]),
            rec("leo", .book, "https://en.wikipedia.org/wiki/Project_Hail_Mary", "Project Hail Mary",
                "You like problem-solving stories, and this is one long, funny one. Go in without reading the blurb.",
                .only(["me"]), hoursAgo: 9),
            rec("priya", .podcast, "https://99percentinvisible.org", "99% Invisible",
                """
                Great for walks. Every episode makes me notice something I'd been ignoring, like curb cuts, \
                revolving doors or the little flags cities design for themselves.

                Start anywhere, the episodes stand alone. If you only try one, pick a topic you're sure is boring. \
                Those are always the ones I end up telling people about at dinner.

                The host's voice is also very calming, so it works for falling asleep too. I mean that as a compliment.
                """,
                .allFriends, hoursAgo: 30),
            rec("jonah", .game, "https://en.wikipedia.org/wiki/Outer_Wilds", "Outer Wilds",
                "The best sense of discovery I've had in a game. Don't look anything up.",
                .allFriends, hoursAgo: 72),
            rec("elise", .music, "https://en.wikipedia.org/wiki/In_Rainbows", "In Rainbows",
                "Headphones on, start to finish.",
                .allFriends, hoursAgo: 100),
            rec("me", .show, "https://en.wikipedia.org/wiki/The_Bear_(TV_series)", "The Bear",
                "Stressful in the best way. Stick with it through episode seven.",
                .allFriends, hoursAgo: 50,
                triedBy: ["maya", "priya"], comments: [("maya", "Episode seven! I had to take a walk after.", 20)]),
        ]
    }

    private static func rec(_ author: String, _ type: MediaType, _ url: String?, _ title: String, _ note: String,
                            _ audience: Audience, hoursAgo: Double,
                            triedBy: [String] = [],
                            comments: [(author: String, text: String, hoursAgo: Double)] = []) -> Recommendation {
        Recommendation(authorID: author, type: type, url: url.flatMap(URL.init(string:)), title: title, note: note,
                       audience: audience, date: .now.addingTimeInterval(-hoursAgo * 3600), triedBy: triedBy,
                       comments: comments.map {
                           Comment(authorID: $0.author, text: $0.text,
                                   date: .now.addingTimeInterval(-$0.hoursAgo * 3600))
                       })
    }
}
