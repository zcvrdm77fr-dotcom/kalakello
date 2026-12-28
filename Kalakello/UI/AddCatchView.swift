import SwiftUI
import SwiftData
import PhotosUI

struct AddCatchView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var editing: CatchRecord? = nil
    var presetPlace: Place? = nil
    var presetSpecies: String? = nil
    @State private var showError = false
    @State private var errorText = ""
    @State private var photoLoading = false
    @State private var changePlace = false
    private var place: Place {
        if let old = editing, !changePlace {
            return Place(name: old.placeName, lat: old.latitude, lon: old.longitude)
        }
        return presetPlace ?? app.place
    }

    static let speciesOptions = ["Kuha", "Hauki", "Ahven", "Taimen", "Lahna", "Siika", "Made", "Lohi", "Muikku", "Särki", "Säyne", "Kirjolohi", "Harjus", "Turpa", "Toutain", "Suutari", "Kampela", "Silakka", "Muu"]

    @State private var species = ""
    @State private var length = ""
    @State private var weight = ""
    @State private var lure = ""
    @State private var notes = ""
    @State private var date = Date()
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    photoPreview
                    if photoLoading { ProgressView() }
                    if photoData != nil {
                        Button("Poista kuva", role: .destructive) { photoData = nil; photoItem = nil }
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(photoData == nil ? "Lisää kuva" : "Vaihda kuva", systemImage: "camera.fill")
                    }
                }

                Section("Kala") {
                    Picker("Laji", selection: $species) {
                        if !Self.speciesOptions.contains(species) { Text(species).tag(species) }
                        ForEach(Self.speciesOptions, id: \.self) { Text($0).tag($0) }
                    }
                    TextField("Pituus (cm)", text: $length).keyboardType(.decimalPad)
                    TextField("Paino (kg)", text: $weight).keyboardType(.decimalPad)
                    TextField("Viehe / syötti", text: $lure)
                }

                Section("Milloin ja missä") {
                    DatePicker("Aika", selection: $date, in: ...Date())
                    if editing != nil {
                        Toggle("Käytä nykyistä ennustepaikkaa", isOn: $changePlace)
                    }
                    LabeledContent("Paikka", value: place.name)
                    Text("Sää haetaan valitulle ajalle ja paikalle, kun tietoa on saatavilla. Merkintä pysyy omassa saaliskirjassasi.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Muistiinpanot") {
                    TextField("Esim. vedenpinta, syvyys, mitä tapahtui…", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .disabled(saving)
            .navigationTitle(editing == nil ? "Kirjaa saalis" : "Muokkaa saalista")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Peruuta") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .topBarTrailing) {
                    if saving {
                        ProgressView()
                    } else {
                        Button("Tallenna") { Task { await save() } }.bold().disabled(photoLoading || species.isEmpty)
                    }
                }
            }
            .onAppear {
                guard species.isEmpty else { return }
                species = editing?.species ?? presetSpecies ?? app.species.name
                if let old = editing {
                    date = old.date
                    length = old.lengthCm.map { String($0).replacingOccurrences(of: ".", with: ",") } ?? ""
                    weight = old.weightKg.map { String($0).replacingOccurrences(of: ".", with: ",") } ?? ""
                    notes = old.notes
                    lure = old.lure
                    photoData = old.photoData
                }
            }
            .task(id: photoItem) {
                guard let item = photoItem else { photoLoading = false; return }
                photoLoading = true
                let raw = try? await item.loadTransferable(type: Data.self)
                guard !Task.isCancelled else { return }
                photoLoading = false
                if let raw, let resized = ImageTools.downscaledJPEG(raw) {
                    photoData = resized
                } else {
                    photoItem = nil
                    errorText = "Kuvan avaaminen epäonnistui. Valitse toinen kuva."
                    showError = true
                }
            }
            .alert("Tarkista saalis", isPresented: $showError) {
                Button("OK") {}
            } message: { Text(errorText) }
            .interactiveDismissDisabled(saving)
        }
    }

    @ViewBuilder
    private var photoPreview: some View {
        if let data = photoData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(height: 200)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
        }
    }

    private func number(_ text: String) -> Double? {
        let cleaned = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let v = Double(cleaned), v > 0, v.isFinite else { return nil }
        return v
    }

    private func save() async {
        guard !saving, !photoLoading else { return }
        guard [length, weight].allSatisfy({ $0.trimmingCharacters(in: .whitespaces).isEmpty || number($0) != nil }) else {
            errorText = "Anna pituus ja paino positiivisina lukuina tai jätä kenttä tyhjäksi. Esimerkiksi 1,25."
            showError = true
            return
        }
        saving = true
        defer { saving = false }
        let location = place
        let changed = editing?.date != date || editing?.latitude != location.lat || editing?.longitude != location.lon
        let point: HourPoint?
        if changed || editing?.species != species || editing?.snapTemp == nil {
            point = await app.snapshot(lat: location.lat, lon: location.lon, date: date)
        } else { point = nil }
        let record = editing ?? CatchRecord(date: date, species: species, lengthCm: nil, weightKg: nil,
                                             lure: "", notes: "", placeName: location.name, latitude: location.lat,
                                             longitude: location.lon, photoData: nil)
        if changed {
            record.snapTemp = nil; record.snapPressure = nil; record.snapPressureDelta = nil
            record.snapWind = nil; record.snapCloud = nil; record.snapHour = nil; record.snapScore = nil
        }
        if record.species != species { record.snapScore = nil }
        record.species = species
        record.date = date
        record.placeName = location.name
        record.latitude = location.lat
        record.longitude = location.lon
        record.lengthCm = number(length)
        record.weightKg = number(weight)
        record.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        record.lure = lure.trimmingCharacters(in: .whitespacesAndNewlines)
        record.photoData = photoData
        if let point {
            let score = record.species4.flatMap { FishingScore.score(point.conditions, species: $0) }
            record.apply(snapshot: point, score: score)
        }
        if editing == nil { context.insert(record) }
        do { try context.save(); dismiss() }
        catch {
            context.rollback()
            errorText = "Tallennus epäonnistui. Tarkista vapaa tila ja yritä uudestaan."
            showError = true
        }
    }
}
