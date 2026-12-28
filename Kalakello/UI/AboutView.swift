import SwiftUI

struct AboutView: View {
    @Environment(AppState.self) private var app
    @State private var notificationDenied = false

    var body: some View {
        NavigationStack {
            List {
                Section("Kalastus ja pelit") { FeaturesRow().listRowInsets(EdgeInsets()) }
                Section("FastFishin verkossa") {
                    ForEach(Service.allCases.filter { ![Service.competition, .game, .ice, .depths].contains($0) }) { item in
                        Button { app.service = item } label: {
                            Label(item.rawValue, systemImage: item.symbol)
                        }
                    }
                }
                Section("Muistutukset") {
                    Toggle("Muistuta hyvistä ikkunoista", isOn: notifyBinding)
                    if app.notificationsEnabled {
                        Stepper("Vähintään \(app.notifyThreshold) pistettä",
                                value: thresholdBinding, in: 40...90, step: 5)
                        Picker("Ennakko", selection: Binding(get: { app.reminderLead }, set: { app.setLead($0) })) {
                            ForEach([15, 30, 45, 60, 90, 120], id: \.self) { Text("\($0) min").tag($0) }
                        }
                        if let next = app.nextReminder {
                            LabeledContent("Seuraava", value: Fmt.dateTime(next))
                        } else {
                            Text("Ei ajastettavaa muistutusta nykyisellä rajauksella.").font(.footnote)
                        }
                        Text("Sovellus ajastaa paikalliset muistutukset seuraavan 48 tunnin kolmesta parhaasta lähtöajasta. Avaa sovellus päivittäin ennusteen päivittämiseksi.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Miten kalakeli lasketaan") {
                    Text("Kalakelipiste (0–94) on heuristinen vertailuarvo. Se yhdistää tuulen, pilvisyyden, ilmanpaineen muutoksen kuuteen tuntiin, lämpötilan ja valaistuksen sekä lajikohtaiset tekijät. Se EI ole saalistodennäköisyys eikä saalistakuu.")
                        .font(.subheadline)
                    Text("Valaistus lasketaan oikeasta auringonnoususta ja -laskusta (hämärä = ikkunat ±1–2 h), ei kiinteistä kellonajoista. Kuun vaihe näytetään vain tiedoksi, se ei vaikuta pisteisiin. Omat saaliit auttavat vertaamaan päivän keliä aiempiin reissuihin.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Section("Lähteet") {
                    Link("Säädata: Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!)
                    Link("Kalapaikat: © OpenStreetMap-tekijät (ODbL)", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
                    Link("Veneenlaskupaikat · Jyväskylän yliopisto / LIPAS", destination: URL(string: "https://www.lipas.fi/")!)
                    Link("CC BY 4.0 · 24.12.2026 · pisteet muunnettu kartalle", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                    Link("Merisyvyys · EMODnet Bathymetry / EU, CC BY 4.0", destination: URL(string: "https://emodnet.ec.europa.eu/en/bathymetry")!)
                    Link("Järvisyvyys · Syke, CC BY 4.0", destination: URL(string: "https://ckan.ymparisto.fi/dataset/jarvien-ja-jokien-syvyysaineisto")!)
                    Link("Kalastusrajoitukset ja luvat", destination: URL(string: "https://www.kalastusrajoitukset.fi/")!)
                }

                Section("Tietosuoja") {
                    Text("Saaliskirja ja omat paikat tallentuvat paikallisesti. Niitä ei julkaista automaattisesti. Säätiedot haetaan Open-Meteosta paikan koordinaateilla. Kartta ja paikkahaku käyttävät Applen palveluja. Saalisvirta hakee julkiset julkaisut FastFishiniltä. Kalakisa käyttää omaa FastFishin-istuntoa ja lähettää valitsemasi kisatiedot palvelimelle. Jarijahti ja pilkkipisteet tallennetaan laitteelle. Syvyyskartta hakee näkyvän alueen tietoja Sykeltä tai EMODnetiltä.")
                        .font(.subheadline)
                }

                Section {
                    LabeledContent("Versio", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                }
            }
            .navigationTitle("Lisää")
            .alert("Ilmoitukset on estetty", isPresented: $notificationDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Salli ilmoitukset iPhonen Asetukset-sovelluksessa.")
            }
        }
    }

    private var notifyBinding: Binding<Bool> {
        Binding(
            get: { app.notificationsEnabled },
            set: { on in
                Task {
                    let ok = await app.setNotifications(on)
                    if on && !ok { notificationDenied = true }
                }
            })
    }

    private var thresholdBinding: Binding<Int> {
        Binding(get: { app.notifyThreshold }, set: { app.setThreshold($0) })
    }
}
