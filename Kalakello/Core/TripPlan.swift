import Foundation

struct TripDay: Identifiable {
    let date: Date
    let hours: [HourPoint]
    let best: RankedWindow?
    let sun: SunDay?
    var id: Date { date }
}

enum TripPlan {
    static func days(_ forecast: Forecast, now: Date, species: Species, duration: Int, period: DayPeriod) -> [TripDay] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = forecast.timeZone
        let upcoming = forecast.hours.filter { $0.timestamp >= now }
        let groups = Dictionary(grouping: upcoming) { calendar.startOfDay(for: $0.timestamp) }
        return groups.keys.sorted().prefix(7).map { day in
            let hours = (groups[day] ?? []).sorted { $0.timestamp < $1.timestamp }
            let best = WindowRanker.rank(hours, species: species, windowHours: duration,
                                         limit: 1, period: period).first
            let sun = forecast.sun.first { calendar.isDate($0.start, inSameDayAs: day) }
            return TripDay(date: day, hours: hours, best: best, sun: sun)
        }
    }

    static func compass(_ degrees: Double?) -> String {
        guard let d = degrees, d.isFinite, (0...360).contains(d) else { return "–" }
        return ["P", "Ko", "I", "Ka", "E", "Lo", "L", "Lu"][Int((d / 45).rounded()) % 8]
    }

    static func reminderTime(for start: Date, lead: Int, now: Date) -> Date? {
        let fire = start.addingTimeInterval(-Double(lead) * 60)
        return fire.timeIntervalSince(now) >= 5 ? fire : nil
    }
}
