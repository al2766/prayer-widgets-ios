import SwiftUI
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
    /// The picture that goes with each prayer in the icon designs.
    var symbol: String {
        switch self {
        case .fajr: return "moon.stars"
        case .sunrise: return "sunrise"
        case .dhuhr: return "sun.max"
        case .asr: return "cloud.sun"
        case .maghrib: return "sunset"
        case .isha: return "moon.stars.fill"
        }
    }
}

/// The widget picture. The home-screen widget and the in-app preview both draw this, so they always match.
/// It draws no background: the widget gives it one with containerBackground, the app preview draws its own.
/// Few borders on purpose: separation comes from size, weight and colour.
struct WidgetContent: View {
    let day: PrayerResponse?
    let mosqueName: String?
    let note: String?
    let theme: WidgetTheme
    let layout: WidgetLayout       // already resolved for `size`
    let size: WidgetSize
    let now: Date

    private var text: Color { Color(hex: theme.text) }
    private var secondary: Color { Color(hex: theme.secondary) }
    private var accent: Color { Color(hex: theme.accent) }

    var body: some View {
        Group {
            if let day { drawn(day) } else { empty }
        }
        .foregroundStyle(text)
    }

    private var empty: some View {
        VStack(spacing: 4) {
            Text(mosqueName ?? "Prayer Widgets").font(.headline).lineLimit(2).minimumScaleFactor(0.7)
            Text(note ?? "Loading…").font(.caption).foregroundStyle(secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Data

    private func prayers(_ day: PrayerResponse) -> [Row] { TimeLogic.rows(day).filter { $0.prayer != .sunrise } }
    /// Jama'ah is only shown when the chosen layout asks for it and this timetable has it (calculated local times do not).
    private func showsJamaah(_ day: PrayerResponse) -> Bool { layout.jamaah && TimeLogic.rows(day).contains { $0.jamaah != nil } }

    /// The prayer to feature. After Isha it is the first prayer of the next day.
    private struct Focus { let row: Row; let tomorrow: Bool }
    private func focus(_ day: PrayerResponse, jam: Bool) -> Focus? {
        if let n = TimeLogic.next(day, after: now, jamaah: jam) { return Focus(row: n.row, tomorrow: false) }
        return prayers(day).first.map { Focus(row: $0, tomorrow: true) }
    }
    private func nextPrayer(_ day: PrayerResponse, jam: Bool) -> Prayer? { TimeLogic.next(day, after: now, jamaah: jam)?.row.prayer }

    private func start(_ r: Row) -> String { r.begins ?? r.main ?? "–" }

    // MARK: Pieces

    private func serif(_ s: String, _ pt: CGFloat) -> some View {
        Text(s).font(.system(size: pt, weight: .semibold, design: .serif)).italic().lineLimit(1).minimumScaleFactor(0.7)
    }
    private func big(_ s: String, _ pt: CGFloat, color: Color? = nil) -> some View {
        Text(s).font(.system(size: pt, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(color ?? text)
    }
    private func label(_ f: Focus) -> some View {
        Text(f.tomorrow ? "Tomorrow" : "Next Prayer").font(.system(size: 12, weight: .medium)).foregroundStyle(secondary)
    }
    /// "Jamah 06:45" in a thin outlined capsule.
    private func jamahPill(_ r: Row, pt: CGFloat = 13) -> some View {
        Text("Jamah \(r.jamaah ?? "–")").font(.system(size: pt, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 12).padding(.vertical, 3)
            .overlay(Capsule().stroke(text.opacity(0.7), lineWidth: 1))
    }
    /// The jama'ah time in a quiet filled capsule, for the narrow columns.
    private func jamahChip(_ r: Row, pt: CGFloat = 11) -> some View {
        Text(r.jamaah ?? "–").font(.system(size: pt, weight: .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(secondary)
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(Capsule().fill(text.opacity(0.10)))
    }
    private var noteOverlay: some View {
        Group { if let note { Text(note).font(.system(size: 9)).foregroundStyle(accent).lineLimit(1) } }
    }

    // MARK: Designs

    @ViewBuilder private func drawn(_ day: PrayerResponse) -> some View {
        let jam = showsJamaah(day)
        let content = Group {
            switch layout.design {
            case .nextPill: if let f = focus(day, jam: jam) { nextPill(f, jam) }
            case .nextRing: if let f = focus(day, jam: jam) { nextRing(f, jam) }
            case .nextTile: if let f = focus(day, jam: jam) { nextTile(f, jam) }
            case .nextWide: if let f = focus(day, jam: jam) { nextWide(f, jam) }
            case .nextArch: if let f = focus(day, jam: jam) { nextArch(f, jam) }
            case .allColumns: allColumns(day, jam)
            case .allArch: allArch(day, jam)
            case .allTimeline: allTimeline(day, jam)
            case .allTiles: allTiles(day, jam)
            }
        }
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottomTrailing) { noteOverlay }
    }

    // Small: label on a soft pill, name, big time, optional jama'ah outline.
    private func nextPill(_ f: Focus, _ jam: Bool) -> some View {
        VStack(spacing: 5) {
            Text(f.tomorrow ? "Tomorrow" : "Next Prayer").font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 12).padding(.vertical, 3).background(Capsule().fill(text.opacity(0.14)))
            serif(f.row.prayer.title, 22)
            big(start(f.row), 42)
            if jam { jamahPill(f.row, pt: 12) }
        }
    }

    // Small: a ring around icon, name, time and jama'ah.
    private func nextRing(_ f: Focus, _ jam: Bool) -> some View {
        ZStack {
            Circle().trim(from: 0.03, to: 0.97).stroke(text.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Image(systemName: f.row.prayer.symbol).font(.system(size: 15))
                Text(f.tomorrow ? "Tomorrow" : "Next Prayer").font(.system(size: 10, weight: .medium)).foregroundStyle(secondary)
                serif(f.row.prayer.title, 16)
                big(start(f.row), 30)
                if jam {
                    Rectangle().fill(text.opacity(0.45)).frame(width: 64, height: 1).padding(.vertical, 1)
                    Text("Jamah \(f.row.jamaah ?? "–")").font(.system(size: 11, weight: .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(2)
        .aspectRatio(1, contentMode: .fit)
    }

    // Small: the icon for the prayer, then name and time; jama'ah under a thin line.
    private func nextTile(_ f: Focus, _ jam: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: f.row.prayer.symbol).font(.system(size: 28, weight: .light))
            serif(f.row.prayer.title, 20)
            big(start(f.row), 38)
            if jam {
                Rectangle().fill(text.opacity(0.4)).frame(width: 74, height: 1)
                Text(f.row.jamaah ?? "–").font(.system(size: 17, weight: .medium)).monospacedDigit().foregroundStyle(secondary)
            }
        }
    }

    // Medium: label, name and big time on the left, the icon top right.
    private func nextWide(_ f: Focus, _ jam: Bool) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                label(f)
                serif(f.row.prayer.title, 28)
                big(start(f.row), 52)
                if jam { jamahPill(f.row).padding(.top, 3) }
            }
            Spacer(minLength: 4)
            Image(systemName: f.row.prayer.symbol).font(.system(size: 30, weight: .light)).padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // Medium: the mosque arch on the left, a thin divider, the next prayer on the right.
    private func nextArch(_ f: Focus, _ jam: Bool) -> some View {
        HStack(spacing: 14) {
            ArchArt(ink: text, glow: accent).frame(width: 82).frame(maxHeight: .infinity)
            Rectangle().fill(text.opacity(0.25)).frame(width: 1).padding(.vertical, 6)
            VStack(alignment: .leading, spacing: 0) {
                label(f)
                serif(f.row.prayer.title, 28)
                big(start(f.row), 50)
                if jam { jamahPill(f.row).padding(.top, 3) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // Medium: five columns split by thin lines, a small moon on top.
    private func allColumns(_ day: PrayerResponse, _ jam: Bool) -> some View {
        let rows = prayers(day), next = nextPrayer(day, jam: jam)
        return VStack(spacing: 8) {
            Image(systemName: "moon.stars.fill").font(.system(size: 14)).foregroundStyle(secondary)
            HStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.prayer) { i, r in
                    VStack(spacing: 4) {
                        serif(r.prayer.title, 14)
                        big(start(r), 21, color: r.prayer == next ? accent : nil)
                        if jam { jamahChip(r) }
                    }
                    .frame(maxWidth: .infinity)
                    if i < rows.count - 1 { Rectangle().fill(text.opacity(0.22)).frame(width: 1, height: jam ? 50 : 36) }
                }
            }
        }
    }

    // Medium: arch on the left, Fajr/Dhuhr/Asr in one column and Maghrib/Isha in the other.
    private func allArch(_ day: PrayerResponse, _ jam: Bool) -> some View {
        let rows = prayers(day), next = nextPrayer(day, jam: jam)
        let left = Array(rows.prefix(3)), right = Array(rows.dropFirst(3))
        func column(_ list: [Row]) -> some View {
            VStack(spacing: 5) {
                ForEach(list, id: \.prayer) { r in
                    let on = r.prayer == next
                    HStack(spacing: 4) {
                        serif(r.prayer.title, 13)
                        Spacer(minLength: 2)
                        big(start(r), 15)
                        if jam { jamahChip(r, pt: 10) }
                    }
                    .foregroundStyle(on ? Color(hex: theme.highlightText) : text)
                    .padding(.horizontal, 9).frame(height: 32)
                    .background(Capsule().fill(on ? Color(hex: theme.highlightBg) : text.opacity(0.08)))
                }
            }
            .frame(maxWidth: .infinity)
        }
        return HStack(spacing: 8) {
            ArchArt(ink: text, glow: accent).frame(width: 48).frame(maxHeight: .infinity)
            column(left)
            Rectangle().fill(text.opacity(0.25)).frame(width: 1).padding(.vertical, 12)
            column(right)
        }
    }

    // Medium: a dotted line through the day, names above and times below.
    private func allTimeline(_ day: PrayerResponse, _ jam: Bool) -> some View {
        let rows = prayers(day), next = nextPrayer(day, jam: jam)
        return HStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.prayer) { i, r in
                VStack(spacing: 5) {
                    serif(r.prayer.title, 14)
                    HStack(spacing: 0) {
                        Rectangle().fill(text.opacity(i == 0 ? 0 : 0.5)).frame(height: 1)
                        Circle().fill(r.prayer == next ? accent : Color.clear).overlay(Circle().stroke(text, lineWidth: 1.5)).frame(width: 9, height: 9)
                        Rectangle().fill(text.opacity(i == rows.count - 1 ? 0 : 0.5)).frame(height: 1)
                    }
                    big(start(r), 20)
                    if jam { jamahChip(r) }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    // Medium: five soft tiles with the prayer's own icon.
    private func allTiles(_ day: PrayerResponse, _ jam: Bool) -> some View {
        let rows = prayers(day), next = nextPrayer(day, jam: jam)
        return HStack(spacing: 6) {
            ForEach(rows, id: \.prayer) { r in
                let on = r.prayer == next
                VStack(spacing: 3) {
                    Image(systemName: r.prayer.symbol).font(.system(size: 17, weight: .light))
                    serif(r.prayer.title, 12)
                    big(start(r), 17)
                    if jam {
                        Rectangle().fill((on ? Color(hex: theme.highlightText) : text).opacity(0.35)).frame(height: 1).padding(.horizontal, 6)
                        Text(r.jamaah ?? "–").font(.system(size: 12, weight: .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                            .foregroundStyle(on ? Color(hex: theme.highlightText) : secondary)
                    }
                }
                .foregroundStyle(on ? Color(hex: theme.highlightText) : text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Color(hex: theme.highlightBg) : text.opacity(0.08)))
            }
        }
    }
}

/// One finished widget picture on its themed background, used for the previews inside the app.
struct WidgetPreviewCard: View {
    let day: PrayerResponse?
    let theme: WidgetTheme
    let layout: WidgetLayout
    let size: WidgetSize
    let now: Date

    var body: some View {
        let l = layout.resolved(for: size)
        WidgetContent(day: day, mosqueName: nil, note: day == nil ? "Set up your prayer times to preview" : nil, theme: theme, layout: l, size: size, now: now)
            .padding(16)
            .frame(width: size == .small ? 158 : 338, height: 158)
            .background(Color(hex: theme.bg))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
