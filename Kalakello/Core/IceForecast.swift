import Foundation

enum WinterFish: String, CaseIterable, Identifiable {
    case perch = "Ahven", pike = "Hauki", zander = "Kuha", whitefish = "Siika", burbot = "Made"
    var id: String { rawValue }
    var weights: [Int] {
        switch self {
        case .perch: return [15,7,-16]
        case .zander: return [0,18,5]
        case .pike: return [9,13,-10]
        case .whitefish: return [14,3,-13]
        case .burbot: return [-16,7,19]
        }
    }
    var tip: String {
        switch self {
        case .perch: return "Kokeile tasapainopilkkiä penkan reunalla. Pidennä taukoa ja vaihda tarvittaessa pieneen morriin."
        case .zander: return "Kokeile hämärällä maltillisia nostoja pohjan lähellä. Anna vieheen pysähtyä nostojen välillä."
        case .pike: return "Kokeile suurta tasapainopilkkiä kasvillisuuden reunalla. Käytä hampaita kestävää peruketta."
        case .whitefish: return "Laske pieni morri hiekkapohjan tuntumaan. Liikuta sitä kevyesti ja tarkkaile siimaa."
        case .burbot: return "Kokeile illan pimetessä pohjaa vasten koputeltavaa madekoukkua ja pidä välillä taukoja."
        }
    }
}

/// The FastFishing winter model compares fishing conditions only. It never predicts ice strength.
struct IceForecast {
    struct Slot: Identifiable {
        let point: HourPoint
        let score: Int
        var id: Date { point.timestamp }
    }
    let hours: [Slot]
    var best: Slot? {
        var top: Slot?
        var bestSum = -1
        for (a,b) in zip(hours, hours.dropFirst()) where b.id.timeIntervalSince(a.id) == 3600 {
            let sum = a.score+b.score
            if sum > bestSum {
                bestSum = sum
                top = Slot(point: a.point, score: (sum+1)/2)
            }
        }
        return top
    }

    init(forecast: Forecast, fish: WinterFish, now: Date) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = forecast.timeZone
        let indexed = Dictionary(forecast.hours.map { ($0.timestamp, $0) }, uniquingKeysWith: { first,_ in first })
        var slots = [Slot]()
        for h in forecast.hours.sorted(by: { $0.timestamp < $1.timestamp }) {
            guard h.timestamp > now.addingTimeInterval(-3600), h.timestamp <= now.addingTimeInterval(43200),
                  (850...1100).contains(h.pressure), (-60...45).contains(h.temp),
                  (0...80).contains(h.wind), (0...100).contains(h.cloud) else { continue }
            var points = 52
            if let sun = forecast.sun.first(where: { calendar.isDate(h.timestamp, inSameDayAs: $0.start) }),
               let rise = sun.sunrise, let set = sun.sunset, rise < set {
                let twilight = min(abs(h.timestamp.timeIntervalSince(rise)), abs(h.timestamp.timeIntervalSince(set))) <= 3600
                let phase = twilight ? 1 : (h.timestamp > rise && h.timestamp < set ? 0 : 2)
                points += fish.weights[phase]
                if phase == 0 && h.cloud >= 75 { points += (fish == .zander || fish == .burbot) ? 5 : -3 }
            }
            if let old = indexed[h.timestamp.addingTimeInterval(-10800)] {
                let dp = h.pressure - old.pressure, dt = abs(h.temp - old.temp)
                if (850...1100).contains(old.pressure) {
                    points += abs(dp) >= 4 ? -12 : (abs(dp) < 1 ? 9 : (dp > 0 ? 5 : -4))
                }
                if (-60...45).contains(old.temp) { points += dt >= 6 ? -6 : (dt <= 2 ? 3 : 0) }
            }
            points += (1000...1030).contains(h.pressure) ? 4 : -2
            points += h.temp < -20 ? -10 : (h.temp < -12 ? -4 : 2)
            points += h.wind < 4 ? 6 : (h.wind >= 9 ? -12 : -2)
            slots.append(Slot(point: h, score: min(100, max(0, points))))
        }
        hours = (slots.first?.id ?? .distantFuture) <= now.addingTimeInterval(3600) ? slots : []
    }
}
