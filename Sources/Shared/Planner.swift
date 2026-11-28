import Foundation
#if canImport(UserNotifications)
import UserNotifications

/// What the user asked to be told about.
public struct AlertOptions: Equatable {
    public var prayers = true          // master switch for the five prayers
    public var sunrise = false
    public var start = true            // alert at the start time
    public var jamaah = false          // alert at the jama'ah time (masjid mode only)
    public var minutesBefore = 0       // 0 = at the time itself
    public init(prayers: Bool = true, sunrise: Bool = false, start: Bool = true, jamaah: Bool = false, minutesBefore: Int = 0) {
        self.prayers = prayers; self.sunrise = sunrise; self.start = start; self.jamaah = jamaah; self.minutesBefore = minutesBefore
    }
    public static var saved: AlertOptions {
        AlertOptions(prayers: Store.notifyPrayers, sunrise: Store.notifySunrise, start: Store.notifyStart, jamaah: Store.notifyJamaah,
                     minutesBefore: Store.notifyBefore ? Store.notifyMinutes : 0)
    }
}

/// One alert to schedule.
public struct PlannedAlert: Equatable {
    public let id: String
    public let title: String
    public let body: String
    public let at: Date
}

/// Local prayer-time alerts. A masjid's server holds one day at a time, so only today is planned for a masjid;
/// locally calculated times are known for any day, so a week is planned.
public enum Planner {
    private static let prefix = "prayer."

    /// Pure: the alerts for one day. Jama'ah alerts exist only when the day has jama'ah times.
    public static func alerts(for day: PrayerResponse, options o: AlertOptions, now: Date) -> [PlannedAlert] {
        guard let zone = TimeZone(identifier: day.mosque.timezone) else { return [] }
        let lead = TimeInterval(max(0, o.minutesBefore) * 60)
        var out: [PlannedAlert] = []
        func add(_ kind: String, _ title: String, _ time: String, _ moment: Date) {
            let fire = moment.addingTimeInterval(-lead)
            guard fire > now else { return }
            let when = lead > 0 ? " \u{00B7} in \(o.minutesBefore) min" : ""
            out.append(PlannedAlert(id: "\(prefix)\(day.mosque.slug).\(day.date).\(kind)", title: title, body: "\(day.mosque.name) \u{00B7} \(time)\(when)", at: fire))
        }
        if o.prayers {
            for row in TimeLogic.rows(day) where row.prayer != .sunrise {
                if o.start, let t = row.begins, let at = TimeLogic.instant(t, on: day.date, zone: zone) {
                    add("\(row.prayer.rawValue).start", row.jamaah == nil ? row.prayer.title : "\(row.prayer.title) starts", t, at)
                }
                if o.jamaah, let t = row.jamaah, let at = TimeLogic.instant(t, on: day.date, zone: zone) {
                    add("\(row.prayer.rawValue).jamaah", "\(row.prayer.title) jama'ah", t, at)
                }
            }
        }
        if o.sunrise, let t = day.beginning.sunrise, let at = TimeLogic.instant(t, on: day.date, zone: zone) { add("sunrise", "Sunrise", t, at) }
        return out
    }

    public static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    public static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Replaces every pending prayer alert. Old alerts are always removed, so a changed default masjid or a turned-off switch leaves nothing behind.
    public static func reschedule(for day: PrayerResponse?, now: Date = Date()) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })

        let o = AlertOptions.saved
        guard let day, o.prayers || o.sunrise else { return }
        let s = await status()
        guard s == .authorized || s == .provisional else { return }

        var planned: [PlannedAlert] = []
        if day.mosque.slug == LocalTimes.slug, let place = Store.place {
            // Calculated on the phone, so the next week is known now. Calculated times have no jama'ah.
            var opts = o; opts.jamaah = false; opts.start = true
            for i in 0..<7 {
                guard let d = Calendar(identifier: .gregorian).date(byAdding: .day, value: i, to: now),
                      let dayI = LocalTimes.day(place: place, now: d, hanafiAsr: Store.hanafiAsr) else { continue }
                planned += alerts(for: dayI, options: opts, now: now)
            }
        } else if TimeLogic.isToday(day, now: now) {
            planned = alerts(for: day, options: o, now: now)
        }
        for a in planned.sorted(by: { $0.at < $1.at }).prefix(60) {      // iPhone keeps at most 64 pending alerts
            let content = UNMutableNotificationContent()
            content.title = a.title
            content.body = a.body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, a.at.timeIntervalSince(now)), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: a.id, content: content, trigger: trigger))
        }
    }
}
#endif
