import XCTest
@testable import Shared

final class SunriseFillTests: XCTestCase {
    private func day(sunrise: String?, lat: Double? = 53.4808, lon: Double? = -2.2426) -> PrayerResponse {
        PrayerResponse(mosque: Mosque(slug: "x", name: "X", timezone: "Europe/London", lat: lat, lon: lon), date: "2026-11-29",
                       beginning: Times(fajr: "06:28", sunrise: sunrise, dhuhr: "12:02", asr: "13:38", maghrib: "15:59", isha: "17:30"),
                       jamaah: Times(), jamaah2: nil, jumuah: [],
                       freshness: Freshness(status: "fresh", ageHours: 0))
    }

    func testPublishedSunriseIsNeverChanged() {
        XCTAssertEqual(day(sunrise: "07:50").sunriseFilled().beginning.sunrise, "07:50")
    }

    func testMissingSunriseIsCalculatedForTheMasjidPin() throws {
        let s = try XCTUnwrap(day(sunrise: nil).sunriseFilled().beginning.sunrise)
        // Manchester, 29 Nov: sunrise is about 07:55 to 08:00 (the Alfurqan page shows 07:58).
        XCTAssertTrue(["07:54", "07:55", "07:56", "07:57", "07:58", "07:59", "08:00", "08:01"].contains(s), s)
    }

    func testNoPinAndNoPlaceLeavesItEmpty() {
        XCTAssertNil(day(sunrise: nil, lat: nil, lon: nil).sunriseFilled().beginning.sunrise)
    }
}
