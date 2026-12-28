import XCTest
@testable import Kalakello

final class TripPlanTests: XCTestCase {
    let midnight = Date(timeIntervalSince1970: 1_735_689_600)

    private func forecast(_ hours: [Int], zone: String = "UTC") -> Forecast {
        let points = hours.map { h in
            HourPoint(timestamp: midnight.addingTimeInterval(Double(h) * 3600),
                      temp: 12, pressure: 1011, wind: 3, cloud: 50, pressure6hAgo: 1012,
                      hour: h % 24, light: .day)
        }
        return Forecast(timezoneID: zone, hours: points, sun: [], fetchedAt: midnight)
    }

    func testTimeZoneAndNoCrossMidnight() {
        let f = forecast([21, 22, 23], zone: "Europe/Helsinki")
        let days = TripPlan.days(f, now: midnight, species: .kuha, duration: 2, period: .all)
        XCTAssertEqual(days.map { $0.hours.count }, [1, 2])
        XCTAssertNil(days.first?.best)
        XCTAssertEqual(days.last?.best?.start, f.hours[1].timestamp)
    }

    func testNoPartialPastOrGaps() {
        let f = forecast([5, 6, 8, 10, 11, 12])
        let days = TripPlan.days(f, now: f.hours[0].timestamp.addingTimeInterval(1),
                                species: .hauki, duration: 2, period: .morning)
        XCTAssertEqual(days.first?.hours.count, 5)
        XCTAssertEqual(days.first?.best?.start, f.hours[3].timestamp)
    }

    func testWeekLimitAndEmptyResult() {
        let week = TripPlan.days(forecast(Array(0..<216)), now: midnight, species: .ahven, duration: 1, period: .day)
        XCTAssertEqual(week.count, 7)
        XCTAssertTrue(TripPlan.days(forecast([]), now: midnight, species: .ahven, duration: 1, period: .day).isEmpty)
    }

    func testCompass() {
        XCTAssertEqual([0.0,45,90,135,180,225,270,315,359,360].map { TripPlan.compass($0) },
                       ["P","Ko","I","Ka","E","Lo","L","Lu","P","P"])
        XCTAssertEqual(TripPlan.compass(nil), "–")
        XCTAssertEqual(TripPlan.compass(.nan), "–")
    }

    func testLateReminderSkipped() {
        let start = midnight.addingTimeInterval(3600)
        XCTAssertNil(TripPlan.reminderTime(for: start, lead: 60, now: midnight))
        XCTAssertNil(TripPlan.reminderTime(for: start, lead: 120, now: midnight))
        XCTAssertEqual(TripPlan.reminderTime(for: start, lead: 45, now: midnight), midnight.addingTimeInterval(900))
    }

    func testWeatherExtrasAndGaps() throws {
        let data = Data("""
        {"timezone":"UTC","hourly":{"time":[0,3600],"temperature_2m":[5,8],"pressure_msl":[1000,1001],
        "wind_speed_10m":[2,3],"cloud_cover":[60,70],"wind_direction_10m":[90,180],"wind_gusts_10m":[8,null],
        "precipitation_probability":[70],"precipitation":[0.8,0]}}
        """.utf8)
        let f = try ForecastParser.parse(data)
        XCTAssertEqual(f.hours.count, 2)
        XCTAssertEqual(f.hours.first?.gust, 8)
        XCTAssertEqual(f.hours.first?.direction, 90)
        XCTAssertEqual(f.hours.first?.rainChance, 70)
        XCTAssertEqual(f.hours.first?.rainMM, 0.8)
        XCTAssertNil(f.hours.last?.gust)
        XCTAssertNil(f.hours.last?.rainChance)
        XCTAssertEqual(f.hours.last?.rainMM, 0)
    }
}
