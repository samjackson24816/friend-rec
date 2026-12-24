import Foundation
import LinkPresentation

enum PageTitle {
    static func fetch(for url: URL) async -> String? {
        if let title = await youTubeTitle(for: url) { return title }
        return try? await LPMetadataProvider().startFetchingMetadata(for: url).title
    }

    /// LinkPresentation can return the channel name for YouTube videos, so ask YouTube itself.
    private static func youTubeTitle(for url: URL) async -> String? {
        struct Response: Decodable { let title: String }

        let host = (url.host() ?? "").lowercased()
        guard ["youtube.com", "youtu.be"].contains(where: { host == $0 || host.hasSuffix("." + $0) }) else { return nil }
        var endpoint = URLComponents(string: "https://www.youtube.com/oembed")!
        endpoint.queryItems = [URLQueryItem(name: "url", value: url.absoluteString),
                               URLQueryItem(name: "format", value: "json")]
        guard let request = endpoint.url,
              let (data, _) = try? await URLSession.shared.data(from: request) else { return nil }
        return try? JSONDecoder().decode(Response.self, from: data).title
    }
}
