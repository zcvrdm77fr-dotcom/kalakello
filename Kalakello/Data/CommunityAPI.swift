import Foundation

/// The app only reads the public feed. Account actions stay on the first-party website.
struct PublicCatch: Decodable, Identifiable {
    let id: Int
    let username: String
    let caption: String?
    let species: String?
    let weightKg: Double?
    let lengthCm: Double?
    let lure: String?
    let imageUrl: String
    let likeCount: Int
    let commentCount: Int
    let pinned: Bool?
    let expiresAt: Double?

    var image: URL? {
        guard imageUrl.hasPrefix("/uploads/") else { return nil }
        return URL(string: "https://api.fastfishin.com" + imageUrl)
    }
}

enum CommunityAPI {
    private struct ResultPage: Decodable { let posts: [PublicCatch] }
    static func latest() async throws -> [PublicCatch] {
        let url = URL(string: "https://api.fastfishin.com/api/posts?limit=30")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpShouldHandleCookies = false
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(ResultPage.self, from: data).posts
    }
}
