import Foundation

/// Settings shared by the app and the widget. Uses the App Group when it exists, so the widget can read what the app saved.
public enum Store {
    public static let group = "group.com.zorell.prayerwidgets"

    public static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }

    public static var defaultSlug: String? {
        get { defaults.string(forKey: "defaultSlug") }
        set { defaults.set(newValue, forKey: "defaultSlug") }
    }

    /// "masjid" or "local". Phones that already had a default masjid before this setting existed keep following that masjid.
    public static var source: String? {
        get { defaults.string(forKey: "source") }
        set { defaults.set(newValue, forKey: "source") }
    }
    /// True when Home and the widgets show a chosen masjid's own timetable; false means locally calculated times.
    public static var usingMasjid: Bool {
        // "Local" with no saved city has nothing to show, so a saved default masjid wins.
        defaultSlug != nil && ((source ?? "masjid") == "masjid" || place == nil)
    }
    /// Whether the first-run questions are done. A phone that already has a default masjid counts as done.
    public static var onboarded: Bool {
        get { (defaults.object(forKey: "onboarded") as? Bool) ?? (defaultSlug != nil) }
        set { defaults.set(newValue, forKey: "onboarded") }
    }
    /// Later (Hanafi) Asr for locally calculated times.
    public static var hanafiAsr: Bool {
        get { defaults.bool(forKey: "hanafiAsr") }
        set { defaults.set(newValue, forKey: "hanafiAsr") }
    }

    // Theme and layout are chosen per widget size (small, medium). Every widget of that size follows them.
    public static func themeId(_ size: WidgetSize) -> String {
        defaults.string(forKey: "themeId.\(size.rawValue)") ?? defaults.string(forKey: "themeId") ?? WidgetTheme.all[0].id
    }
    public static func setThemeId(_ id: String, for size: WidgetSize) { defaults.set(id, forKey: "themeId.\(size.rawValue)") }

    public static func layoutId(_ size: WidgetSize) -> String {
        defaults.string(forKey: "layoutId.\(size.rawValue)") ?? WidgetLayout.fallback(for: size).id
    }
    public static func setLayoutId(_ id: String, for size: WidgetSize) { defaults.set(id, forKey: "layoutId.\(size.rawValue)") }

    public static var notifyPrayers: Bool {
        get { defaults.bool(forKey: "notifyPrayers") }
        set { defaults.set(newValue, forKey: "notifyPrayers") }
    }
    public static var notifySunrise: Bool {
        get { defaults.bool(forKey: "notifySunrise") }
        set { defaults.set(newValue, forKey: "notifySunrise") }
    }

    /// Alert at the start time. On by default, so people who only ever had start alerts keep them.
    public static var notifyStart: Bool {
        get { (defaults.object(forKey: "notifyStart") as? Bool) ?? true }
        set { defaults.set(newValue, forKey: "notifyStart") }
    }
    /// Alert at the jama'ah time (masjid mode only).
    public static var notifyJamaah: Bool {
        get { defaults.bool(forKey: "notifyJamaah") }
        set { defaults.set(newValue, forKey: "notifyJamaah") }
    }
    /// True = alert some minutes before; false = at the time itself.
    public static var notifyBefore: Bool {
        get { defaults.bool(forKey: "notifyBefore") }
        set { defaults.set(newValue, forKey: "notifyBefore") }
    }
    public static var notifyMinutes: Int {
        get { (defaults.object(forKey: "notifyMinutes") as? Int) ?? 10 }
        set { defaults.set(newValue, forKey: "notifyMinutes") }
    }

    /// Masjids the user added to the Masjids tab, in the order added. The default masjid is always shown too.
    public static var savedSlugs: [String] {
        get { defaults.stringArray(forKey: "savedSlugs") ?? [] }
        set { defaults.set(newValue, forKey: "savedSlugs") }
    }
    /// Saved masjids with the default first and no repeats. A phone that only had a default masjid shows just that one.
    public static var mySlugs: [String] {
        var out: [String] = []
        for s in ([defaultSlug].compactMap { $0 } + savedSlugs) where !out.contains(s) { out.append(s) }
        return out
    }

    /// The city the user chose for the Qibla direction. nil means "use my device's location".
    public static var place: Place? {
        get { defaults.data(forKey: "place").flatMap { try? JSONDecoder().decode(Place.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "place") }
    }

    /// True when the user told the Qibla screen to use the phone's own location instead of the saved city.
    public static var qiblaUsesDevice: Bool {
        get { defaults.bool(forKey: "qiblaUsesDevice") }
        set { defaults.set(newValue, forKey: "qiblaUsesDevice") }
    }

    /// Masjid requests this phone has made. There are no accounts, so the phone keeps its own list.
    public static var requests: [SavedRequest] {
        get { defaults.data(forKey: "requests").flatMap { try? JSONDecoder().decode([SavedRequest].self, from: $0) } ?? [] }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "requests") }
    }
}
