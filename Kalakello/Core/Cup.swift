import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct CupUser: Decodable {
    let id: Int
    let username: String
}
struct CupLogin: Decodable { let user: CupUser? }
struct CupID: Decodable { let id: Int }
struct CupStatus: Decodable { let recovery: String? }
struct CupList: Decodable {
    let items: [CupSummary]
    let maxKg: [String:Double]
    let species: [String]
}

struct CupSummary: Decodable, Identifiable {
    let id: Int
    let name: String
    let host: String
    let members: Int
    let species: String
    let metric: String
    let created: Double
    let ends: Double
    let joined: Bool?
    var start: Date { Date(timeIntervalSince1970: created/1000) }
    var end: Date { Date(timeIntervalSince1970: ends/1000) }
    var rules: String { (species.isEmpty ? "Kaikki lajit" : species) + (metric == "weight" ? " · painavin" : " · pisin") }
}

struct CupBoard: Decodable {
    let id: Int
    let name: String
    let owner: Int
    let me: Int
    let invite: String
    let species: String
    let metric: String
    let created: Double
    let ends: Double
    let now: Double
    let players: [Player]
    let catches: [Entry]
    struct Player: Decodable, Identifiable {
        let id: Int
        let username: String
        let best: Entry?
        let count: Int
        let rank: Int?
    }
    struct Entry: Decodable, Identifiable {
        let id: Int
        let user: Int
        let species: String
        let mm: Int?
        let grams: Int?
        let created: Double
        let image: String?
        let hasPhoto: Int?
        let photoExpires: Double?
        let photoPinned: Int?
    }
}

struct CupPost: Decodable, Identifiable {
    let id: Int
    let species: String
    let kg: Double?
    let cm: Double?
}

enum CupRules {
    static func invite(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let token: String
        if let url = URLComponents(string: text), url.scheme == "https",
           url.host == "fastfishin.com", url.user == nil, url.password == nil, url.port == nil,
           ["/kisa", "/kisa/", "/kisa/index.html", "/kisa/omat.html"].contains(url.path),
           let part = url.fragment { token = part }
        else { token = text }
        return token.range(of: "^[a-f0-9]{32}$", options: .regularExpression) == nil ? nil : token
    }

    static func measure(_ raw: String, digits: Int, maximum: Double) -> Double? {
        let s = raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard s.range(of: "^[0-9]+(\\.[0-9]{1,\(digits)})?$", options: .regularExpression) != nil,
              let n = Double(s), n > 0, n <= maximum else { return nil }
        return n
    }
}

struct CupProblem: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private final class CupTransport: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// First-party FastFishin client. Session cookies are kept by URLSession, passwords are never saved.
enum CupAPI {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 22
        return URLSession(configuration: config, delegate: CupTransport(), delegateQueue: nil)
    }()

    static func request(_ path: String, params: [String:Any]? = nil,
                        photo: Data? = nil, delete: Bool = false) throws -> URLRequest {
        let url = URL(string: "https://api.fastfishin.com/api/" + path)!
        var request = URLRequest(url: url)
        request.setValue("https://fastfishin.com", forHTTPHeaderField: "Origin")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpMethod = delete ? "DELETE" : params == nil ? "GET" : "POST"
        if let params {
            if let photo {
                let key = "fastfishing-" + UUID().uuidString
                var data = Data()
                for field in ["species", "cm", "kg"] {
                    if let value = params[field] {
                        data.append(Data("--\(key)\r\nContent-Disposition: form-data; name=\"\(field)\"\r\n\r\n\(value)\r\n".utf8))
                    }
                }
                data.append(Data("--\(key)\r\nContent-Disposition: form-data; name=\"image\"; filename=\"saalis.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8))
                data.append(photo)
                data.append(Data("\r\n--\(key)--\r\n".utf8))
                request.httpBody = data
                request.setValue("multipart/form-data; boundary=\(key)", forHTTPHeaderField: "Content-Type")
            } else {
                request.httpBody = try JSONSerialization.data(withJSONObject: params)
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        return request
    }

    private static func send(_ request: URLRequest) async throws -> Data {
        let (data, reply) = try await session.data(for: request)
        guard let http = reply as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let object = try? JSONSerialization.jsonObject(with: data) as? [String:Any]
            throw CupProblem(message: object?["error"] as? String ?? "Yhteys Kalakisaan epäonnistui.")
        }
        return data
    }

    static func call<T: Decodable>(_ path: String, params: [String:Any]? = nil,
                                   photo: Data? = nil, delete: Bool = false) async throws -> T {
        let data = try await send(request(path, params: params, photo: photo, delete: delete))
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func picture(cup: Int, entry: CupBoard.Entry) async throws -> Data {
        if entry.hasPhoto == 1 {
            var req = try request("competitions/\(cup)/catches/\(entry.id)/photo")
            req.setValue("image/jpeg", forHTTPHeaderField: "Accept")
            return try await send(req)
        }
        guard let file = entry.image, file.range(of: "^[a-f0-9]{32}\\.jpg$", options: .regularExpression) != nil
        else { throw CupProblem(message: "Kuva on poistunut.") }
        return try await send(URLRequest(url: URL(string: "https://api.fastfishin.com/uploads/" + file)!))
    }
}
