import Foundation

enum MediaType: String, Codable, CaseIterable, Identifiable {
    case article, video, podcast, movie, show, book, music, game, other

    var id: Self { self }

    var label: String {
        switch self {
        case .show: "TV Show"
        default: rawValue.capitalized
        }
    }

    var icon: String {
        switch self {
        case .article: "doc.text"
        case .video: "play.rectangle"
        case .podcast: "mic"
        case .movie: "film"
        case .show: "tv"
        case .book: "book"
        case .music: "music.note"
        case .game: "gamecontroller"
        case .other: "square.grid.2x2"
        }
    }

    /// Best guess from the address alone. Unknown sites count as articles.
    static func guess(from url: URL) -> MediaType {
        let host = (url.host() ?? "").lowercased()
        let path = url.path(percentEncoded: false).lowercased()

        func on(_ domains: String...) -> Bool {
            domains.contains { host == $0 || host.hasSuffix("." + $0) }
        }

        if on("music.youtube.com", "music.apple.com", "soundcloud.com", "bandcamp.com", "tidal.com") { return .music }
        if on("youtube.com", "youtu.be", "vimeo.com", "tiktok.com", "twitch.tv") { return .video }
        if on("spotify.com") {
            return path.contains("/episode/") || path.contains("/show/") ? .podcast : .music
        }
        if on("podcasts.apple.com", "overcast.fm", "pca.st", "pocketcasts.com", "castro.fm") { return .podcast }
        if on("letterboxd.com", "imdb.com", "rottentomatoes.com", "themoviedb.org") {
            return path.hasPrefix("/tv/") ? .show : .movie
        }
        if on("tv.apple.com") { return path.contains("/movie/") ? .movie : .show }
        if on("goodreads.com", "books.apple.com", "bookshop.org", "audible.com", "thestorygraph.com",
              "openlibrary.org", "books.google.com") { return .book }
        if on("store.steampowered.com", "itch.io", "gog.com", "store.playstation.com") { return .game }
        if on("wikipedia.org") { return guess(fromWikipediaPath: path) }
        return .article
    }

    /// Wikipedia often puts the kind of work in the title, as in "Arrival_(film)".
    private static func guess(fromWikipediaPath path: String) -> MediaType {
        guard path.hasSuffix(")"), let open = path.lastIndex(of: "(") else { return .article }
        let hint = path[open...]
        if hint.contains("film") { return .movie }
        if hint.contains("tv_series") { return .show }
        if hint.contains("novel") || hint.contains("book") { return .book }
        if hint.contains("video_game") { return .game }
        if hint.contains("album") || hint.contains("song") { return .music }
        return .article
    }
}
