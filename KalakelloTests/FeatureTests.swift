import XCTest
@testable import Kalakello

final class FeatureTests: XCTestCase {
    let edge = 1.0/960.0
    func grid(_ value: Double?, gap: Bool = false) -> SeaGrid {
        let east = gap ? edge*2 : edge
        return SeaGrid(columnNames:["latitude","longitude","elevation"],
                       rows:[[0,0,-1],[0,east,-7],[edge,0,-1],[edge,east,value]])
    }

    func testSeaDepthsRejectLandAndHoles() throws {
        XCTAssertNil(SeaGrid.depth(2))
        XCTAssertNil(SeaGrid.depth(0))
        XCTAssertEqual(SeaGrid.depth(-11), 11)
        XCTAssertTrue(try grid(nil).contours().isEmpty)
        XCTAssertTrue(try grid(1).contours().isEmpty)
        XCTAssertTrue(try grid(-7, gap: true).contours().isEmpty)
    }

    func testCoastalLineSegments() throws {
        let lines = try grid(-7).contours()
        XCTAssertEqual(lines.keys.sorted(), [2,5])
        let first = try XCTUnwrap(lines[5]?.first)
        XCTAssertEqual(first.start.lon, edge*4/6, accuracy: 1e-8)
        XCTAssertEqual(first.end.lon, first.start.lon, accuracy: 1e-8)
        XCTAssertNotEqual(first.start.lat, first.end.lat)
    }

    func testLakeIntervalsAndWMS() {
        XCTAssertEqual(DepthLayer.band("1,5-3"), "1,5–3 m")
        XCTAssertEqual(DepthLayer.band("3 – 6 m"), "3–6 m")
        XCTAssertNil(DepthLayer.band("6-3"))
        XCTAssertNil(DepthLayer.band("no data"))
        XCTAssertEqual(DepthLayer.lake.tile(x: 0,y: 0,z: 1).host,"paikkatiedot.ymparisto.fi")
    }

    func testCupInvitationOnlyAcceptsFirstParty() {
        let key = String(repeating: "a7", count: 16)
        XCTAssertEqual(CupRules.invite("https://fastfishin.com/kisa/#" + key), key)
        XCTAssertEqual(CupRules.invite(key), key)
        XCTAssertNil(CupRules.invite("https://example.com/kisa/#" + key))
        XCTAssertNil(CupRules.invite("https://fastfishin.com.evil.example/kisa/#" + key))
        XCTAssertNil(CupRules.invite(key + "a"))
    }

    func testCompetitionBounds() {
        XCTAssertEqual(CupRules.measure("2,504", digits: 3, maximum: 3.5), 2.504)
        for value in ["-3", "0", "1.1112", "3,501", "NaN", "1e1", ""] {
            XCTAssertNil(CupRules.measure(value, digits: 3, maximum: 3.5))
        }
        XCTAssertNil(CupRules.measure("14.23", digits: 1, maximum: 500))
    }

    func testCompetitionPhotoFields() throws {
        let request = try CupAPI.request("competitions/1/catches",
            params: ["kg":1.2,"species":"Ahven","latitude":60,"notes":"private"],
            photo: Data([65,66]))
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertEqual(request.httpMethod,"POST")
        XCTAssertEqual(request.url?.host,"api.fastfishin.com")
        XCTAssertTrue(text.contains("name=\"image\""))
        XCTAssertTrue(text.contains("Ahven"))
        XCTAssertFalse(text.contains("latitude"))
        XCTAssertFalse(text.contains("private"))
    }

    func testExampleBoard() throws {
        let data = Data("""
        {"id":5,"name":"Kala","owner":1,"me":1,"invite":"a","species":"","metric":"weight",
        "created":1,"ends":1000,"now":100,"players":[{"id":1,"username":"Test","count":1,"rank":1}],
        "catches":[{"id":8,"user":1,"species":"Kuha","mm":460,"grams":1050,"created":2,"hasPhoto":1,"photoPinned":0}]}
        """.utf8)
        let board = try JSONDecoder().decode(CupBoard.self, from: data)
        XCTAssertEqual(board.catches.first?.grams,1050)
        XCTAssertEqual(board.players.first?.rank,1)
    }

    func testWinterScoreAndExactPressureHistory() {
        let start = Date(timeIntervalSince1970: 1735689600)
        let points = (0...6).map { h in
            HourPoint(timestamp:start.addingTimeInterval(Double(h)*3600),temp:-4,pressure:1010,wind:2,cloud:5,
                      pressure6hAgo:nil,hour:h,light:nil)
        }
        let sun = SunDay(start:start, sunrise:start.addingTimeInterval(9*3600), sunset:start.addingTimeInterval(16*3600))
        let f = Forecast(timezoneID:"UTC",hours:points,sun:[sun],fetchedAt:start)
        let made = IceForecast(forecast:f,fish:.burbot,now:start)
        let perch = IceForecast(forecast:f,fish:.perch,now:start)
        XCTAssertEqual(made.hours.first?.score,83)
        XCTAssertEqual(perch.hours.first?.score,48)
        XCTAssertEqual(made.hours[3].score,95)
        XCTAssertEqual(made.best?.id,points[3].timestamp)
        let gap = Forecast(timezoneID:"UTC",hours:[points[0],points[2]],sun:[sun],fetchedAt:start)
        XCTAssertNil(IceForecast(forecast:gap, fish:.pike, now:start).best)
    }
}
