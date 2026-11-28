// Supplied presentation library (ChatGPT, from Mohammed's design references). Local changes: split a slow-to-compile expression in the column layouts,
// added a caption parameter, matched the centred layout to the reference, top-aligned the split layout and let the timeline hills reach the edges.
import SwiftUI

// Presentation only. Supply verified prayer times from the existing timeline entry.
public struct PrayerDisplay: Identifiable {
    public let name: String
    public let start: String
    public let jamaah: String?
    public var id: String { name }
    public init(_ name: String, _ start: String, _ jamaah: String? = nil) {
        self.name = name; self.start = start; self.jamaah = jamaah
    }
}
public struct PrayerPalette {
    public var background: Color
    public var accent: Color
    public var ink: Color
    public init(background: Color = Color(red: 0.015, green: 0.25, blue: 0.20), accent: Color = Color(red: 0.62, green: 0.84, blue: 0.74), ink: Color = Color(red: 0.98, green: 0.97, blue: 0.94)) {
        self.background = background; self.accent = accent; self.ink = ink
    }
}
public enum PrayerLayout: String, CaseIterable {
    case ring, landscape, centered, arch, icon, editorial, compactPairs, compactHeaders, compactRows, panorama, splitArch, timeline, cards, cityTable, cityTimeline
}
private struct PaintedArch: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let w = r.width, h = r.height
        p.move(to: CGPoint(x: 0,y:h)); p.addLine(to: CGPoint(x:0,y:h*0.39))
        p.addCurve(to: CGPoint(x:w*0.07,y:h*0.32), control1: CGPoint(x:0,y:h*0.35),control2: CGPoint(x:w*0.025,y:h*0.33))
        p.addCurve(to: CGPoint(x:w*0.5,y:0),control1: CGPoint(x:w*0.04,y:h*0.15),control2: CGPoint(x:w*0.39,y:h*0.12))
        p.addCurve(to: CGPoint(x:w*0.93,y:h*0.32),control1: CGPoint(x:w*0.61,y:h*0.12),control2: CGPoint(x:w*0.96,y:h*0.15))
        p.addCurve(to: CGPoint(x:w,y:h*0.39),control1: CGPoint(x:w*0.975,y:h*0.33),control2: CGPoint(x:w,y:h*0.35))
        p.addLine(to: CGPoint(x:w,y:h)); p.closeSubpath(); return p
    }
}
private struct Skyline: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x*r.width,y:y*r.height) }
        func line(_ x: CGFloat,_ y: CGFloat) { p.addLine(to:pt(x,y)) }
        func dome(_ x: CGFloat,_ w: CGFloat,_ y: CGFloat,_ top: CGFloat) {
            line(x,y); p.addCurve(to:pt(x+w/2,top),control1:pt(x-w*0.08,y-(y-top)*0.65),control2:pt(x+w*0.38,top+(y-top)*0.35))
            p.addCurve(to:pt(x+w,y),control1:pt(x+w*0.62,top+(y-top)*0.35),control2:pt(x+w*1.08,y-(y-top)*0.65))
        }
        func tower(_ x: CGFloat,_ top: CGFloat) {
            line(x,0.85); line(x,top+0.19); line(x-0.018,top+0.19); line(x-0.018,top+0.14); line(x,top+0.14)
            p.addCurve(to:pt(x+0.025,top),control1:pt(x-0.01,top+0.07),control2:pt(x+0.025,top+0.045))
            p.addCurve(to:pt(x+0.05,top+0.14),control1:pt(x+0.025,top+0.045),control2:pt(x+0.06,top+0.07))
            line(x+0.068,top+0.14); line(x+0.068,top+0.19); line(x+0.05,top+0.19); line(x+0.05,0.85)
        }
        p.move(to:pt(0,1)); line(0,0.89); tower(0.08,0.31); dome(0.17,0.15,0.83,0.57); dome(0.32,0.36,0.78,0.14); dome(0.69,0.13,0.83,0.57); tower(0.86,0.22); line(1,0.89); line(1,1); p.closeSubpath(); return p
    }
}
private struct Hill: Shape {
    var front: Bool
    func path(in r: CGRect) -> Path {
        let w=r.width,h=r.height; var p=Path(); p.move(to:CGPoint(x:0,y:h*0.55))
        if front { p.addCurve(to:CGPoint(x:w,y:h*0.38),control1:CGPoint(x:w*0.44,y:-h*0.2),control2:CGPoint(x:w*0.48,y:h*1.5)) }
        else { p.addCurve(to:CGPoint(x:w,y:h*0.45),control1:CGPoint(x:w*0.32,y:-h*0.9),control2:CGPoint(x:w*0.58,y:h*1.5)) }
        p.addLine(to:CGPoint(x:w,y:h)); p.addLine(to:CGPoint(x:0,y:h)); p.closeSubpath(); return p
    }
}
public struct PrayerWidgetDesign: View {
    public let layout: PrayerLayout
    public let prayers: [PrayerDisplay]
    public let focus: PrayerDisplay
    public var showJamaah: Bool
    public var city: String
    public var sunrise: String?
    public var progress: Double?
    public var caption: String
    public var palette: PrayerPalette
    public init(layout: PrayerLayout, prayers: [PrayerDisplay], focus: PrayerDisplay, showJamaah: Bool = true, city: String = "", sunrise: String? = nil, progress: Double? = nil, caption: String = "Next Prayer", palette: PrayerPalette = .init()) {
        self.layout=layout; self.prayers=prayers; self.focus=focus; self.showJamaah=showJamaah; self.city=city; self.sunrise=sunrise; self.progress=progress; self.caption=caption; self.palette=palette
    }
    private var jam: String? { showJamaah ? focus.jamaah : nil }
    private var five: [PrayerDisplay] { Array(prayers.filter { $0.name.lowercased() != "sunrise" }.prefix(5)) }
    private func label(_ s:String,_ size:CGFloat, serif:Bool=false) -> some View {
        Text(s).font(serif ? .system(size:size,design:.serif).italic() : .system(size:size,weight:.medium)).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(palette.ink)
    }
    private func time(_ s:String,_ size:CGFloat) -> some View {
        Text(s).font(.system(size:size,weight:.semibold,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(palette.ink)
    }
    private func chip<V:View>(@ViewBuilder _ content:()->V) -> some View { content().padding(.horizontal,5).padding(.vertical,3).background(palette.accent.opacity(0.24),in:Capsule()) }
    private func symbol(_ name:String) -> String {
        switch name.lowercased() { case "sunrise": return "sunrise"; case "dhuhr": return "sun.max"; case "asr": return "cloud.sun"; case "maghrib": return "sunset"; default:return "moon.stars.fill" }
    }
    private func icon(_ name:String,_ size:CGFloat) -> some View { Image(systemName:symbol(name)).font(.system(size:size,weight:.light)).foregroundStyle(palette.ink).accessibilityHidden(true) }
    private var hills: some View { ZStack { Hill(front:false).fill(LinearGradient(colors:[palette.accent.opacity(0.65),palette.accent.opacity(0.12)],startPoint:.leading,endPoint:.trailing)); Hill(front:true).fill(palette.background.opacity(0.8)) }.accessibilityHidden(true) }
    private var archArt: some View {
        GeometryReader { g in
            ZStack(alignment:.bottom) {
                PaintedArch().fill(LinearGradient(colors:[palette.background,palette.accent.opacity(0.85)],startPoint:.top,endPoint:.bottom))
                PaintedArch().stroke(palette.accent.opacity(0.85),lineWidth:1.2)
                Image(systemName:"moon.stars.fill").font(.system(size:g.size.width*0.26)).foregroundStyle(palette.ink).position(x:g.size.width*0.5,y:g.size.height*0.48)
                Skyline().fill(palette.background).frame(height:g.size.height*0.43)
            }.clipShape(PaintedArch())
        }.accessibilityHidden(true)
    }
    private func focusText(_ width:CGFloat,_ height:CGFloat, showCaption:Bool=true) -> some View {
        VStack(spacing:3) {
            if showCaption { label(caption,min(13,height*0.11)) }
            label(focus.name,min(32,height*0.24),serif:true)
            time(focus.start,min(width*0.29,height*0.36))
            if let j=jam { chip { HStack(spacing:4) { label("Jama’ah",11); time(j,14) } } }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    private func focusLayout(_ w:CGFloat,_ h:CGFloat) -> some View {
        ZStack {
            switch layout {
            case .ring:
                let d=min(w,h)-14
                Circle().stroke(palette.accent.opacity(0.35),lineWidth:3).frame(width:d,height:d)
                if let progress=progress { Circle().trim(from:0,to:CGFloat(max(0,min(1,progress)))).stroke(palette.ink,style:StrokeStyle(lineWidth:3,lineCap:.round)).rotationEffect(.degrees(-90)).frame(width:d,height:d) }
                VStack(spacing:1) { icon(focus.name,d*0.13); label(caption == "Next Prayer" ? "Next" : caption,10); label(focus.name,d*0.15,serif:true); time(focus.start,d*0.19); if let j=jam { Rectangle().fill(palette.accent).frame(width:d*0.48,height:0.7); time(j,d*0.12) } }
            case .arch:
                HStack(spacing:9) { archArt.frame(width:w*0.32,height:h*0.77); Rectangle().fill(palette.accent.opacity(0.6)).frame(width:0.7,height:h*0.84); focusText(w*0.57,h*0.85) }.padding(10)
            case .landscape:
                VStack { Spacer(); ZStack(alignment:.bottomTrailing) { Skyline().fill(palette.accent.opacity(0.75)).frame(width:w*0.34,height:h*0.27).padding(.trailing,8); hills.frame(height:h*0.19) } }
                VStack(spacing:5) { label(focus.name,min(30,h*0.22),serif:true); chip { HStack { label("Start",12); Spacer(minLength:4); time(focus.start,22) } }; if let j=jam { chip { HStack { label("Jama’ah",11); Spacer(minLength:4); time(j,20) } } }; Spacer(minLength:h*0.22) }.padding(13)
            case .icon:
                VStack(spacing:4) { icon(focus.name,h*0.23); label(focus.name,h*0.17,serif:true); time(focus.start,h*0.22); if let j=jam { Rectangle().fill(palette.accent).frame(width:w*0.55,height:0.7); time(j,h*0.14).opacity(0.85) } }.padding(9)
            case .editorial:
                VStack { Spacer(); hills.frame(height:h*0.2) }
                HStack { VStack(alignment:.leading,spacing:3) { HStack(spacing:7) { label(caption,13); Rectangle().fill(palette.ink.opacity(0.4)).frame(width:w*0.22,height:0.7) }; label(focus.name,28,serif:true); time(focus.start,min(42,h*0.28)); if let j=jam { chip { label("Jama’ah \(j)",13) } } }; Spacer(); VStack { icon(focus.name,32); Spacer() } }.padding(16).frame(maxHeight:.infinity,alignment:.top)
            default:
                VStack { Spacer(); hills.frame(height:h*0.2) }
                VStack(spacing:4) {
                    Text(caption).font(.system(size:11,weight:.semibold)).foregroundStyle(palette.ink).padding(.horizontal,11).padding(.vertical,3).background(palette.ink.opacity(0.14),in:Capsule())
                    HStack(spacing:7) { Rectangle().fill(palette.ink.opacity(0.45)).frame(height:0.7); label(focus.name,min(26,h*0.19),serif:true).fixedSize(); Rectangle().fill(palette.ink.opacity(0.45)).frame(height:0.7) }
                    time(focus.start,min(w*0.29,h*0.30))
                    if let j=jam { Text("Jama’ah \(j)").font(.system(size:11,weight:.semibold,design:.rounded)).monospacedDigit().foregroundStyle(palette.ink).padding(.horizontal,10).padding(.vertical,3).overlay(Capsule().stroke(palette.ink.opacity(0.75),lineWidth:1)) }
                }.padding(.horizontal,10).padding(.top,10).padding(.bottom,h*0.16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
            }
        }
    }
    private func row(_ p:PrayerDisplay, size:CGFloat, paired:Bool=true, capsule:Bool=false) -> some View {
        HStack(spacing:4) {
            label(p.name,size,serif:layout != .cityTable && layout != .compactRows).frame(maxWidth:.infinity,alignment:.leading)
            if capsule { chip { time(p.start,size) }.frame(width:size*3.1) } else { time(p.start,size).frame(width:size*3.1) }
            if showJamaah && paired { if capsule { chip { time(p.jamaah ?? "—",size*0.88) }.frame(width:size*3) } else { time(p.jamaah ?? "—",size*0.9).frame(width:size*3) } }
        }.padding(.horizontal,layout == .compactRows ? 5:0).padding(.vertical,2).background(layout == .compactRows || (layout == .cityTable && p.id == focus.id) ? palette.accent.opacity(0.19):Color.clear,in:Capsule())
    }
    private func table(_ w:CGFloat,_ h:CGFloat) -> some View {
        let size=min(16,min(w/(showJamaah ? 12:9),h/10))
        return VStack(spacing:2) {
            if layout == .cityTable { HStack { label(city,w < 200 ? 12 : 15); Spacer(minLength:4); if let s=sunrise { if w < 200 { HStack(spacing:2) { Image(systemName:"sunrise").font(.system(size:9)); label(s,9) }.fixedSize() } else { label("Sunrise \(s)",9).fixedSize() } } } }
            if layout == .compactHeaders || layout == .cityTable { HStack(spacing:4) { Spacer(); label("Start",9).frame(width:size*3.1); if showJamaah { label("Jama’ah",9).frame(width:size*3) } } }
            ForEach(five) { p in row(p,size:size,capsule:layout == .compactPairs || layout == .compactHeaders).frame(maxHeight:.infinity) }
        }.padding(10)
    }
    private var isTimelineLayout: Bool { layout == .timeline || layout == .cityTimeline }
    private func panoramaHeader(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Ellipse().fill(RadialGradient(colors: [palette.accent.opacity(0.65), .clear], center: .center, startRadius: 0, endRadius: w * 0.29))
            Skyline().fill(palette.background).frame(width: w * 0.42, height: h * 0.23)
            Image(systemName: "moon.stars.fill").font(.system(size: 15)).offset(y: -h * 0.18)
        }.frame(height: h * 0.28)
    }
    private func cityHeader() -> some View {
        HStack { label(city, 15); Spacer(); if let s = sunrise { label("Sunrise \(s)", 10) } }
    }
    private func dot(_ p: PrayerDisplay) -> some View {
        ZStack {
            Rectangle().fill(palette.accent).frame(height: 1)
            Circle().fill(p.id == focus.id ? palette.ink : palette.background).overlay(Circle().stroke(palette.ink, lineWidth: 1)).frame(width: 9, height: 9)
        }.frame(height: 12)
    }
    private func columnBackground(_ p: PrayerDisplay) -> Color {
        (layout == .cards || (layout == .cityTimeline && p.id == focus.id)) ? palette.accent.opacity(0.14) : Color.clear
    }
    private func column(_ p: PrayerDisplay, _ cw: CGFloat) -> some View {
        VStack(spacing: 5) {
            if layout == .cards { icon(p.name, min(23, cw * 0.4)) }
            label(p.name, min(14, cw * 0.23), serif: layout != .cityTimeline)
            if isTimelineLayout { dot(p) }
            time(p.start, min(22, cw * 0.31))
            if showJamaah { chip { time(p.jamaah ?? "—", min(14, cw * 0.23)) } }
        }
        .frame(width: cw).frame(maxHeight: .infinity)
        .background(columnBackground(p), in: RoundedRectangle(cornerRadius: 10))
    }
    private func columns(_ w: CGFloat, _ h: CGFloat) -> some View {
        let cw = (w - 20 - 4 * 4) / 5
        return ZStack(alignment: .bottom) {
            if layout == .timeline { hills.frame(height: h * 0.22) }
            VStack(spacing: 4) {
                if layout == .panorama { panoramaHeader(w, h) }
                if layout == .cityTimeline { cityHeader() }
                HStack(spacing: 4) { ForEach(five) { p in column(p, cw) } }
            }.padding(10).padding(.bottom, layout == .timeline ? h * 0.12 : 0)
        }
    }
    private func splitRow(_ p: PrayerDisplay, _ size: CGFloat, _ rowH: CGFloat, narrow: Bool) -> some View {
        HStack(spacing: narrow ? 2 : 4) {
            label(p.name, size, serif: true).frame(maxWidth: .infinity, alignment: .leading)
            time(p.start, size)
            if showJamaah { time(p.jamaah ?? "—", size * (narrow ? 0.9 : 0.82)).padding(.horizontal, narrow ? 3 : 5).padding(.vertical, 2).background(palette.accent.opacity(0.24), in: Capsule()) }
        }
        .padding(.horizontal, narrow ? 5 : 8).frame(height: rowH)
        .background(palette.accent.opacity(0.14), in: Capsule())
    }
    private func split(_ w: CGFloat, _ h: CGFloat) -> some View {
        let narrow = w < 320
        let size = min(15, (w - (narrow ? 60 : 70)) / (showJamaah ? (narrow ? 19 : 23) : 17))
        let rowH = (h - 18 - 8 - 10) / 3
        let left = Array(five.prefix(3)), right = Array(five.dropFirst(3))
        return HStack(spacing: narrow ? 5 : 7) {
            archArt.frame(width: w * (narrow ? 0.12 : 0.16), height: h * 0.8)
            VStack(spacing: 5) { ForEach(left) { p in splitRow(p, size, rowH, narrow: narrow) }; Spacer(minLength: 0) }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            Rectangle().fill(palette.accent.opacity(0.6)).frame(width: 0.7, height: h * 0.75)
            VStack(spacing: 5) { ForEach(right) { p in splitRow(p, size, rowH, narrow: narrow) }; Spacer(minLength: 0) }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }.padding(9).padding(.vertical, 4)
    }
    public var body: some View {
        GeometryReader { g in
            ZStack {
                LinearGradient(colors:[palette.background,palette.background.opacity(0.94)],startPoint:.topLeading,endPoint:.bottomTrailing)
                switch layout {
                case .compactPairs,.compactHeaders,.compactRows,.cityTable: table(g.size.width,g.size.height)
                case .panorama,.timeline,.cards,.cityTimeline: columns(g.size.width,g.size.height)
                case .splitArch: split(g.size.width,g.size.height)
                default: focusLayout(g.size.width,g.size.height)
                }
            }.foregroundStyle(palette.ink).clipped()
        }
    }
}
