import SwiftUI
import MapKit
import CoreLocation
import Shared

/// Friday prayer times for every masjid we have, as a list or on a map, with a filter and directions.
struct JummahView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var loc = UserLocation()

    private enum Mode { case list, map }
    private enum Sort: String, CaseIterable { case nearest = "Nearest", earliest = "Earliest Jummah" }

    @State private var mode: Mode = .list
    @State private var sort: Sort = .nearest
    @State private var city = "All"
    @State private var onlyWithTimes = false
    @State private var mapsFor: Mosque?
    @State private var picked: Mosque?

    private struct Item: Identifiable {
        let mosque: Mosque
        let times: [String]
        let miles: Double?
        var id: String { mosque.slug }
    }

    private var origin: (lat: Double, lon: Double)? {
        if let c = loc.coordinate { return (c.latitude, c.longitude) }
        if let p = app.place { return (p.lat, p.lon) }
        return nil
    }

    private var items: [Item] {
        var out = app.mosques.filter { city == "All" || Directory.cityOf($0) == city }.map { m -> Item in
            let times = (app.days[m.slug]?.jumuah ?? []).sorted()
            var miles: Double?
            if let o = origin, let lat = m.lat, let lon = m.lon { miles = Directory.miles(fromLat: o.lat, lon: o.lon, toLat: lat, lon: lon) }
            return Item(mosque: m, times: times, miles: miles)
        }
        if onlyWithTimes { out = out.filter { !$0.times.isEmpty } }
        switch sort {
        case .nearest: out.sort { ($0.miles ?? .infinity) < ($1.miles ?? .infinity) }
        case .earliest: out.sort { ($0.times.first ?? "99:99") < ($1.times.first ?? "99:99") }
        }
        return out
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Jummah").font(.system(size: 30, weight: .bold)).foregroundStyle(Palette.tealDeep)
                Spacer()
                filterMenu
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Palette.text)
                        .frame(width: 40, height: 40).background(Circle().fill(Palette.surface))
                }
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 20).padding(.top, 22)

            HStack(spacing: 4) {
                seg("List", "list.bullet", .list)
                seg("Map", "map", .map)
            }
            .padding(4).background(Capsule().fill(Palette.surface)).padding(.horizontal, 20)

            if mode == .list { list } else { map }
        }
        .background(Palette.bg.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(item: $mapsFor) { MapsSheet(mosque: $0) }
        .task { await loadAll() }
    }

    @MainActor private func loadAll() async {
        for m in app.mosques where app.days[m.slug] == nil { Task { await app.loadDay(m.slug) } }
    }

    private func seg(_ title: String, _ icon: String, _ m: Mode) -> some View {
        Button { Haptics.tap(); withAnimation(.easeInOut(duration: 0.2)) { mode = m } } label: {
            Label(title, systemImage: icon).font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 46)
                .foregroundStyle(mode == m ? Color.white : Palette.text)
                .background(Capsule().fill(mode == m ? Palette.tealDeep : Color.clear))
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Sort by", selection: $sort) { ForEach(Sort.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
            Picker("City", selection: $city) {
                Text("All cities").tag("All")
                ForEach(Directory.cities(app.mosques), id: \.self) { Text($0).tag($0) }
            }
            Toggle("Only masjids with Jummah times", isOn: $onlyWithTimes)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "line.3.horizontal.decrease")
                Text("Filter").font(.system(size: 15, weight: .medium))
            }
            .foregroundStyle(Palette.teal).padding(.horizontal, 13).frame(height: 40)
            .background(Capsule().fill(Palette.tealSoft))
        }
    }

    // MARK: List

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if loc.status == .notDetermined {
                    Button { Haptics.tap(); loc.requestAccess() } label: { Label("Show how far each masjid is", systemImage: "location") }
                        .font(.system(size: 15, weight: .medium)).foregroundStyle(Palette.teal).padding(.bottom, 10)
                }
                ForEach(items) { item in
                    card(item)
                    Divider().overlay(Palette.line)
                }
                if items.isEmpty {
                    Text(app.mosques.isEmpty ? "Loading masjids…" : "No masjids match this filter.")
                        .foregroundStyle(Palette.muted).frame(maxWidth: .infinity).padding(.top, 40)
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
    }

    private func timesRow(_ times: [String], loaded: Bool) -> some View {
        Group {
            if times.isEmpty {
                Text(loaded ? "Jummah time not published" : "Loading times…").font(.system(size: 15)).foregroundStyle(Palette.muted)
            } else {
                HStack(spacing: 8) {
                    ForEach(times, id: \.self) { t in
                        Text(t).font(.system(size: 17, weight: .bold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(Palette.tealDeep)
                            .padding(.horizontal, 14).padding(.vertical, 6).background(Capsule().fill(Palette.nextRow))
                    }
                }
            }
        }
    }

    private func card(_ item: Item) -> some View {
        let m = item.mosque
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                MasjidLogo(mosque: m, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.system(size: 19, weight: .bold)).lineLimit(2)
                    Text([Directory.cityOf(m), item.miles.map(Directory.distanceText)].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 15)).foregroundStyle(Palette.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            timesRow(item.times, loaded: app.days[m.slug] != nil)
            Button { Haptics.tap(); mapsFor = m } label: { Label("Get directions", systemImage: "location") }
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Palette.teal)
        }
        .padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Map

    private var map: some View {
        let pins = items.filter { $0.mosque.lat != nil && $0.mosque.lon != nil }
        return ZStack(alignment: .bottom) {
            Map(initialPosition: .automatic) {
                ForEach(pins) { item in
                    Annotation(item.mosque.name, coordinate: CLLocationCoordinate2D(latitude: item.mosque.lat ?? 0, longitude: item.mosque.lon ?? 0)) {
                        Button { Haptics.tap(); withAnimation(.easeOut(duration: 0.2)) { picked = item.mosque } } label: {
                            ZStack {
                                Circle().fill(picked?.slug == item.id ? Palette.coral : Palette.teal).frame(width: 40, height: 40)
                                DomeGlyph(filled: true, size: 20).foregroundStyle(.white)
                            }
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                        }
                    }
                }
            }
            .mapStyle(.standard)
            if let m = picked, let item = items.first(where: { $0.id == m.slug }) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(m.name).font(.system(size: 19, weight: .bold)).lineLimit(2)
                        Spacer()
                        Button { picked = nil } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(Palette.muted) }
                    }
                    timesRow(item.times, loaded: app.days[m.slug] != nil)
                    Button { Haptics.tap(); mapsFor = m } label: { Text("Get directions") }.buttonStyle(TealButtonStyle())
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.bg))
                .padding(.horizontal, 16).padding(.bottom, 14)
                .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            } else if pins.isEmpty {
                Text("No masjid on the map yet.").padding(14).background(Capsule().fill(Palette.bg)).padding(.bottom, 20)
            }
        }
    }
}
