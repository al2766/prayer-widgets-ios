import SwiftUI
import UIKit
import Shared

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

extension Prayer {
    /// Short names so every column fits.
    var short: String {
        switch self {
        case .maghrib: return "Magh"
        case .sunrise: return "Rise"
        default: return title
        }
    }
}

/// The widget picture. The home-screen widget and the in-app previews both draw this, so they always match.
/// It only turns real prayer data into the supplied design library (PrayerWidgetDesign); it invents no times.
/// The design draws its own background, so the widget must give it the full area.
struct WidgetContent: View {
    let day: PrayerResponse?
    let mosqueName: String?
    let note: String?
    let theme: WidgetTheme
    let layout: WidgetLayout       // already resolved for `size`
    let size: WidgetSize
    let now: Date

    private var palette: PrayerPalette {
        PrayerPalette(background: Color(hex: theme.bg), accent: Color(hex: theme.accent), ink: Color(hex: theme.text))
    }

    var body: some View {
        if let day { drawn(day) } else { empty }
    }

    private var empty: some View {
        VStack(spacing: 4) {
            Text(mosqueName ?? "Prayer Widgets").font(.headline).lineLimit(2).minimumScaleFactor(0.7)
            Text(note ?? "Loading…").font(.caption).opacity(0.75).multilineTextAlignment(.center)
        }
        .foregroundStyle(Color(hex: theme.text))
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: theme.bg))
    }

    // MARK: Real data -> the design library

    private func start(_ r: Row) -> String { r.begins ?? r.main ?? "–" }

    private func drawn(_ day: PrayerResponse) -> some View {
        let rows = TimeLogic.rows(day).filter { $0.prayer != .sunrise }
        let displays = rows.map { PrayerDisplay($0.prayer.title, start($0), $0.jamaah) }
        // Jama'ah is shown only when the layout asks for it and this timetable has it (calculated local times have none).
        let jam = layout.jamaah && rows.contains { $0.jamaah != nil }
        let schedule = TimeLogic.schedule(day, jamaah: jam)
        let next = schedule.first { $0.at > now }
        // After the last prayer the widget keeps showing it, labelled "Last Prayer", until a fetch brings the new day.
        let focusRow = next?.row ?? rows.last
        let focus = focusRow.map { PrayerDisplay($0.prayer.title, start($0), $0.jamaah) } ?? PrayerDisplay("–", "–")
        var progress: Double?
        if let next, let prev = schedule.last(where: { $0.at <= now }), next.at > prev.at {
            progress = now.timeIntervalSince(prev.at) / next.at.timeIntervalSince(prev.at)
        }
        return PrayerWidgetDesign(layout: PrayerLayout(rawValue: layout.design.rawValue) ?? .centered,
                                  prayers: displays, focus: focus, showJamaah: jam,
                                  city: day.mosque.name, sunrise: day.beginning.sunrise, progress: progress,
                                  caption: next == nil ? "Last Prayer" : "Next Prayer", palette: palette)
            .overlay(alignment: .bottomTrailing) {
                if let note { Text(note).font(.system(size: 9)).foregroundStyle(Color(hex: theme.accent)).lineLimit(1).padding(.horizontal, 8).padding(.bottom, 3) }
            }
    }
}

/// One finished widget picture at the real widget size for this phone, used for the previews inside the app.
struct WidgetPreviewCard: View {
    let day: PrayerResponse?
    let theme: WidgetTheme
    let layout: WidgetLayout
    let size: WidgetSize
    let now: Date

    /// The size the system gives this widget on this phone (Apple's table, by screen size).
    static func dimensions(_ size: WidgetSize) -> CGSize {
        let b = UIScreen.main.bounds
        let d = WidgetMetrics.dimensions(size, screenWidth: Double(min(b.width, b.height)), screenHeight: Double(max(b.width, b.height)))
        return CGSize(width: d.width, height: d.height)
    }

    var body: some View {
        let l = layout.resolved(for: size)
        let dim = Self.dimensions(size)
        let small = Self.dimensions(.small).height
        WidgetContent(day: day, mosqueName: nil, note: day == nil ? "Set up your prayer times to preview" : nil, theme: theme, layout: l, size: size, now: now)
            .frame(width: dim.width, height: dim.height)
            .clipShape(RoundedRectangle(cornerRadius: WidgetMetrics.cornerRadius(smallSide: Double(small)), style: .continuous))
    }
}
