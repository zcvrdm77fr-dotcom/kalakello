import SwiftUI

struct CupHome: View {
    @State private var member: CupUser?
    @State private var catalog: CupList?
    @State private var loading = true
    @State private var failure: String?
    @State private var selected: Int?
    @State private var setup: CupAction?
    @State private var username = ""
    @State private var password = ""
    private enum Field { case name, password }
    @FocusState private var focus: Field?
    @State private var signup = false
    @State private var recovery = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop(phase: .night)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 14) {
                            Image(systemName: "trophy.fill").font(.largeTitle).foregroundStyle(Theme.amber)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Kalakisa").font(.largeTitle.bold())
                                Text(member?.username ?? "Kutsu kaverit mukaan").foregroundStyle(Theme.accent)
                            }
                        }
                        if let failure { Label(failure, systemImage: "exclamationmark.circle").foregroundStyle(Theme.amber) }
                        if !recovery.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Tallenna palautuskoodi turvalliseen paikkaan. Se näkyy vain nyt.")
                                Text(recovery).font(.body.monospaced()).textSelection(.enabled)
                                Button("Tallensin koodin") { recovery = "" }
                            }.glass()
                        } else if loading {
                            ProgressView().frame(maxWidth: .infinity)
                        } else if member == nil {
                            signIn
                        } else if let catalog {
                            dashboard(catalog)
                        } else {
                            Button("Hae kisat uudelleen") { Task { await load() } }
                        }
                    }.padding()
                }.refreshable { if !loading { await load() } }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Sulje") { dismiss() } }
                if member != nil && recovery.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Päivitä") { Task { await load() } }
                            Button("Kirjaudu ulos") { Task { await logout() } }
                        } label: { Label("Oma tili", systemImage: "person.crop.circle") }
                    }
                }
            }
            .navigationDestination(item: $selected) { id in
                if let catalog { CupStandings(id: id, catalog: catalog) }
            }
            .sheet(item: $setup) { action in
                if let catalog {
                    CupSetup(action: action, species: catalog.species) { newID in
                        setup = nil
                        selected = newID
                    }
                }
            }
            .task { if selected == nil { await load() } }
            .onChange(of: selected) { _, value in if value == nil { Task { await load() } } }
        }
    }

    private var ready: Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            password.count >= (signup ? 8 : 1) && !loading
    }

    private func submitCredentials() {
        guard ready else { return }
        focus = nil
        Task { await login() }
    }

    private var signIn: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Tili", selection: $signup) {
                Text("Kirjaudu").tag(false)
                Text("Luo tili").tag(true)
            }.pickerStyle(.segmented)
                .onChange(of: signup) { _, _ in
                    failure = nil
                    password = ""
                    focus = nil
                }
            Text(signup ? "Samalla tunnuksella pääset myös Saalisvirtaan." :
                    "Kirjaudu Kalakisaan Saalisvirran tunnuksella.").font(.subheadline)
            VStack(alignment: .leading, spacing: 6) {
                Text("Käyttäjänimi").font(.subheadline.weight(.semibold))
                HStack(spacing: 10) {
                    Image(systemName: "person.fill").foregroundStyle(Theme.accent).accessibilityHidden(true)
                    TextField("Käyttäjänimi", text: $username, prompt: Text("Anna käyttäjänimi").foregroundColor(.white.opacity(0.65)))
                        .textContentType(.username).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .focused($focus, equals: .name).submitLabel(.next).onSubmit { focus = .password }
                }.modifier(CupField(active: focus == .name))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Salasana").font(.subheadline.weight(.semibold))
                HStack(spacing: 10) {
                    Image(systemName: "lock.fill").foregroundStyle(Theme.accent).accessibilityHidden(true)
                    SecureField("Salasana", text: $password,
                                prompt: Text(signup ? "Vähintään 8 merkkiä" : "Anna salasana").foregroundColor(.white.opacity(0.65)))
                        .textContentType(signup ? .newPassword : .password)
                        .focused($focus, equals: .password).submitLabel(.go).onSubmit { submitCredentials() }
                }.modifier(CupField(active: focus == .password))
            }
            Button(action: submitCredentials) {
                Label(signup ? "Luo FastFishin-tili" : "Kirjaudu Kalakisaan", systemImage: "arrow.right.circle.fill")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(ready ? Color.black : Color.white)
                    .background(ready ? Theme.accent : Color(hex: 0x365466), in: RoundedRectangle(cornerRadius: 13))
            }.buttonStyle(.plain).disabled(!ready)
            Text("Jaa kutsu kavereille. Jokaiselta lasketaan paras kala. Valitset itse, mitkä saaliit lähetät kisaan.")
                .font(.footnote).foregroundStyle(.secondary)
        }.glass()
    }

    private func dashboard(_ list: CupList) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button { setup = .create } label: { Label("Uusi kisa", systemImage: "plus").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).foregroundStyle(.black)
                Button { setup = .join } label: { Label("Liity", systemImage: "link").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
            }.controlSize(.large)
            if list.items.isEmpty {
                ContentUnavailableView("Ei vielä kisoja", systemImage: "fish.fill", description: Text("Luo oma kisa tai liity kaverin kutsulla."))
            }
            ForEach(list.items) { item in
                Button { selected = item.id } label: {
                    HStack { CupSummaryCard(item: item); Spacer(); Image(systemName: "chevron.right") }.glass()
                }.buttonStyle(.plain)
            }
        }
    }

    private func load() async {
        loading = true
        failure = nil
        defer { loading = false }
        do {
            let result: CupLogin = try await CupAPI.call("auth/me")
            member = result.user
            catalog = nil
            if member != nil { catalog = try await CupAPI.call("competitions") }
        } catch { if !Task.isCancelled { failure = error.localizedDescription } }
    }

    private func login() async {
        guard !loading else { return }
        loading = true
        failure = nil
        do {
            let credentials: [String:Any] = ["username":username.trimmingCharacters(in: .whitespacesAndNewlines),
                                              "password":password, "recovery":signup]
            let auth: CupStatus = try await CupAPI.call(signup ? "auth/signup" : "auth/login", params: credentials)
            recovery = auth.recovery ?? ""
            password = ""
            signup = false
            await load()
            if member == nil && failure == nil { failure = "Istunto ei tallentunut. Yritä kirjautua uudelleen." }
        } catch { password = ""; loading = false; failure = error.localizedDescription }
    }

    private func logout() async {
        do {
            let _: CupStatus = try await CupAPI.call("auth/logout", params: [:])
            member = nil
            catalog = nil
            username = ""
        } catch { failure = error.localizedDescription }
    }
}

private struct CupField: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content.textFieldStyle(.plain).foregroundStyle(.white)
            .padding(.horizontal, 14).frame(minHeight: 48)
            .background(Color(hex: 0x091B28), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(
                active ? Theme.accent : Color.white.opacity(0.2), lineWidth: active ? 2 : 1))
    }
}

private struct CupSummaryCard: View {
    let item: CupSummary
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(item.name).font(.headline)
            Text(item.rules).font(.subheadline).foregroundStyle(Theme.accent)
            Text("\(item.host) · \(item.members) / 40").font(.caption)
            Text(item.start > Date() ? "Alkaa \(Fmt.dateTime(item.start))" :
                    (item.end > Date() ? "Päättyy \(Fmt.dateTime(item.end))" : "Päättynyt"))
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

private enum CupAction: String, Identifiable {
    case create, join
    var id: String { rawValue }
}

private struct CupSetup: View {
    let action: CupAction
    let species: [String]
    let finished: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var fish = ""
    @State private var metric = "weight"
    @State private var duration = 24
    @State private var scheduled = false
    @State private var date = Date().addingTimeInterval(3600)
    @State private var invitation = ""
    @State private var preview: CupSummary?
    @State private var working = false
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            Form {
                if action == .create {
                    Section("Kisan tiedot") {
                        TextField("Nimi, 3–48 merkkiä", text: $name)
                        Picker("Laji", selection: $fish) {
                            Text("Kaikki lajit").tag("")
                            ForEach(species, id:\.self) { Text($0).tag($0) }
                        }
                        Picker("Voittaja", selection: $metric) {
                            Text("Painavin kala").tag("weight")
                            Text("Pisin kala").tag("length")
                        }
                        Picker("Kesto", selection: $duration) {
                            ForEach([6,24,72,168,720], id:\.self) { h in
                                Text(h == 6 ? "6 tuntia" : "\(h/24) vrk").tag(h)
                            }
                        }
                        Toggle("Ajasta aloitus", isOn: $scheduled)
                        if scheduled { DatePicker("Alkaa", selection: $date, in: Date()...) }
                    }
                    Button("Luo kisa") { Task { await submit() } }.disabled(!(3...48).contains(name.count))
                } else {
                    TextField("Kutsulinkki tai -tunnus", text: $invitation, axis: .vertical)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                        .onChange(of: invitation) { _,_ in preview = nil }
                    if let preview { CupSummaryCard(item: preview) }
                    Button(preview == nil ? "Tarkista kutsu" : (preview?.joined == true ? "Avaa kisa" : "Liity kisaan")) {
                        Task { await submit() }
                    }.disabled(invitation.isEmpty)
                }
                if working { ProgressView() }
                if let failure { Text(failure).foregroundStyle(Theme.amber) }
            }.disabled(working)
            .navigationTitle(action == .create ? "Uusi kisa" : "Liity kutsulla")
            .toolbar { Button("Peruuta") { dismiss() }.disabled(working) }
            .interactiveDismissDisabled(working)
        }
    }

    private func submit() async {
        guard !working else { return }
        working = true
        failure = nil
        defer { working = false }
        do {
            let id: CupID
            if action == .create {
                var info: [String:Any] = ["name":name, "species":fish, "metric":metric, "hours":duration]
                if scheduled { info["starts"] = Int64(date.timeIntervalSince1970 * 1000) }
                id = try await CupAPI.call("competitions", params: info)
            } else {
                guard let token = CupRules.invite(invitation) else { failure = "Tarkista kutsulinkki."; return }
                if preview == nil {
                    preview = try await CupAPI.call("competitions/preview", params: ["invite":token])
                    return
                }
                id = try await CupAPI.call("competitions/join", params: ["invite":token])
            }
            finished(id.id)
        } catch { failure = error.localizedDescription }
    }
}
