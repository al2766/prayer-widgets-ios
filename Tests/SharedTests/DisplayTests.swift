import XCTest
@testable import Shared

final class DisplayTests: XCTestCase {
    func testCountdownWording() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(TimeLogic.countdown(to: now.addingTimeInterval(8_100), from: now), "in 2h 15m")
        XCTAssertEqual(TimeLogic.countdown(to: now.addingTimeInterval(14 * 60 + 5), from: now), "in 14m")
        XCTAssertEqual(TimeLogic.countdown(to: now.addingTimeInterval(30), from: now), "in under a minute")
    }

    func testUpdatedTextUsesMosqueZone() {
        let f = Freshness(status: "fresh", ageHours: 1, lastSuccessAt: "2026-11-24T14:58:03.123Z", lastVerifiedAt: nil)
        let now = TimeLogic.parseISO("2026-11-24T20:00:00.000Z")!
        XCTAssertEqual(TimeLogic.updatedText(f, zoneId: "Europe/London", now: now), "Today, 14:58")
        let later = TimeLogic.parseISO("2026-11-25T09:00:00.000Z")!
        XCTAssertEqual(TimeLogic.updatedText(f, zoneId: "Europe/London", now: later), "Yesterday, 14:58")
        XCTAssertNil(TimeLogic.updatedText(Freshness(status: "unknown", ageHours: nil, lastSuccessAt: nil, lastVerifiedAt: nil), zoneId: "Europe/London", now: now))
    }

    func testLayoutsOnlyOfferedWhereTheyFit() {
        let small = WidgetLayout.options(for: .small), medium = WidgetLayout.options(for: .medium)
        XCTAssertEqual(small.count, 16)     // 4 next + 4 all, each start-only then with jama'ah
        XCTAssertEqual(medium.count, 16)    // 3 next + 5 all, each twice
        for l in small { XCTAssertTrue(l.design.supports(.small)) }
        for l in medium { XCTAssertTrue(l.design.supports(.medium)) }
        XCTAssertEqual(WidgetLayout.options(for: .medium, includeJamaah: false).count, 8)
    }

    func testCarouselOrderIsNextThenAllStartThenJamaah() {
        let m = WidgetLayout.options(for: .medium)
        XCTAssertEqual(m.map(\.id).prefix(4), ["landscape.s", "editorial.s", "arch.s", "landscape.j"])
        XCTAssertEqual(m[6].id, "panorama.s")      // all prayers start with the first "all" design
        XCTAssertEqual(m[11].id, "panorama.j")
    }

    func testLayoutIdRoundTripsAndOldIdsFallBack() {
        for l in WidgetLayout.options(for: .medium) + WidgetLayout.options(for: .small) { XCTAssertEqual(WidgetLayout.byId(l.id), l) }
        XCTAssertEqual(WidgetLayout.byId("classic"), WidgetLayout.fallback(for: .medium))
        XCTAssertEqual(WidgetLayout(.editorial, jamaah: true).resolved(for: .small), WidgetLayout.fallback(for: .small))
    }

    func testWidgetSizesFollowAppleTable() {
        func d(_ z: WidgetSize, _ w: Double, _ h: Double) -> [Double] { let r = WidgetMetrics.dimensions(z, screenWidth: w, screenHeight: h); return [r.width, r.height] }
        XCTAssertEqual(d(.small, 390, 844), [158, 158])
        XCTAssertEqual(d(.medium, 390, 844), [338, 158])
        XCTAssertEqual(d(.medium, 430, 932), [364, 170])
        XCTAssertEqual(d(.small, 320, 568), [141, 141])
        XCTAssertEqual(d(.medium, 375, 667), [321, 148])
        XCTAssertEqual(d(.small, 402, 874), [158, 158])     // not in Apple's table: nearest listed width
        for z in [WidgetSize.small, .medium] { XCTAssertGreaterThan(d(z, 393, 852)[0], 0) }
    }

    func testThemeLookupFallsBack() {
        XCTAssertEqual(WidgetTheme.byId("nope").id, WidgetTheme.all[0].id)
        XCTAssertEqual(WidgetTheme.all.count, 8)
    }
}

final class QiblaTests: XCTestCase {
    func testKnownBearings() {
        // London is about 119 degrees; New York about 58 degrees (commonly published values).
        XCTAssertEqual(Qibla.bearing(lat: 51.5074, lon: -0.1278), 118.99, accuracy: 0.5)
        XCTAssertEqual(Qibla.bearing(lat: 40.7128, lon: -74.0060), 58.5, accuracy: 0.7)
    }
    func testDifferenceWrapsAround() {
        XCTAssertEqual(Qibla.difference(350, 10), -20, accuracy: 0.001)
        XCTAssertEqual(Qibla.difference(10, 350), 20, accuracy: 0.001)
    }
}
