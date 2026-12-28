import SwiftUI
import SwiftData

struct CatchLogView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query(sort: \CatchRecord.date, order: .reverse) private var catches: [CatchRecord]
    @State private var showAdd = false

    @State private var query = ""
    @State private var year = 0
    @State private var fish = ""
    private var years: [Int] {
        Array(Set(catches.map { Calendar.current.component(.year, from: $0.date) })).sorted(by: >)
    }
    private var results: [CatchRecord] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return catches.filter { c in
            (year == 0 || Calendar.current.component(.year, from: c.date) == year) &&
            (fish.isEmpty || c.species == fish) &&
            (q.isEmpty || [c.placeName, c.species, c.notes, c.lure].contains { $0.localizedStandardContains(q) })
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if catches.isEmpty {
                    ContentUnavailableView {
                        Label("Ei vielä saaliita", systemImage: "fish.fill")
                    } description: {
                        Text("Kirjaa saalis kuvan kanssa. Sovellus tallentaa säätilan ja oppii missä olosuhteissa sinä saat kalaa.")
                    } actions: {
                        Button("Kirjaa ensimmäinen saalis") { showAdd = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    list
                }
            }
            .navigationTitle("Saaliskirja")
            .searchable(text: $query, prompt: "Paikka, viehe, laji tai muistiinpano")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                        .accessibilityLabel("Kirjaa saalis")
                }
            }
            .sheet(isPresented: $showAdd) { AddCatchView() }
        }
    }

    private var list: some View {
        let matches = results
        let lures = matches.map { $0.lure.lowercased() }.filter { !$0.isEmpty }
        let top = Dictionary(grouping: lures, by: { $0 }).sorted {
            $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count
        }.first
        return List {
            Section {
                Picker("Kausi", selection: $year) {
                    Text("Kaikki").tag(0)
                    ForEach(years, id: \.self) { Text(String($0)).tag($0) }
                }
                Picker("Laji", selection: $fish) {
                    Text("Kaikki").tag("")
                    ForEach(Set(catches.map { $0.species }).sorted(), id: \.self) { Text($0).tag($0) }
                }
                if let top { LabeledContent("Eniten saaliita", value: "\(top.key.capitalized) · \(top.value.count) kpl") }
                if year != 0 || !fish.isEmpty || !query.isEmpty {
                    Button("Tyhjennä rajaukset") { query = ""; year = 0; fish = "" }
                }
            }
            Section { StatsHeader(catches: matches) }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

            if let insights = PersonalInsights.make(from: matches.compactMap { $0.sample }) {
                Section("Sinun kalakelisi") {
                    InsightsSummary(insights: insights)
                }
            }

            Section("Saaliit") {
                if matches.isEmpty { Text("Ei saaliita valituilla rajauksilla.") }
                ForEach(matches) { c in
                    NavigationLink {
                        CatchDetailView(record: c)
                    } label: {
                        CatchRow(record: c)
                    }
                }
            }
        }
    }
}

private struct StatsHeader: View {
    let catches: [CatchRecord]

    var body: some View {
        let species = Set(catches.map { $0.species.lowercased() }.filter { !$0.isEmpty }).count
        let heaviest = catches.compactMap { $0.weightKg }.max()
        let longest = catches.compactMap { $0.lengthCm }.max()

        HStack(spacing: 10) {
            stat("\(catches.count)", "saalista")
            stat("\(species)", "lajia")
            stat(heaviest.map { Fmt.num($0, 2) } ?? "–", "kg ennätys")
            stat(longest.map { Fmt.num($0, 0) } ?? "–", "cm pisin")
        }
        .padding(.vertical, 4)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(Theme.accent)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct InsightsSummary: View {
    let insights: PersonalInsights

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Tuuli osui yleensä välille \(Fmt.num(insights.windLow, 1))–\(Fmt.num(insights.windHigh, 1)) m/s")
            Text("Keskilämpötila saaliin hetkellä \(Fmt.num(insights.tempMean, 0))°")
            if !insights.partOfDay.isEmpty {
                Text("Eniten saaliita \(insights.partOfDay) (\(Int((insights.partOfDayShare * 100).rounded())) %)")
            }
            if let f = insights.fallingShare {
                Text("Ilmanpaine laski \(Int((f * 100).rounded())) % saaliista")
            }
            if let s = insights.avgScore {
                Text("Kalakelipiste oli keskimäärin \(s)")
            }
            if insights.count < 15 {
                Text("Pieni otos (\(insights.count)) — suuntaa-antava.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
    }
}

struct CatchRow: View {
    let record: CatchRecord

    var body: some View {
        HStack(spacing: 12) {
            Thumb(data: record.photoData)
                .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text(record.species.isEmpty ? "Saalis" : record.species).font(.headline)
                Text(details).font(.subheadline).foregroundStyle(.secondary)
                Text("\(Fmt.dateTime(record.date)) · \(record.placeName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if let s = record.snapScore { ScorePill(score: s) }
        }
    }

    private var details: String {
        var parts: [String] = []
        if let l = record.lengthCm { parts.append("\(Fmt.num(l, 0)) cm") }
        if let w = record.weightKg { parts.append("\(Fmt.num(w, 2)) kg") }
        if !record.lure.isEmpty { parts.append(record.lure) }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }
}

struct Thumb: View {
    let data: Data?

    var body: some View {
        if let data = data, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(Image(systemName: "fish.fill").foregroundStyle(Theme.accent))
        }
    }
}
