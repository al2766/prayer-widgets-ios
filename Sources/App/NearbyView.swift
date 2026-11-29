import SwiftUI
import MapKit
import CoreLocation
import Shared

/// The "Nearby" pane of the Masjids tab: every masjid we have, closest first when the phone's location is allowed,
/// otherwise the chosen city grouped by area. Each row shows the next prayer, the Jummah time(s) and a directions button.
struct NearbyView: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var loc: UserLocation
    let open: (Mosque) -> Void
    let directions: (Mosque) -> Void

    /// "" means "Near me" (no city chosen).
    @AppStorage("nearbyCity") private var storedCity = ""
    @State private var showMap = false
    @State private var onlyJummah = false
    @State private var pickCity = false
    @State private var picked: Mosque?
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)

    private struct Item: Identifiable {
        let mosque: Mosque
        let miles: Double?
        var id: String { mosque.slug }
    }
    private struct AreaBlock: Identifiable {
        let title: String?
        let items: [Item]
        var id: String { title ?? "all" }
    }

    // MARK: Where the user is

    private var cities: [String] { Directory.cities(app.mosques) }
    private var located: Bool { loc.coordinate != nil }
    private var denied: Bool { loc.status == .denied || loc.status == .restricted }

    /// The city being shown, or nil for "Near me" (or when none is known yet).
    private var city: String? {
        if !storedCity.isEmpty, cities.contains(storedCity) { return storedCity }
        if located { return nil }
        if let p = app.place, cities.contains(LocalTimes.shortName(p)) { return LocalTimes.shortName(p) }
        return nil
    }
    private var needsCity: Bool { city == nil && !located }

    private var items: [Item] {
        var out = app.mosques.filter { city == nil || Directory.cityOf($0) == city }.map { m -> Item in
            var miles: Double?
            if let c = loc.coordinate, let lat = m.lat, let lon = m.lon {
                miles = Directory.miles(fromLat: c.latitude, lon: c.longitude, toLat: lat, lon: lon)
            }
            return Item(mosque: m, miles: miles)
        }
        if onlyJummah { out = out.filter { !(app.days[$0.mosque.slug]?.jumuah ?? []).isEmpty } }
        if located { out.sort { ($0.miles ?? .infinity) < ($1.miles ?? .infinity) } }
        else { out.sort { ($0.mosque.area ?? "~", $0.mosque.name) < ($1.mosque.area ?? "~", $1.mosque.name) } }
        return out
    }

    /// Closest-first lists are one block; a city without a location is grouped by area to scroll faster.
    private var sections: [AreaBlock] {
        let list = items
        guard !located else { return [AreaBlock(title: nil, items: list)] }
        let areas = Set(list.map { $0.mosque.area ?? "" })
        guard areas.count > 1 else { return [AreaBlock(title: nil, items: list)] }
        return areas.sorted { ($0.isEmpty ? "~" : $0) < ($1.isEmpty ? "~" : $1) }.map { a in
            AreaBlock(title: a.isEmpty ? "Other" : a, items: list.filter { ($0.mosque.area ?? "") == a })
        }
    }

    // MARK: Body

    var body: some View {
        VStack(spacing: 12) {
            controls
            if needsCity { prompt } else if showMap { map } else { list }
        }
        .task { if loc.status == .notDetermined { loc.requestAccess() } }
        .onChange(of: loc.status) { _, s in
            if (s == .denied || s == .restricted), needsCity { pickCity = true }
            resetCamera()
        }
        .onAppear { if denied && needsCity { pickCity = true } }
        .onChange(of: storedCity) { _, _ in resetCamera(); picked = nil }
        .sheet(isPresented: $pickCity) { CityPickSheet(cities: cities, mosques: app.mosques, current: city) { storedCity = $0 } }
    }

    private func resetCamera() {
        camera = (loc.allowed && storedCity.isEmpty) ? .userLocation(fallback: .automatic) : .automatic
    }

    // MARK: Controls: city, list or map, filter

    private var controls: some View {
        HStack(spacing: 10) {
            Menu {
                if loc.allowed { Button { storedCity = "" } label: { Label("Near me", systemImage: storedCity.isEmpty ? "checkmark" : "location") } }
                ForEach(cities, id: \.self) { c in
                    Button { storedCity = c } label: { Label(c, systemImage: city == c && !storedCity.isEmpty ? "checkmark" : "building.2") }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "mappin").font(.system(size: 16, weight: .semibold))
                    Text(city ?? (located ? "Near me" : "Choose a city")).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Palette.tealDeep).padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(Palette.surface))
            }
            .accessibilityLabel("City")

            HStack(spacing: 2) {
                modeButton("list.bullet", label: "List", on: !showMap) { showMap = false }
                modeButton("map", label: "Map", on: showMap) { showMap = true; resetCamera() }
            }
            .padding(3).background(Capsule().fill(Palette.surface))

            Menu {
                Toggle("Only masjids with Jummah times", isOn: $onlyJummah)
            } label: {
                Image(systemName: "line.3.horizontal.decrease").font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(onlyJummah ? Color.white : Palette.tealDeep)
                    .frame(width: 48, height: 48).background(Circle().fill(onlyJummah ? Palette.tealDeep : Palette.surface))
            }
            .accessibilityLabel("Filter")
        }
        .padding(.horizontal, 16).padding(.bottom, 6)
    }

    private func modeButton(_ icon: String, label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); withAnimation(.easeInOut(duration: 0.2)) { action() } } label: {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                .foregroundStyle(on ? Color.white : Palette.tealDeep)
                .frame(width: 42, height: 42).background(Circle().fill(on ? Palette.tealDeep : Color.clear))
        }
        .accessibilityLabel(label)
    }

    // MARK: Ask for location or a city

    private var prompt: some View {
        VStack(spacing: 16) {
            Image(systemName: "location.circle").font(.system(size: 54)).foregroundStyle(Palette.teal)
            if loc.status == .notDetermined {
                Text("Allow your location to see the masjids closest to you.").font(.system(size: 19, weight: .semibold))
                Button { Haptics.tap(); loc.requestAccess() } label: { Text("Allow location") }.buttonStyle(TealButtonStyle())
            } else if denied {
                Text("Location is off. Choose a city to see its masjids, or turn location on in Settings.").font(.system(size: 18, weight: .semibold))
                Button { Haptics.tap(); if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: { Text("Open Settings") }
                    .buttonStyle(SoftButtonStyle())
            } else {
                HStack(spacing: 10) { ProgressView(); Text("Finding your location…").font(.system(size: 18, weight: .semibold)) }
            }
            Button { Haptics.tap(); pickCity = true } label: { Text("Choose a city") }.buttonStyle(TealButtonStyle())
        }
        .multilineTextAlignment(.center).foregroundStyle(Palette.text)
        .padding(24).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Palette.surface))
        .padding(.horizontal, 20).padding(.top, 20)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: List

    private var list: some View {
        ScrollView {
            TimelineView(.periodic(from: Date(), by: 60)) { ctx in
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(sections) { s in
                        if let t = s.title {
                            Text(t.uppercased()).font(.system(size: 13, weight: .bold)).tracking(0.8).foregroundStyle(Palette.muted)
                                .padding(.top, 18).padding(.bottom, 4)
                        }
                        ForEach(s.items) { item in
                            NearbyRow(mosque: item.mosque, miles: item.miles, now: ctx.date, open: open, directions: directions)
                            Divider().overlay(Palette.line)
                        }
                    }
                    if items.isEmpty {
                        Text(app.mosques.isEmpty ? "Loading masjids…" : "No masjids match.")
                            .foregroundStyle(Palette.muted).frame(maxWidth: .infinity).padding(.top, 40)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 8)
            }
        }
        .refreshable { await app.loadMosques() }
        .tabBarClearance()
    }

    // MARK: Map

    private var map: some View {
        let pins = items.filter { $0.mosque.lat != nil && $0.mosque.lon != nil }
        return ZStack(alignment: .bottom) {
            Map(position: $camera) {
                UserAnnotation()      // the blue dot and accuracy circle, as in Apple Maps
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
            .mapControls { MapUserLocationButton(); MapCompass(); MapScaleView() }
            .id(loc.allowed)
            if let m = picked {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(m.name).font(.system(size: 19, weight: .bold)).lineLimit(2)
                        Spacer()
                        Button { picked = nil } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(Palette.muted) }
                            .accessibilityLabel("Close")
                    }
                    TimelineView(.periodic(from: Date(), by: 60)) { ctx in
                        NearbyStrip(day: app.days[m.slug], now: ctx.date)
                    }
                    HStack(spacing: 10) {
                        Button { Haptics.tap(); open(m) } label: { Text("Times") }.buttonStyle(SoftButtonStyle())
                        Button { Haptics.tap(); directions(m) } label: { Label("Directions", systemImage: "location") }.buttonStyle(TealButtonStyle())
                    }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.bg))
                .padding(.horizontal, 16).padding(.bottom, 110)
                .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
                .task(id: m.slug) { if app.days[m.slug] == nil { await app.loadDay(m.slug) } }
            } else if pins.isEmpty {
                Text("No masjid on the map yet.").padding(14).background(Capsule().fill(Palette.bg)).padding(.bottom, 110)
            }
        }
    }
}

/// One masjid in the Nearby list.
private struct NearbyRow: View {
    @EnvironmentObject var app: AppState
    let mosque: Mosque
    let miles: Double?
    let now: Date
    let open: (Mosque) -> Void
    let directions: (Mosque) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                HStack(spacing: 14) {
                    MasjidLogo(mosque: mosque, size: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(mosque.name).font(.system(size: 20, weight: .bold)).foregroundStyle(Palette.text).multilineTextAlignment(.leading).lineLimit(2)
                        let sub = [miles.map(Directory.distanceText), mosque.area].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                        if !sub.isEmpty { Label(sub, systemImage: "mappin").labelStyle(.titleAndIcon).font(.system(size: 15)).foregroundStyle(Palette.muted).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
                .onTapGesture { open(mosque) }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)

                Button { Haptics.tap(); directions(mosque) } label: {
                    Image(systemName: "location").font(.system(size: 19)).foregroundStyle(Palette.teal)
                        .frame(width: 46, height: 46).background(Circle().fill(Palette.tealSoft))
                }
                .accessibilityLabel("Directions to \(mosque.name)")
            }
            NearbyStrip(day: app.days[mosque.slug], now: now)
                .padding(.horizontal, 18).padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.tealSoft.opacity(0.7)))
        }
        .padding(.vertical, 20)
        .task { if app.days[mosque.slug] == nil { await app.loadDay(mosque.slug) } }
    }
}

/// "Asr 16:55 | Jummah 13:00 13:45": the next prayer's jama'ah time (start when none is published) and the Friday times.
/// No "Next prayer" label: the prayer name and time say it.
private struct NearbyStrip: View {
    let day: PrayerResponse?
    let now: Date

    var body: some View {
        if let day {
            let next = TimeLogic.next(day, after: now)
            // After the last prayer the Studio has no times for tomorrow yet, so Fajr is shown as "usually" today's time. Never as a fact.
            let tomorrow = (next == nil && TimeLogic.isToday(day, now: now)) ? TimeLogic.schedule(day).first : nil
            let jumuah = day.jumuah.sorted()
            if next == nil && tomorrow == nil && jumuah.isEmpty {
                Text("Times not up to date").font(.system(size: 15)).foregroundStyle(Palette.muted)
            } else {
                HStack(alignment: .center, spacing: 18) {
                    if let next {
                        prayerBlock(title: next.row.prayer.title, time: next.row.main ?? "–", caption: nil)
                    } else if let t = tomorrow {
                        prayerBlock(title: "\(t.row.prayer.title) tomorrow", time: t.row.main ?? "–", caption: "usually")
                    }
                    if (next != nil || tomorrow != nil) && !jumuah.isEmpty { Rectangle().fill(Palette.line).frame(width: 1, height: 48) }
                    if !jumuah.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Jummah", systemImage: "calendar").font(.system(size: 15, weight: .semibold)).foregroundStyle(Palette.tealDeep)
                            HStack(spacing: 8) {
                                ForEach(jumuah, id: \.self) { t in
                                    Text(t).font(.system(size: 16, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(Palette.tealDeep)
                                        .padding(.horizontal, 12).padding(.vertical, 5).background(Capsule().fill(Color.white.opacity(0.8)))
                                }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        } else {
            Text("Loading times…").font(.system(size: 15)).foregroundStyle(Palette.muted)
        }
    }

    private func prayerBlock(title: String, time: String, caption: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                DomeGlyph(size: 16)
                Text(title).font(.system(size: 16, weight: .semibold)).lineLimit(1)
            }
            .foregroundStyle(Palette.tealDeep)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let caption { Text(caption).font(.system(size: 14)).foregroundStyle(Palette.muted) }
                Text(time).font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(Palette.text)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// "Choose a city": the cities that have masjids, with how many.
struct CityPickSheet: View {
    let cities: [String]
    let mosques: [Mosque]
    let current: String?
    let onChoose: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Choose a city").font(.system(size: 26, weight: .bold))
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(cities, id: \.self) { c in
                        Button { Haptics.tap(); onChoose(c); dismiss() } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "building.2").font(.system(size: 18)).foregroundStyle(Palette.teal).frame(width: 30)
                                Text(c).font(.system(size: 19, weight: .medium)).foregroundStyle(Palette.text)
                                Spacer()
                                Text("\(mosques.filter { Directory.cityOf($0) == c }.count)").font(.system(size: 16)).foregroundStyle(Palette.muted)
                                if current == c { Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(Palette.teal) }
                            }
                            .padding(.vertical, 12).contentShape(Rectangle())
                        }
                        Divider().overlay(Palette.line)
                    }
                }
            }
        }
        .padding(.horizontal, 22).padding(.top, 26)
        .background(Palette.bg.ignoresSafeArea())
        .presentationDetents([.fraction(0.75), .large])
        .presentationDragIndicator(.visible)
    }
}
