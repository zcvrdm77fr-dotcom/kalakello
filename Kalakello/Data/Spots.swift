import Foundation
import CoreLocation

enum SpotKind: String, Decodable {
    case known, rapids, strait, shoal, water, other, ramp

    var title: String {
        switch self {
        case .ramp: return "Veneenlaskupaikka"
        case .known: return "Kalastuspaikka"
        case .rapids: return "Koski"
        case .strait: return "Salmi / kapea kohta"
        case .shoal: return "Matalikko"
        case .water: return "Vesistö"
        case .other: return "Paikka"
        }
    }

    var symbol: String {
        switch self {
        case .ramp: return "sailboat.fill"
        case .known: return "fish.fill"
        case .rapids: return "water.waves"
        case .strait: return "arrow.left.and.right"
        case .shoal: return "triangle.fill"
        case .water: return "drop.fill"
        case .other: return "mappin"
        }
    }

    /// Lower = more important when the map is crowded.
    var priority: Int {
        switch self {
        case .ramp: return -1
        case .known: return 0
        case .rapids: return 1
        case .strait: return 2
        case .shoal: return 3
        case .water: return 4
        case .other: return 5
        }
    }
}

/// A fishing-relevant place from OpenStreetMap (© OpenStreetMap contributors, ODbL).
struct Spot: Identifiable, Decodable, Hashable {
    let id: Int
    let la: Double
    let lo: Double
    let k: SpotKind
    let n: String?
    let a: String?
    let w: String?

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: la, longitude: lo) }
    var kind: SpotKind { k }
    var displayName: String { n ?? k.title }

    var accessNote: String? {
        switch a {
        case "fee"?: return "Maksullinen"
        case "licence"?, "permit"?: return "Vaatii luvan"
        case "members_only"?: return "Vain jäsenille"
        default: return nil
        }
    }

    var websiteURL: URL? {
        guard let w = w, let url = URL(string: w), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
        return url
    }
}

enum SpotStore {
    static let all: [Spot] = load("spots") + load("ramps")

    private static func load(_ file: String) -> [Spot] {
        guard let url = Bundle.main.url(forResource: file, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let spots = try? JSONDecoder().decode([Spot].self, from: data) else { return [] }
        return spots
    }

    /// One representative per screen cell. Panning and zooming expose the other points.
    static func visible(in center: CLLocationCoordinate2D, height: Double, width: Double,
                        fishing: Bool, ramps: Bool) -> [Spot] {
        guard height > 0, width > 0, fishing || ramps else { return [] }
        var cells = [Int: Spot]()
        for spot in all {
            guard spot.k == .ramp ? ramps : fishing else { continue }
            let x = (spot.lo - center.longitude) / width + 0.5
            let y = (spot.la - center.latitude) / height + 0.5
            guard (0..<1).contains(x), (0..<1).contains(y) else { continue }
            let key = Int(y * 14) * 9 + Int(x * 9)
            if let other = cells[key], other.k.priority <= spot.k.priority { continue }
            cells[key] = spot
        }
        return cells.values.sorted { $0.id < $1.id }
    }

    static func search(_ text: String, limit: Int) -> [Spot] {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return [] }
        let hits = all.filter { spot in
            guard let n = spot.n else { return false }
            return n.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        let sorted = hits.sorted { a, b in
            a.k.priority != b.k.priority ? a.k.priority < b.k.priority : (a.n ?? "") < (b.n ?? "")
        }
        return Array(sorted.prefix(limit))
    }
}
