import XCTest
@testable import Shared

final class PlannerTests: XCTestCase {
    private func day() -> PrayerResponse {
        PrayerResponse(mosque: Mosque(slug: "m", name: "Test Masjid", timezone: "Europe/London"), date: "2026-07-01",
                       beginning: Times(fajr: "03:00", sunrise: "04:50", dhuhr: "13:00", asr: "17:30", maghrib: "21:10", isha: "22:40"),
                       jamaah: Times(fajr: "03:30", dhuhr: "13:30", asr: "18:00", maghrib: "21:10", isha: "23:00"),
                       jamaah2: nil, jumuah: [], freshness: Freshness(status: "fresh", ageHours: 1))
    }
    private var morning: Date { TimeLogic.instant("00:10", on: "2026-07-01", zone: TimeZone(identifier: "Europe/London")!)! }

    func testStartOnlyMakesFiveAlerts() {
        let a = Planner.alerts(for: day(), options: AlertOptions(), now: morning)
        XCTAssertEqual(a.count, 5)
        XCTAssertTrue(a.allSatisfy { $0.id.hasSuffix(".start") })
    }

    func testBothMakesTen() {
        XCTAssertEqual(Planner.alerts(for: day(), options: AlertOptions(jamaah: true), now: morning).count, 10)
    }

    func testJamaahOnly() {
        let a = Planner.alerts(for: day(), options: AlertOptions(start: false, jamaah: true), now: morning)
        XCTAssertEqual(a.count, 5)
        XCTAssertTrue(a.allSatisfy { $0.title.contains("jama'ah") })
    }

    func testMinutesBeforeMovesTheAlertEarlier() throws {
        let at = Planner.alerts(for: day(), options: AlertOptions(), now: morning).first { $0.id.contains("fajr") }!
        let before = Planner.alerts(for: day(), options: AlertOptions(minutesBefore: 15), now: morning).first { $0.id.contains("fajr") }!
        XCTAssertEqual(at.at.timeIntervalSince(before.at), 900, accuracy: 0.5)
        XCTAssertTrue(before.body.contains("in 15 min"))
    }

    func testPastAlertsAreSkipped() {
        let noon = TimeLogic.instant("12:00", on: "2026-07-01", zone: TimeZone(identifier: "Europe/London")!)!
        XCTAssertEqual(Planner.alerts(for: day(), options: AlertOptions(), now: noon).count, 4)   // Dhuhr onwards
    }

    func testSunriseAndMasterSwitch() {
        XCTAssertEqual(Planner.alerts(for: day(), options: AlertOptions(prayers: false, sunrise: true), now: morning).count, 1)
        XCTAssertTrue(Planner.alerts(for: day(), options: AlertOptions(prayers: false), now: morning).isEmpty)
    }
}
