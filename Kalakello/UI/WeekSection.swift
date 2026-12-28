import SwiftUI

struct WeekSection: View {
    @Environment(AppState.self) private var app
    @State private var selected: TripDay?

    var body: some View {
        if let f = app.forecast {
            let days = TripPlan.days(f, now: app.now, species: app.species,
                                     duration: app.windowHours, period: app.period)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle(text: "Viikon kalakeli", systemImage: "calendar")
                    Spacer()
                    Menu {
                        Picker("Kesto", selection: Binding(get: { app.windowHours }, set: { app.setWindowHours($0) })) {
                            ForEach(1...4, id: \.self) { Text("\($0) h").tag($0) }
                        }
                        Picker("Ajankohta", selection: Binding(get: { app.period }, set: { app.setPeriod($0) })) {
                            ForEach(DayPeriod.allCases) { p in Text(p.title).tag(p) }
                        }
                    } label: { Label("\(app.windowHours) h", systemImage: "slider.horizontal.3").font(.subheadline.bold()) }
                }
                Text("\(app.period.title) · Avaa päivä nähdäksesi tunnit").font(.caption).foregroundStyle(.secondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 9) {
                        ForEach(days) { day in
                            Button { selected = day } label: {
                                VStack(spacing: 8) {
                                    Text(Fmt.dayLabel(day.date, app.timeZone, now: app.now)).font(.caption.bold())
                                    ScorePill(score: day.best?.score)
                                    Text(day.best.map { Fmt.range($0.start, $0.end, app.timeZone) } ?? "–")
                                        .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                }.padding(.vertical, 12).frame(minWidth: 94)
                                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
                            }.buttonStyle(.plain)
                        }
                    }
                }.scrollIndicators(.hidden)
            }.sheet(item: $selected) { day in TripDetail(day: day) }
        }
    }
}

private struct TripDetail: View {
    let day: TripDay
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Date?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let best = day.best {
                        HStack {
                            ScorePill(score: best.score)
                            Text(Fmt.range(best.start, best.end, app.timeZone)).font(.title3.bold())
                            Spacer()
                            ShareLink(item: "FastFishing · \(app.species.name) · \(app.place.name)\n\(Fmt.dateTime(best.start, app.timeZone)) – \(Fmt.hm(best.end, app.timeZone)) · \(best.score) p.\n\(Fmt.num(best.avgTemp)) °C · \(Fmt.num(best.avgWind, 1)) m/s") {
                                Label("Jaa reissu", systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
                            }
                        }
                    } else { Text("Valitulla kestolla ja ajankohdalla ei ole sopivaa lähtöä.") }
                    if let sun = day.sun {
                        HStack {
                            Label(sun.sunrise.map { Fmt.hm($0, app.timeZone) } ?? "–", systemImage: "sunrise.fill")
                            Spacer()
                            Label(sun.sunset.map { Fmt.hm($0, app.timeZone) } ?? "–", systemImage: "sunset.fill")
                        }.foregroundStyle(Theme.amber)
                    }
                } header: { Text("\(app.species.name) · \(app.place.name)") }
                if let point = day.hours.first(where: { $0.timestamp == (selection ?? day.best?.start) }) ?? day.hours.first {
                    let tip = app.species.advice(for: point.conditions)
                    Section("Klo \(Fmt.hm(point.timestamp, app.timeZone)) · viehevinkki") {
                        Text(tip.lure).font(.headline)
                        Text("\(tip.color) · \(tip.depth)\n\(tip.technique)").font(.subheadline)
                    }
                }
                Section("Valitse tunti") {
                    ForEach(day.hours) { point in
                        Button { selection = point.timestamp } label: {
                            hourRow(point)
                        }.buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle(Fmt.dayLabel(day.date, app.timeZone, now: app.now))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Valmis") { dismiss() } }
        }
    }

    private func hourRow(_ h: HourPoint) -> some View {
        let active = h.timestamp == (selection ?? day.best?.start ?? day.hours.first?.timestamp)
        let gust = h.gust.map { Fmt.num($0, 1) } ?? "–"
        let chance = h.rainChance.map { Fmt.num($0) + " %" } ?? "–"
        let amount = h.rainMM.map { Fmt.num($0, 1) + " mm" } ?? "–"
        return HStack(spacing: 12) {
            Text(Fmt.hm(h.timestamp, app.timeZone)).font(.subheadline.monospacedDigit().bold())
                .foregroundStyle(active ? Theme.accent : .white)
            VStack(alignment: .leading, spacing: 5) {
                Text("\(Fmt.num(h.temp))° · \(TripPlan.compass(h.direction)) \(Fmt.num(h.wind, 1)) m/s")
                Text("Puuskat \(gust) m/s").foregroundStyle(.secondary)
                Label("\(chance) · \(amount)", systemImage: "drop.fill").foregroundStyle(.secondary)
            }.font(.caption)
            Spacer()
            ScorePill(score: FishingScore.score(h.conditions, species: app.species))
        }.contentShape(Rectangle())
    }
}
