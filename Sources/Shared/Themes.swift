import Foundation

/// Colours as plain numbers so the pure logic package stays free of UI code. Each target turns them into Colors.
public struct WidgetTheme: Identifiable, Equatable {
    public let id: String
    public let name: String
    public let bg: UInt32
    public let text: UInt32
    public let secondary: UInt32
    public let accent: UInt32
    public let highlightBg: UInt32
    public let highlightText: UInt32

    public static let all: [WidgetTheme] = [
        WidgetTheme(id: "forest", name: "Forest green", bg: 0x0E4A3A, text: 0xFFFFFF, secondary: 0xA9CBBE, accent: 0x9FD6BF, highlightBg: 0x2E7A63, highlightText: 0xFFFFFF),
        WidgetTheme(id: "teal", name: "Deep teal", bg: 0x0C3F4F, text: 0xF4EBDD, secondary: 0x8FB5C1, accent: 0x5ED3DE, highlightBg: 0x2E6F86, highlightText: 0xFFFFFF),
        WidgetTheme(id: "midnight", name: "Teal and gold", bg: 0x0C3F4F, text: 0xF4EBDD, secondary: 0x9FBFC8, accent: 0xE8A24A, highlightBg: 0xE8A24A, highlightText: 0x0C3F4F),
        WidgetTheme(id: "ivory", name: "Ivory and charcoal", bg: 0xF7F2E8, text: 0x1B1B1B, secondary: 0x6B665C, accent: 0x0F6173, highlightBg: 0x0C3F4F, highlightText: 0xFFFFFF),
        WidgetTheme(id: "mono-dark", name: "Monochrome dark", bg: 0x141414, text: 0xF2F2F2, secondary: 0x8E8E8E, accent: 0xFFFFFF, highlightBg: 0xF2F2F2, highlightText: 0x141414),
        WidgetTheme(id: "mono-light", name: "Monochrome light", bg: 0xFFFFFF, text: 0x111111, secondary: 0x7A7A7A, accent: 0x111111, highlightBg: 0x111111, highlightText: 0xFFFFFF),
        WidgetTheme(id: "slate", name: "Muted slate", bg: 0x2B3441, text: 0xEDF1F5, secondary: 0xA3AFBD, accent: 0x8FB8DE, highlightBg: 0x8FB8DE, highlightText: 0x1B222C),
        WidgetTheme(id: "sand", name: "Warm sand and bronze", bg: 0xE9DCC3, text: 0x2E2418, secondary: 0x7A6A52, accent: 0x9A6B2F, highlightBg: 0x9A6B2F, highlightText: 0xFFF8EC),
    ]

    public static func byId(_ id: String) -> WidgetTheme { all.first { $0.id == id } ?? all[0] }
}

public enum WidgetSize: String, CaseIterable { case small, medium
    public var title: String { self == .small ? "Small Widget" : "Medium Widget" }
}

/// The drawn designs. Names match the presentation library (PrayerLayout). "next" ones feature one prayer; "all" ones list every prayer.
public enum WidgetDesign: String, CaseIterable {
    case centered, ring, icon, landscape, editorial, arch                                              // next prayer
    case compactPairs, compactHeaders, compactRows, cityTable, panorama, splitArch, timeline, cards, cityTimeline   // all prayers

    public var isNext: Bool { [.centered, .ring, .icon, .landscape, .editorial, .arch].contains(self) }
    public func supports(_ size: WidgetSize) -> Bool {
        switch self {
        case .centered, .ring, .icon, .compactPairs, .compactHeaders, .compactRows, .cityTable: return size == .small
        case .landscape: return true
        case .editorial, .arch, .panorama, .splitArch, .timeline, .cards, .cityTimeline: return size == .medium
        }
    }
    public var title: String {
        switch self {
        case .centered: return "Next prayer · Label"
        case .ring: return "Next prayer · Ring"
        case .icon: return "Next prayer · Icon"
        case .landscape: return "Next prayer · Skyline"
        case .editorial: return "Next prayer · Wide"
        case .arch: return "Next prayer · Mosque arch"
        case .compactPairs: return "All prayers · Pill pairs"
        case .compactHeaders: return "All prayers · Headed table"
        case .compactRows: return "All prayers · Rows"
        case .cityTable: return "All prayers · Masjid table"
        case .panorama: return "All prayers · Skyline"
        case .splitArch: return "All prayers · Mosque arch"
        case .timeline: return "All prayers · Timeline"
        case .cards: return "All prayers · Icons"
        case .cityTimeline: return "All prayers · Masjid timeline"
        }
    }
}

/// One choice in the layout carousel: a design, with or without the jama'ah time.
public struct WidgetLayout: Hashable, Identifiable {
    public let design: WidgetDesign
    public let jamaah: Bool
    public init(_ design: WidgetDesign, jamaah: Bool) { self.design = design; self.jamaah = jamaah }
    public var id: String { "\(design.rawValue).\(jamaah ? "j" : "s")" }

    public var title: String { design.title }
    public var blurb: String { jamaah ? "Start and jama'ah times." : "Start times only." }

    /// Swipe order: next prayer (start only, then with jama'ah), then all prayers (start only, then with jama'ah).
    /// `includeJamaah` is false for locally calculated times, which have no jama'ah.
    public static func options(for size: WidgetSize, includeJamaah: Bool = true) -> [WidgetLayout] {
        var out: [WidgetLayout] = []
        for next in [true, false] {
            for j in (includeJamaah ? [false, true] : [false]) {
                for d in WidgetDesign.allCases where d.isNext == next && d.supports(size) { out.append(WidgetLayout(d, jamaah: j)) }
            }
        }
        return out
    }

    public static func fallback(for size: WidgetSize) -> WidgetLayout {
        size == .small ? WidgetLayout(.centered, jamaah: false) : WidgetLayout(.panorama, jamaah: false)
    }

    /// The layout actually drawn for a size: the chosen one if it fits, else the default for that size.
    public func resolved(for size: WidgetSize) -> WidgetLayout { design.supports(size) ? self : Self.fallback(for: size) }

    public static func byId(_ id: String) -> WidgetLayout {
        let parts = id.split(separator: ".")
        guard parts.count == 2, let d = WidgetDesign(rawValue: String(parts[0])) else { return fallback(for: .medium) }
        return WidgetLayout(d, jamaah: parts[1] == "j")
    }
}

/// Real widget sizes in points per iPhone screen size, from Apple's Human Interface Guidelines (Widgets > Specifications > iOS dimensions).
/// Small is square; medium is about 2.14 times as wide as it is tall. Screens not in Apple's table use the nearest listed width.
public enum WidgetMetrics {
    // screen width, screen height, small side, medium width, medium height
    static let table: [(w: Double, h: Double, small: Double, medW: Double, medH: Double)] = [
        (430, 932, 170, 364, 170), (428, 926, 170, 364, 170), (414, 896, 169, 360, 169), (414, 736, 159, 348, 157),
        (393, 852, 158, 338, 158), (390, 844, 158, 338, 158), (375, 812, 155, 329, 155), (375, 667, 148, 321, 148),
        (360, 780, 155, 329, 155), (320, 568, 141, 292, 141),
    ]

    public static func dimensions(_ size: WidgetSize, screenWidth: Double, screenHeight: Double) -> (width: Double, height: Double) {
        let row = table.min { a, b in
            let da = abs(a.w - screenWidth) * 1000 + abs(a.h - screenHeight), db = abs(b.w - screenWidth) * 1000 + abs(b.h - screenHeight)
            return da < db
        }!
        return size == .small ? (row.small, row.small) : (row.medW, row.medH)
    }

    /// Corner radius that matches the system widget shape (22 pt on a 158 pt widget).
    public static func cornerRadius(smallSide: Double) -> Double { smallSide * 22 / 158 }
}
