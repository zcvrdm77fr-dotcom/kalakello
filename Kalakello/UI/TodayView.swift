import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(AppState.self) private var app
    @Query private var catches: [CatchRecord]
    @State private var showPlaces = false
    @State private var showAddCatch = false

    private let minuteTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop(phase: app.currentHour?.light)
                ScrollView {
                    VStack(spacing: 18) {
                        SpeciesPicker()
                        content
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                .refreshable { await app.load(force: true) }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showPlaces = true } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "location.fill")
                            Text(app.place.name).lineLimit(1)
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAddCatch = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title3)
                    }
                    .accessibilityLabel("Kirjaa saalis")
                }
            }
            .sheet(isPresented: $showPlaces) { PlacePickerView() }
            .sheet(isPresented: $showAddCatch) { AddCatchView() }
            .onReceive(minuteTimer) { _ in app.tick() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if app.forecast != nil {
            HeroSection()
            ServiceStrip(services: [.competition, .game, .depths, .lab, .ice])
            WeekSection()
            ConditionsGrid()
            WindowsSection()
            TimelineSection()
            AdviceSection()
            MatchSection(catches: catches, onAdd: { showAddCatch = true })
            Footnote()
        } else if case .failed(let message) = app.status {
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark").font(.largeTitle)
                Text(message).multilineTextAlignment(.center)
                Button("Yritä uudelleen") { Task { await app.load(force: true) } }
                    .buttonStyle(.borderedProminent)
            }
            .glass()
        } else {
            VStack(spacing: 14) {
                ProgressView()
                Text("Haetaan kalakeliä…").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 80)
        }
    }
}

// MARK: - Species

struct SpeciesPicker: View {
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Species.allCases) { s in
                let selected = app.species == s
                Button {
                    withAnimation(.snappy) { app.setSpecies(s) }
                } label: {
                    VStack(spacing: 4) {
                        Text(s.name).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.8)
                        if let c = app.currentHour, let value = FishingScore.score(c.conditions, species: s) {
                            Text("\(value)").font(.caption.monospacedDigit().bold())
                                .foregroundStyle(selected ? .black.opacity(0.75) : Theme.color(forScore: value))
                        }
                    }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(selected ? Theme.accent : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
                        .foregroundStyle(selected ? Color.black.opacity(0.85) : Color.white)
                }
                .buttonStyle(.plain)
            }
        }
        .sensoryFeedback(.selection, trigger: app.species)
    }
}

// MARK: - Hero

struct HeroSection: View {
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 18) {
                ScoreDial(score: app.currentScore).frame(width: 128, height: 128).padding(.leading, 3)
                VStack(alignment: .leading, spacing: 7) {
                    Text("KALAKELI NYT").tracking(1).font(.caption2.bold()).foregroundStyle(Theme.accent)
                    if let h = app.currentHour {
                        Text("\(Fmt.num(h.temp))°").font(.system(size: 38, weight: .bold, design: .rounded))
                        Label("\(TripPlan.compass(h.direction)) \(Fmt.num(h.wind, 1)) m/s", systemImage: "wind")
                        if let chance = h.rainChance {
                            Label("\(Fmt.num(chance)) %", systemImage: "cloud.rain.fill")
                        }
                    } else { Text("Tuntitieto puuttuu") }
                }.font(.subheadline.weight(.semibold)).minimumScaleFactor(0.75)
            }.frame(maxWidth: .infinity, alignment: .leading)
            if let best = app.windows.first {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("PARAS LÄHTÖ · 48 H").font(.caption2.bold()).tracking(1.1).foregroundStyle(Theme.accent)
                        Text("\(Fmt.dayLabel(best.start, app.timeZone, now: app.now)) \(Fmt.range(best.start, best.end, app.timeZone))")
                            .font(.headline).minimumScaleFactor(0.8)
                    }
                    Spacer()
                    ScorePill(score: best.score)
                }
            } else {
                Text("Ei lähtöaikaa valitulla rajauksella.").font(.footnote)
            }
            if app.isStale, let f = app.forecast {
                Label("Offline · päivitetty \(Fmt.dateTime(f.fetchedAt))", systemImage: "wifi.slash")
                    .foregroundStyle(Theme.amber).font(.footnote)
            }
        }
        .padding(18)
        .background { LakeArt(phase: app.currentHour?.light) }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.13)))
    }
}

private struct LakeArt: View {
    let phase: LightPhase?
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let night = phase == .night
            let glow = night ? Color(hex: 0xACD6FF) : Theme.amber
            let horizon = h * 0.62, sun = CGPoint(x: w * 0.91, y: horizon - 40)
            let frame = Path(CGRect(origin: .zero, size: size))
            context.fill(frame, with: .linearGradient(Gradient(colors: [Color(hex: 0x0B2634), night ? Color(hex: 0x1C4060) : Color(hex: 0x22666B)]), startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            context.fill(frame, with: .radialGradient(Gradient(colors: [glow.opacity(0.42), .clear]), center: sun, startRadius: 2, endRadius: 88))
            context.fill(Path(ellipseIn: CGRect(x: sun.x - 16, y: sun.y - 16, width: 32, height: 32)), with: .color(glow))
            for layer in 0...2 {
                var shore = Path()
                shore.move(to: CGPoint(x: 0, y: h))
                for i in 0...100 {
                    let x = w * CGFloat(i) / 100
                    let y = horizon - CGFloat(2 - layer) * 8 + sin(CGFloat(i) * 0.12 + CGFloat(layer) * 3) * 8
                    shore.addLine(to: CGPoint(x: x, y: y - CGFloat((i * 13 + layer) % 7)))
                }
                shore.addLine(to: CGPoint(x: w, y: h))
                shore.closeSubpath()
                context.fill(shore, with: .color(Color(hex: 0x061C28, opacity: 0.38 + Double(layer) * 0.26)))
            }
            for i in 0..<18 {
                let x = sun.x + sin(CGFloat(i) * 3.8) * 16
                let y = horizon + 9 + CGFloat(i) * 4
                let line = CGRect(x: x - 14, y: y, width: CGFloat(4 + (i*19) % 42), height: 1)
                context.fill(Path(line), with: .color(glow.opacity(0.25)))
            }
            context.fill(frame, with: .linearGradient(Gradient(colors: [Color(hex: 0x061824, opacity: 0.9), .clear]), startPoint: CGPoint(x: w * 0.35, y: 0), endPoint: CGPoint(x: w * 0.9, y: 0)))
        }.accessibilityHidden(true)
    }
}

// MARK: - Conditions

struct ConditionsGrid: View {
    @Environment(AppState.self) private var app

    var body: some View {
        if let c = app.currentHour {
            let moon = Moon.phase(at: app.now)
            let delta = c.pressureDelta
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                Tile(icon: "thermometer.medium", value: "\(Fmt.num(c.temp, 0))°", label: "Lämpötila")
                Tile(icon: "wind", value: "\(Fmt.num(c.wind, 1)) m/s", label: "Tuuli")
                Tile(icon: "cloud.fill", value: "\(Fmt.num(c.cloud, 0)) %", label: "Pilvisyys")
                Tile(icon: "gauge.medium", value: "\(Fmt.num(c.pressure, 0)) hPa", label: "Ilmanpaine")
                Tile(icon: trendIcon(delta), value: delta.map { "\(Fmt.signed($0)) hPa" } ?? "–", label: trendLabel(delta))
                Tile(icon: "wind", value: c.gust.map { "\(Fmt.num($0, 1)) m/s" } ?? "–", label: "Puuskat")
                Tile(icon: "drop.fill", value: c.rainMM.map { "\(Fmt.num($0, 1)) mm" } ?? "–", label: "Sademäärä")
                Tile(icon: "location.north.fill", value: TripPlan.compass(c.direction), label: "Tuuli suunnasta")
                Tile(icon: moon.symbol, value: "\(Fmt.num(moon.illumination * 100, 0)) %", label: moon.name)
            }
        }
    }

    private func trendIcon(_ delta: Double?) -> String {
        guard let d = delta else { return "arrow.right" }
        if d <= -0.5 { return "arrow.down.right" }
        if d >= 0.5 { return "arrow.up.right" }
        return "arrow.right"
    }

    private func trendLabel(_ delta: Double?) -> String {
        guard let d = delta else { return "Paineen trendi" }
        if d <= -0.5 { return "Laskeva (6 h)" }
        if d >= 0.5 { return "Nouseva (6 h)" }
        return "Tasainen (6 h)"
    }

    private struct Tile: View {
        let icon: String
        let value: String
        let label: String

        var body: some View {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title3).foregroundStyle(Theme.accent).frame(height: 24)
                Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
                Text(label).font(.caption2).foregroundStyle(.white.opacity(0.6)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
