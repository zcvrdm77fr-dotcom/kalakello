import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct GeoPoint: Equatable, Codable, Hashable {
    let lat: Double
    let lon: Double
}

struct SeaGrid: Decodable {
    let columnNames: [String]
    let rows: [[Double?]]
    struct Envelope: Decodable { let table: SeaGrid }
    struct Segment {
        let start: GeoPoint
        let end: GeoPoint
    }

    /// Convert signed elevations to metres below the reference level. Do not contour land.
    static func depth(_ elevation: Double?) -> Double? {
        guard let h = elevation, h >= -500, h < 0 else { return nil }
        return -h
    }

    /// Marching squares on adjacent cells of the EMODnet 2024 DTM.
    func contours(step: Int = 1) throws -> [Int:[Segment]] {
        guard columnNames == ["latitude", "longitude", "elevation"],
              !rows.isEmpty, rows.count <= 100000, rows.allSatisfy({ $0.count == 3 }),
              let width = rows.firstIndex(where: { $0[0] != rows[0][0] }), width >= 2,
              rows.count % width == 0 else { throw ForecastError.invalidData }
        let spacing = Double(step)/960
        let levels = [2, 5, 10, 15, 20, 30, 40, 50, 75, 100, 150, 200]
        var result = [Int:[Segment]]()
        for i in rows.indices where i > width && i % width != 0 {
            let square = [rows[i-width-1], rows[i-width], rows[i], rows[i-1]]
            let z = square.compactMap { Self.depth($0[2]) }
            guard z.count == 4, let lo = z.min(), let hi = z.max(), lo < hi else { continue }
            let p = square.compactMap { row -> GeoPoint? in
                guard let lat = row[0], let lon = row[1], isValidCoordinate(lat, lon) else { return nil }
                return GeoPoint(lat: lat, lon: lon)
            }
            guard p.count == 4, p[0].lat == p[1].lat, p[2].lat == p[3].lat,
                  p[0].lon == p[3].lon, p[1].lon == p[2].lon,
                  abs(abs(p[1].lon-p[0].lon)-spacing) < 0.000001,
                  abs(abs(p[3].lat-p[0].lat)-spacing) < 0.000001 else { continue }
            for level in levels where Double(level) > lo && Double(level) <= hi {
                let v = Double(level)
                var hits = [GeoPoint]()
                for j in 0..<4 {
                    let k = (j+1)%4
                    guard (z[j] < v) != (z[k] < v) else { continue }
                    let f = (v-z[j])/(z[k]-z[j])
                    hits.append(GeoPoint(lat: p[j].lat+f*(p[k].lat-p[j].lat),
                                         lon: p[j].lon+f*(p[k].lon-p[j].lon)))
                }
                if hits.count == 4 && (z[0]-v)*(z[2]-v) < (z[1]-v)*(z[3]-v) {
                    let first = hits.removeFirst()
                    hits.append(first)
                }
                for j in stride(from: 1, to: hits.count, by: 2) where hits[j-1] != hits[j] {
                    result[level, default: []].append(Segment(start: hits[j-1], end: hits[j]))
                }
            }
        }
        return result
    }
}

enum DepthLayer: String, CaseIterable, Identifiable {
    case sea = "Meri", lake = "Järvet"
    var id: String { rawValue }
    var wms: String {
        self == .sea ? "https://ows.emodnet-bathymetry.eu/wms" : "https://paikkatiedot.ymparisto.fi/geoserver/inspire_el/wms"
    }
    var caption: String {
        self == .sea ? "EMODnet DTM 2024 · EU · CC BY 4.0" : "Suomen ympäristökeskus · CC BY 4.0"
    }

    func tile(x: Int, y: Int, z: Int) -> URL {
        let m = 20037508.342789244
        let span = 2*m / pow(2, Double(z))
        let west = Double(x)*span-m, north = m-Double(y)*span
        let box = "\(west),\(north-span),\(west+span),\(north)"
        let layers = self == .sea ? "emodnet:contours" : "EL.ContourLine,EL.SpotElevation"
        return URL(string: "\(wms)?service=WMS&version=1.1.1&request=GetMap&srs=EPSG:3857&layers=\(layers)&styles=&format=image/png&transparent=true&width=256&height=256&bbox=\(box)")!
    }

    func sample(_ p: GeoPoint) async throws -> String? {
        let layer = self == .sea ? "emodnet:mean" : "EL.Syvyysalue"
        let box = "\(p.lon-0.004),\(p.lat-0.004),\(p.lon+0.004),\(p.lat+0.004)"
        let target = "\(wms)?service=WMS&version=1.1.1&request=GetFeatureInfo&srs=EPSG:4326&layers=\(layer)&query_layers=\(layer)&styles=&format=image/png&info_format=application/json&feature_count=1&bbox=\(box)&width=101&height=101&x=50&y=50"
        let data = try await Self.fetch(target)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String:Any],
              let features = obj["features"] as? [[String:Any]] else { throw ForecastError.invalidData }
        guard let properties = features.first?["properties"] as? [String:Any] else { return nil }
        if self == .sea {
            guard let m = SeaGrid.depth(properties["Depth"] as? Double) else { return nil }
            return "≈ " + String(format: "%.1f", m).replacingOccurrences(of: ".", with: ",") + " m"
        }
        guard let interval = properties["syvyysvali_m"] as? String else { return nil }
        return Self.band(interval)
    }

    static func band(_ text: String) -> String? {
        let value = text.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "–", with: "-")
        let parts = (value.hasSuffix("m") ? String(value.dropLast()) : value).components(separatedBy: "-")
        guard parts.count == 2, let low = Double(parts[0]), let high = Double(parts[1]),
              low >= 0, low < high, high <= 500 else { return nil }
        return parts.joined(separator: "–").replacingOccurrences(of: ".", with: ",") + " m"
    }

    static func lines(at p: GeoPoint, height: Double, width: Double) async throws -> [Int:[SeaGrid.Segment]] {
        guard height > 0, width > 0, height <= 0.36, width <= 0.6 else { return [:] }
        let step = max(1, Int(ceil(sqrt(height*width*960*960/36000))))
        func range(_ mid: Double, _ delta: Double) -> String {
            let half = delta * 0.55 + Double(step)/960
            return String(format: "%%5B(%.5f):%d:(%.5f)%%5D", locale: Locale(identifier: "en_US_POSIX"), mid-half, step, mid+half)
        }
        let target = "https://erddap.emodnet.eu/erddap/griddap/bathymetry_dtm_2024.json?elevation" +
            range(p.lat, height) + range(p.lon, width)
        let data = try await fetch(target)
        try Task.checkCancellation()
        return try JSONDecoder().decode(SeaGrid.Envelope.self, from: data).table.contours(step: step)
    }

    private static func fetch(_ target: String) async throws -> Data {
        guard let url = URL(string: target) else { throw ForecastError.invalidLocation }
        let (data, reply) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15))
        guard (reply as? HTTPURLResponse)?.statusCode == 200, data.count < 8_000_000 else { throw ForecastError.unavailable }
        return data
    }
}
