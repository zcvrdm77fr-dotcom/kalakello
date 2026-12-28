import SwiftUI

struct ComparePlaces: View {
    @Environment(AppState.self) private var app
    let places: [Place]
    let finish: () -> Void
    @State private var choices: Set<Place> = []
    @State private var loading = false
    @State private var run = 0
    @State private var results: [PlaceResult] = []

    private struct PlaceResult: Identifiable {
        let place: Place
        let forecast: Forecast?
        let best: RankedWindow?
        var id: String { place.cacheKey }
    }

    var body: some View {
        List {
            Section {
                Label(app.place.name, systemImage: "scope").foregroundStyle(Theme.accent)
                ForEach(places, id: \.cacheKey) { place in
                    Button {
                        results.removeAll()
                        if choices.contains(place) { choices.remove(place) } else { choices.insert(place) }
                    } label: {
                        Label(place.name, systemImage: choices.contains(place) ? "checkmark.circle.fill" : "circle")
                    }
                    .disabled(loading || (choices.count >= 3 && !choices.contains(place)))
                }
                if loading {
                    ProgressView("Vertaillaan ennusteita…")
                } else {
                    Button("Vertaa lähtöaikoja") { run += 1 }.disabled(choices.isEmpty)
                }
            } header: { Text("Valitse enintään kolme suosikkia nykyisen lisäksi") }
              footer: { Text("Valittujen paikkojen sää haetaan Open-Meteosta. Vertailu käyttää samoja rajauksia kuin Keli-välilehti.") }

            if !results.isEmpty {
                Section("\(app.species.name) · \(app.period.title) · \(app.windowHours) h · seuraavat 48 h") {
                    ForEach(results) { result in
                        Button {
                            app.setPlace(result.place)
                            app.tab = .today
                            finish()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(result.place.name).font(.headline)
                                    if let w = result.best, let zone = result.forecast?.timeZone {
                                        Text("\(Fmt.dayLabel(w.start, zone)) \(Fmt.range(w.start, w.end, zone))")
                                        Text("\(Fmt.num(w.avgTemp))° · \(Fmt.num(w.avgWind, 1)) m/s")
                                            .foregroundStyle(.secondary)
                                    } else {
                                        Text(result.forecast == nil ? "Säätä ei saatu" : "Ei sopivaa lähtöä")
                                            .foregroundStyle(.secondary)
                                    }
                                }.font(.subheadline)
                                Spacer()
                                ScorePill(score: result.best?.score)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Vertaa paikkoja")
        .task(id: run) { if run > 0 { await compare() } }
    }

    private func compare() async {
        loading = true
        defer { loading = false }
        let start = Date(), current = app.place
        let end = start.addingTimeInterval(48 * 3600)
        let selected = [current] + places.filter { choices.contains($0) }
        var forecasts: [Place: Forecast] = [:]
        await withTaskGroup(of: (Place, Forecast?).self) { group in
            for place in selected {
                group.addTask {
                    let f = try? await ForecastService.fetch(lat: place.lat, lon: place.lon)
                    return (place, f)
                }
            }
            for await (place, data) in group { forecasts[place] = data }
        }
        guard !Task.isCancelled else { return }
        results = selected.map { place in
            let forecast = forecasts[place]
            let upcoming = forecast?.hours.filter {
                $0.timestamp >= start && $0.timestamp.addingTimeInterval(3600) <= end
            } ?? []
            let window = WindowRanker.rank(upcoming, species: app.species, windowHours: app.windowHours,
                                           limit: 1, period: app.period).first
            return PlaceResult(place: place, forecast: forecast, best: window)
        }.sorted { ($0.best?.average ?? -1) > ($1.best?.average ?? -1) }
    }
}
