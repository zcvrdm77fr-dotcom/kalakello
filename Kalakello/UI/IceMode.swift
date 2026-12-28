import SwiftUI
import MapKit
import SwiftData

struct IceMode: View {
    @Environment(AppState.self) private var app
    @State private var section = 0
    @State private var choosing = false
    @AppStorage("ff.ice.species") private var fish = WinterFish.perch
    @AppStorage("ff.ice.packed") private var packed = 0
    private let gear = ["Jäänaskalit", "Kelluntapuku tai pelastusliivit", "Jääsauva", "Heittoköysi",
                        "Puhelin vesitiiviissä pussissa", "Kuivat vaihtovaatteet", "Kaira ja teräsuoja",
                        "Vavat, pilkit ja syötit", "Otsalamppu", "Lämmin juoma ja eväät"]

    var body: some View {
        VStack(spacing: 0) {
            Picker("Pilkkitila", selection: $section) {
                Text("Pilkkikeli").tag(0)
                Text("Reikäkartta").tag(1)
                Text("Varusteet").tag(2)
            }.pickerStyle(.segmented).padding(.horizontal).padding(.bottom, 10)
            if section == 0 {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Button { choosing = true } label: {
                            Label(app.place.name, systemImage: "location.fill").font(.title3.bold())
                            Image(systemName: "chevron.down")
                        }
                        Picker("Laji", selection: $fish) {
                            ForEach(WinterFish.allCases) { Text($0.rawValue).tag($0) }
                        }.pickerStyle(.segmented)
                        if let f = app.forecast {
                            weather(IceForecast(forecast: f, fish: fish, now: app.now))
                        } else {
                            ContentUnavailableView("Ennustetta ei saatu", systemImage: "cloud.snow")
                            Button("Hae uudelleen") { Task { await app.load(force: true) } }
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(text: "Kokeile näin · \(fish.rawValue)", systemImage: "figure.fishing")
                            Text(fish.tip).font(.subheadline)
                        }.glass()
                        iceLinks
                    }.padding()
                }.refreshable { await app.load(force: true) }
            } else if section == 1 {
                IceMap(fish: fish)
            } else {
                List {
                    Section {
                        ProgressView(value: Double(packed.nonzeroBitCount), total: Double(gear.count))
                        ForEach(gear.indices, id: \.self) { i in
                            Button { packed ^= 1 << i } label: {
                                Label(gear[i], systemImage: (packed & (1 << i)) != 0 ? "checkmark.circle.fill" : "circle")
                            }
                        }
                        Button("Tyhjennä rastit") { packed = 0 }.disabled(packed == 0)
                    } header: { Text("Pakattu \(packed.nonzeroBitCount) / \(gear.count)") }
                    Section { iceLinks }
                }
            }
        }.background(Backdrop(phase: .night))
            .sheet(isPresented: $choosing) { PlacePickerView() }
    }

    private var iceLinks: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Ennuste ei kerro jään kantavuudesta.", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.amber).font(.subheadline.bold())
            Link("Järvien jäätilanne · Vesi.fi", destination: URL(string:"https://www.vesi.fi/jaatilanne/")!)
            Link("Merijää · Ilmatieteen laitos", destination: URL(string:"https://www.ilmatieteenlaitos.fi/jaatilanne")!)
            Link("Kalastusrajoitukset", destination: URL(string:"https://kalastusrajoitus.fi/")!)
        }.buttonStyle(.borderless)
    }

    @ViewBuilder private func weather(_ values: IceForecast) -> some View {
        if let current = values.hours.first {
            VStack(alignment: .leading, spacing: 15) {
                if app.isStale { Label("Tallennettu ennuste", systemImage: "wifi.slash").foregroundStyle(Theme.amber) }
                HStack {
                    ScoreDial(score: current.score).frame(width: 128, height: 128)
                    VStack(alignment: .leading, spacing: 7) {
                        Text("KLO \(Fmt.hm(current.id, app.timeZone))").font(.caption.bold()).foregroundStyle(Theme.accent)
                        Text("\(Fmt.num(current.point.temp, 1))°").font(.largeTitle.bold())
                        Label("\(Fmt.num(current.point.wind, 1)) m/s", systemImage: "wind")
                        if let gust = current.point.gust { Text("Puuskat \(Fmt.num(gust, 1)) m/s").font(.caption) }
                    }
                }
                if let best = values.best {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("PARAS KAHDEN TUNNIN JAKSO").font(.caption2.bold()).foregroundStyle(.secondary)
                            Text(Fmt.range(best.id, best.id.addingTimeInterval(7200), app.timeZone)).font(.title3.bold())
                        }
                        Spacer()
                        ScorePill(score: best.score)
                    }
                }
                Text("Pilkkipisteet kuvaavat lajille arvioitua keliä. Malli huomioi valon, tuulen, lämpötilan ja paineen muutoksen.").font(.caption).foregroundStyle(.secondary)
            }.glass()
            ScrollView(.horizontal) {
                HStack {
                    ForEach(values.hours) { h in
                        VStack(spacing: 8) {
                            Text(Fmt.hm(h.id, app.timeZone))
                            ScorePill(score: h.score)
                            Text("\(Fmt.num(h.point.temp))°")
                        }.font(.caption.bold()).glass(padding: 10)
                    }
                }
            }.scrollIndicators(.hidden)
        } else { Text("Seuraavan tunnin säätieto puuttuu.") }
    }
}

private struct IcePin: Identifiable, Codable {
    var id = UUID()
    var point: GeoPoint
    var date = Date()
    var shore = false
    var name = ""
    var depth = ""
    var note = ""
    var place: Place { Place(name: name, lat: point.lat, lon: point.lon) }
}

private struct IceMap: View {
    @Environment(AppState.self) private var app
    @AppStorage("ff.ice.holes") private var data = Data()
    @State private var camera: MapCameraPosition = .automatic
    @State private var center: GeoPoint?
    @State private var edit: IcePin?
    @State private var depth: IcePin?
    @State private var entry: IcePin?
    @State private var gpsBusy = false
    @State private var error = false
    let fish: WinterFish
    private var pins: [IcePin] { (try? JSONDecoder().decode([IcePin].self, from: data)) ?? [] }
    private var target: GeoPoint { center ?? GeoPoint(app.place.coordinate) }

    var body: some View {
        VStack(spacing: 0) {
            Map(position: $camera) {
                UserAnnotation()
                ForEach(pins) { hole in
                    Annotation(hole.name, coordinate: hole.point.coordinate) {
                        Button { edit = hole } label: {
                            Image(systemName: hole.shore ? "flag.fill" : "snowflake")
                                .font(.headline).frame(width: 34, height: 34)
                                .background(hole.shore ? Theme.amber : Theme.accent, in: Circle()).foregroundStyle(.black)
                        }
                    }
                }
            }.overlay { Image(systemName: "plus").font(.title.bold()).shadow(color: .black, radius: 2).allowsHitTesting(false) }
                .mapControls { MapCompass(); MapScaleView() }
                .onMapCameraChange(frequency: .onEnd) { center = GeoPoint($0.region.center) }
                .onAppear { if center == nil { focus(GeoPoint(app.place.coordinate)) } }
                .frame(minHeight: 180)
            HStack {
                Button { Task { await markGPS() } } label: { Label("GPS", systemImage: "location.fill") }
                    .disabled(gpsBusy)
                Spacer()
                Button { depth = IcePin(point: target) } label: { Label("Syvyys", systemImage: "water.waves") }
                Spacer()
                Button { add(target) } label: { Label("Merkitse", systemImage: "plus") }
                    .buttonStyle(.borderedProminent).foregroundStyle(.black)
            }.font(.subheadline.bold()).padding(.horizontal).padding(.vertical, 8)
            Text("GPS merkitsee sijaintisi. Merkitse käyttää ristikkoa.").font(.caption).foregroundStyle(.secondary)
            List {
                if pins.isEmpty { Text("Tallenna reikä tai lähtöpaikka. Pisteet säilyvät tässä iPhonessa.").font(.footnote) }
                ForEach(pins) { p in
                    HStack {
                        Button { focus(p.point) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(p.name, systemImage: p.shore ? "flag.fill" : "snowflake").font(.headline)
                                Text(Fmt.dateTime(p.date) + (p.depth.isEmpty ? "" : " · \(p.depth) m")).font(.caption)
                                if !p.note.isEmpty { Text(p.note).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                            }
                        }
                        Spacer()
                        if !p.shore {
                            Button { entry = p } label: { Label("Kirjaa saalis", systemImage: "fish.fill").labelStyle(.iconOnly) }
                        }
                        Button { edit = p } label: { Label("Muokkaa", systemImage: "pencil.circle").labelStyle(.iconOnly) }
                    }.buttonStyle(.borderless)
                }
            }.listStyle(.plain).frame(maxHeight: 235)
        }
        .sheet(item: $edit) { pin in
            IcePinEditor(value: pin, exists: pins.contains { $0.id == pin.id }) { updated in
                var list = pins.filter { $0.id != pin.id }
                if let updated { list.insert(updated, at: 0) }
                if let encoded = try? JSONEncoder().encode(list) { data = encoded }
            }
        }
        .sheet(item: $entry) { p in AddCatchView(presetPlace: p.place, presetSpecies: fish.rawValue) }
        .sheet(item: $depth) { pin in
            NavigationStack {
                DepthChart(initial: pin.point).navigationTitle("Syvyyskartta").navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Valmis") { depth = nil } }
            }
        }
        .alert("Sijaintia ei saatu. Merkitse piste kartalle.", isPresented: $error) { Button("OK") {} }
    }

    private func focus(_ p: GeoPoint) {
        camera = .region(MKCoordinateRegion(center: p.coordinate, latitudinalMeters: 900, longitudinalMeters: 700))
    }

    private func add(_ point: GeoPoint) {
        edit = IcePin(point: point, name: "Reikä \(pins.filter { !$0.shore }.count + 1)")
    }

    private func markGPS() async {
        gpsBusy = true
        defer { gpsBusy = false }
        if let location = await app.locationService.requestOnce() {
            let p = GeoPoint(location.coordinate)
            focus(p)
            add(p)
        } else { error = true }
    }
}

private struct IcePinEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var value: IcePin
    let exists: Bool
    let save: (IcePin?) -> Void
    @State private var confirm = false
    private var valid: Bool {
        guard !value.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if value.depth.isEmpty || value.shore { return true }
        return (0...500).contains(Double(value.depth.replacingOccurrences(of: ",", with: ".")) ?? -1)
    }
    var body: some View {
        NavigationStack {
            Form {
                Toggle("Lähtöpaikka rannassa", isOn: $value.shore)
                    .onChange(of: value.shore) { _, flag in
                        if flag && value.name.hasPrefix("Reikä ") { value.name = "Lähtöpaikka" }
                        if !flag && value.name == "Lähtöpaikka" { value.name = "Reikä" }
                    }
                TextField("Nimi", text: $value.name)
                if !value.shore { TextField("Mitattu syvyys (m)", text: $value.depth).keyboardType(.decimalPad) }
                TextField("Ottipilkki, havainnot…", text: $value.note, axis: .vertical)
                if exists { Button("Poista piste", role: .destructive) { confirm = true } }
            }
            .navigationTitle(exists ? "Muokkaa pistettä" : "Uusi piste").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Peruuta") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tallenna") { if value.shore { value.depth = "" }; save(value); dismiss() }.disabled(!valid)
                }
            }
            .confirmationDialog("Poistetaanko piste?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Poista", role: .destructive) { save(nil); dismiss() }
            }
        }
    }
}
