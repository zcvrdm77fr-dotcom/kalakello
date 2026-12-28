import SwiftUI
import SwiftData
import PhotosUI

struct CupStandings: View {
    let id: Int
    let catalog: CupList
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var board: CupBoard?
    @State private var errorText: String?
    @State private var add = false
    @State private var image: CupBoard.Entry?
    @State private var operation: CupOperation?
    @State private var busy = false
    @State private var timer = Date()
    private let tick = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        List {
            if let errorText {
                Text(errorText).foregroundStyle(Theme.amber)
                Button("Yritä uudelleen") { Task { await load() } }
            }
            if let b = board {
                summary(b)
                ranking(b)
                entries(b)
                Section("Hallitse kisaa") {
                    if b.me == b.owner {
                        Button("Vaihda kutsulinkki") { operation = .rotate }
                        Button("Poista kisa", role: .destructive) { operation = .destroy }
                    } else { Button("Poistu kisasta", role: .destructive) { operation = .leave } }
                }
            } else if errorText == nil { ProgressView() }
        }
        .navigationTitle(board?.name ?? "Kalakisa")
        .refreshable { await load() }
        .task { await load() }
        .onReceive(tick) { _ in
            if phase == .active && !add && image == nil && operation == nil && !busy { Task { await load() } }
        }
        .toolbar {
            Button { Task { await load() } } label: { Label("Päivitä", systemImage: "arrow.clockwise") }
                .disabled(busy)
        }
        .sheet(isPresented: $add) {
            if let b = board { CupEntryForm(board: b, catalog: catalog) { Task { await load() } } }
        }
        .sheet(item: $image) { item in CupPhoto(cup: id, entry: item) }
        .confirmationDialog(operation?.title ?? "", isPresented: Binding(get: { operation != nil }, set: { if !$0 { operation = nil } }),
                            titleVisibility: .visible, presenting: operation) { op in
            Button("Vahvista", role: .destructive) { Task { await perform(op) } }
            Button("Peruuta", role: .cancel) {}
        }
    }

    private func summary(_ b: CupBoard) -> some View {
        let start = Date(timeIntervalSince1970: b.created/1000)
        let end = Date(timeIntervalSince1970: b.ends/1000)
        return Section {
            VStack(alignment: .leading, spacing: 9) {
                Label(b.metric == "weight" ? "Painavin kala" : "Pisin kala", systemImage: "trophy.fill")
                    .font(.title3.bold()).foregroundStyle(Theme.amber)
                Text((b.species.isEmpty ? "Kaikki lajit" : b.species) + " · \(b.players.count) kalastajaa")
                Text(timer < start ? "Alkaa \(Fmt.dateTime(start))" :
                     (timer >= end ? "Kisa päättyi \(Fmt.dateTime(end))" : "Päättyy \(Fmt.dateTime(end))"))
                    .font(.footnote).foregroundStyle(.secondary)
                ProgressView(value: min(1, max(0, timer.timeIntervalSince(start) / max(1,end.timeIntervalSince(start)))))
            }
            if timer < end, let token = CupRules.invite(b.invite), let url = URL(string:"https://fastfishin.com/kisa/#" + token) {
                ShareLink(item: url) { Label("Jaa kutsu kavereille", systemImage: "square.and.arrow.up") }
            }
            if timer >= start && timer < end {
                Button { add = true } label: { Label("Lisää saalis", systemImage: "plus.circle.fill").bold() }
            }
        }
    }

    private func ranking(_ b: CupBoard) -> some View {
        Section("Tulokset") {
            ForEach(b.players) { player in
                HStack {
                    Text(player.rank.map { "\($0)." } ?? "–").font(.title3.bold())
                        .foregroundStyle(player.rank == 1 ? Theme.amber : .secondary).frame(width: 32)
                    VStack(alignment: .leading) {
                        Text(player.username).font(.headline)
                        Text("\(player.count) kpl").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let k = player.best {
                        Text(b.metric == "weight" ? kg(k.grams) : cm(k.mm)).font(.headline).foregroundStyle(Theme.accent)
                    }
                }
            }
        }
    }

    private func entries(_ b: CupBoard) -> some View {
        Section("Kaikki saaliit") {
            if b.catches.isEmpty { Text("Ei vielä saaliita.").foregroundStyle(.secondary) }
            ForEach(b.catches) { k in
                HStack {
                    if k.hasPhoto == 1 || k.image != nil {
                        Button { image = k } label: {
                            Label("Näytä kuva", systemImage: "photo.fill").labelStyle(.iconOnly)
                        }.buttonStyle(.borderless)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(k.species).font(.headline)
                        Text(b.players.first { $0.id == k.user }?.username ?? "Kalastaja")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        if k.grams != nil { Text(kg(k.grams)) }
                        if k.mm != nil { Text(cm(k.mm)) }
                    }.font(.subheadline.monospacedDigit())
                }
                .swipeActions {
                    if k.user == b.me || b.me == b.owner {
                        Button("Poista", role: .destructive) { operation = .remove(k.id) }
                    }
                }
            }
        }
    }

    private func kg(_ g: Int?) -> String { g.map { Fmt.num(Double($0)/1000,3) + " kg" } ?? "–" }
    private func cm(_ mm: Int?) -> String { mm.map { Fmt.num(Double($0)/10,1) + " cm" } ?? "–" }

    private func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let b: CupBoard = try await CupAPI.call("competitions/\(id)")
            timer = Date(timeIntervalSince1970: b.now/1000)
            board = b
            errorText = nil
        } catch { if !Task.isCancelled { errorText = error.localizedDescription; board = nil } }
    }

    private func perform(_ op: CupOperation) async {
        guard !busy else { return }
        busy = true
        do {
            let path = "competitions/\(id)"
            switch op {
            case .rotate:
                let _: CupStatus = try await CupAPI.call(path + "/rotate", params: [:])
            case .remove(let entry):
                let _: CupStatus = try await CupAPI.call(path + "/catches/\(entry)", delete: true)
            case .leave, .destroy:
                let _: CupStatus = try await CupAPI.call(path + (op == .leave ? "/membership" : ""), delete: true)
                busy = false
                dismiss()
                return
            }
            busy = false
            await load()
        } catch { busy = false; errorText = error.localizedDescription }
    }
}

private enum CupOperation: Equatable {
    case rotate, remove(Int), leave, destroy
    var title: String {
        switch self {
        case .rotate: return "Otatko uuden kutsun käyttöön? Vanha kutsu lakkaa toimimasta."
        case .remove: return "Poistetaanko saalis kisasta?"
        case .leave: return "Poistutko kisasta? Myös kisasaaliisi poistuvat."
        case .destroy: return "Poistetaanko koko kisa kaikkine tuloksineen?"
        }
    }
}

private struct CupPhoto: View {
    let cup: Int
    let entry: CupBoard.Entry
    @Environment(\.dismiss) private var dismiss
    @State private var picture: UIImage?
    @State private var failed = false
    var body: some View {
        NavigationStack {
            Group {
                if let picture { Image(uiImage: picture).resizable().scaledToFit() }
                else if failed { ContentUnavailableView("Kuvaa ei saatu", systemImage: "photo") }
                else { ProgressView() }
            }
            .navigationTitle(entry.species).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Valmis") { dismiss() } }
            .task {
                if let data = try? await CupAPI.picture(cup: cup, entry: entry) { picture = UIImage(data: data) }
                failed = picture == nil
            }
        }
    }
}

private struct CupEntryForm: View {
    let board: CupBoard
    let catalog: CupList
    let saved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CatchRecord.date, order: .reverse) private var records: [CatchRecord]
    @State private var species = ""
    @State private var length = ""
    @State private var weight = ""
    @State private var photo: Data?
    @State private var choice: PhotosPickerItem?
    @State private var processing = false
    @State private var busy = false
    @State private var failure: String?
    @State private var supportedPosts = [CupPost]()
    @State private var post: CupPost?
    private var allowed: [String] { board.species.isEmpty ? catalog.species : [board.species] }
    private var eligible: [CatchRecord] {
        records.filter { allowed.contains($0.species) && $0.date.timeIntervalSince1970*1000 >= board.created &&
            $0.date.timeIntervalSince1970*1000 < board.ends }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let failure { Text(failure).foregroundStyle(Theme.amber) }
                if let post {
                    Section("Saalisvirrasta") {
                        Text(label(post))
                        Button("Vaihda saalis") { self.post = nil }
                    }
                } else {
                    sources
                    Section("Kisakala") {
                        Picker("Laji", selection: $species) {
                            if species.isEmpty { Text("Valitse").tag("") }
                            ForEach(allowed, id: \.self) { Text($0).tag($0) }
                        }
                        TextField("Pituus (cm)", text: $length).keyboardType(.decimalPad)
                        TextField("Paino (kg)", text: $weight).keyboardType(.decimalPad)
                        Text(board.metric == "weight" ? "Paino on pakollinen." : "Pituus on pakollinen.").font(.caption)
                        if let limit = catalog.maxKg[species] {
                            Text("Painoraja \(Fmt.num(limit,1)) kg").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Section("Kuva · vapaaehtoinen") {
                        if let photo, let image = UIImage(data: photo) {
                            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 160)
                            Button("Poista kuva", role: .destructive) { self.photo = nil; choice = nil }
                        }
                        PhotosPicker("Valitse kuva", selection: $choice, matching: .images)
                        if processing { ProgressView() }
                    }
                }
                Section {
                    Text("Kisan jäsenet näkevät saaliin ja mahdollisen kuvan. Sijaintia ja muistiinpanoja ei lähetetä.").font(.footnote)
                    if busy { ProgressView("Tallennetaan…") }
                    else { Button("Lähetä kisaan") { Task { await submit() } }.disabled(processing) }
                }
            }
            .disabled(busy)
            .navigationTitle("Lisää kisasaalis").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Peruuta") { dismiss() }.disabled(busy) }
            .interactiveDismissDisabled(busy)
            .task {
                species = board.species
                supportedPosts = (try? await CupAPI.call("competitions/\(board.id)/posts")) ?? []
            }
            .task(id: choice) {
                guard let choice else { processing = false; return }
                processing = true
                let raw = try? await choice.loadTransferable(type: Data.self)
                guard !Task.isCancelled else { return }
                processing = false
                if let raw, let small = ImageTools.downscaledJPEG(raw) { photo = small }
                else { failure = "Kuvaa ei voitu avata."; self.choice = nil }
            }
        }
    }

    @ViewBuilder private var sources: some View {
        if !eligible.isEmpty || !supportedPosts.isEmpty {
            Section("Täytä valmiista saaliista") {
                if !eligible.isEmpty {
                    Menu("Oma saaliskirja · mitat") {
                        ForEach(eligible) { item in
                            Button("\(item.species) · \(Fmt.dateTime(item.date))") {
                                species = item.species
                                weight = item.weightKg.map { String(format: "%.3f", $0) } ?? ""
                                length = item.lengthCm.map { String(format: "%.1f", $0) } ?? ""
                                photo = nil
                                choice = nil
                            }
                        }
                    }
                }
                if !supportedPosts.isEmpty {
                    Menu("Saalisvirta") {
                        ForEach(supportedPosts) { item in Button(label(item)) { post = item } }
                    }
                }
            }
        }
    }

    private func label(_ p: CupPost) -> String {
        [p.species, p.kg.map { Fmt.num($0,3) + " kg" }, p.cm.map { Fmt.num($0,1) + " cm" }]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private func submit() async {
        guard !busy, !processing else { return }
        var body: [String:Any] = [:]
        if let post { body["post"] = post.id }
        else {
            guard allowed.contains(species) else { failure = "Valitse kalalaji."; return }
            body["species"] = species
            if !length.isEmpty || board.metric == "length" {
                guard let cm = CupRules.measure(length, digits: 1, maximum: 500) else {
                    failure = "Tarkista pituus. Anna 0,1–500 cm yhden desimaalin tarkkuudella."; return
                }
                body["cm"] = cm
            }
            if !weight.isEmpty || board.metric == "weight" {
                guard let max = catalog.maxKg[species], let kg = CupRules.measure(weight, digits: 3, maximum: max) else {
                    failure = "Tarkista painoraja ja anna paino enintään kolmen desimaalin tarkkuudella."; return
                }
                body["kg"] = kg
            }
        }
        busy = true
        defer { busy = false }
        do {
            let _: CupID = try await CupAPI.call("competitions/\(board.id)/catches", params: body, photo: post == nil ? photo : nil)
            dismiss()
            saved()
        } catch { failure = error.localizedDescription }
    }
}
