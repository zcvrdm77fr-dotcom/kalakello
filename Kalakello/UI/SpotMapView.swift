import SwiftUI
import SwiftData
import MapKit

extension SpotKind {
    var tint: Color {
        switch self {
        case .ramp: return Color(hex: 0x1678DB)
        case .known: return Color(hex: 0x3DB5B0)
        case .rapids: return Color(hex: 0x4C8DE0)
        case .strait: return Color(hex: 0x8E7CE0)
        case .shoal: return Color(hex: 0xE0A04C)
        case .water: return Color(hex: 0x5E8FA0)
        case .other: return Color.gray
        }
    }
}

struct SpotMapView: View {
    @Environment(AppState.self) private var app
    @Query private var catches: [CatchRecord]
    @Query private var saved: [SavedPlace]

    @State private var camera: MapCameraPosition = .automatic
    @State private var region: MKCoordinateRegion?
    @State private var selected: Spot?
    @State private var focusedCatch: CatchRecord?
    @State private var anchor: CLLocationCoordinate2D?
    @State private var showPlaces = false
    @AppStorage("map.hybrid") private var hybrid = false
    @AppStorage("map.spots") private var fishing = true
    @AppStorage("map.ramps") private var ramps = true
    @AppStorage("map.saved") private var favorites = true
    @AppStorage("map.catches") private var history = true

    var body: some View {
        Map(position: $camera) {
            UserAnnotation()
            Marker(app.place.name, systemImage: "scope", coordinate: app.place.coordinate).tint(Theme.accent)
            if let anchor, let region {
                MapPolyline(coordinates: [anchor, region.center]).stroke(Theme.amber, lineWidth: 3)
                Marker("Alku", systemImage: "ruler", coordinate: anchor).tint(Theme.amber)
            }
            mapPins
        }
        .mapStyle(hybrid ? .hybrid(elevation: .flat) : .standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .mapControls { MapUserLocationButton(); MapCompass(); MapScaleView() }
        .onMapCameraChange(frequency: .onEnd) { region = $0.region }
        .overlay(alignment: .topLeading) { layerMenu.padding(12) }
        .overlay {
            Image(systemName: "plus").font(.title2.bold()).foregroundStyle(.white)
                .shadow(color: .black, radius: 2).allowsHitTesting(false).accessibilityHidden(true)
        }
        .safeAreaInset(edge: .bottom) { actions }
        .onAppear { if region == nil { recenter() } }
        .onChange(of: app.place) { _, _ in recenter() }
        .sheet(item: $selected) { spot in
            SpotSheet(spot: spot).presentationDetents([.medium, .large])
        }
        .sheet(item: $focusedCatch) { record in
            NavigationStack { CatchDetailView(record: record) }
        }
        .sheet(isPresented: $showPlaces) { PlacePickerView() }
    }

    @MapContentBuilder private var mapPins: some MapContent {
        ForEach(visibleSpots) { spot in
            Annotation(spot.displayName, coordinate: spot.coordinate) {
                pin(spot.kind.symbol, spot.kind.tint, spot.displayName) { selected = spot }
            }.annotationTitles(.hidden)
        }
        if favorites {
            ForEach(saved) { p in
                Annotation(p.name, coordinate: p.coordinate) {
                    pin("star.fill", .orange, p.name) {
                        selected = Spot(id: 0, la: p.latitude, lo: p.longitude, k: .other, n: p.name, a: nil, w: nil)
                    }
                }
            }
        }
        if history {
            ForEach(catches) { c in
                Annotation(c.species, coordinate: c.coordinate) {
                    pin("fish.fill", .indigo, c.species) { focusedCatch = c }
                }.annotationTitles(.hidden)
            }
        }
    }

    private func pin(_ symbol: String, _ tint: Color, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                .frame(width: 31, height: 31).background(tint, in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
        }.buttonStyle(.plain).accessibilityLabel(title)
    }

    private var layerMenu: some View {
        VStack(alignment: .leading, spacing: 10) {
            Menu {
                Toggle("Kalapaikat", isOn: $fishing)
                Toggle("Veneenlaskupaikat", isOn: $ramps)
                Toggle("Omat paikat", isOn: $favorites)
                Toggle("Saaliit", isOn: $history)
                Divider()
                Toggle("Satelliittikuva", isOn: $hybrid)
                Button("Syvyyskartta tästä") {
                    app.depthOrigin = GeoPoint(region?.center ?? app.place.coordinate)
                    app.service = .depths
                }
            } label: {
                Label("Tasot", systemImage: "square.3.layers.3d")
                    .font(.subheadline.bold()).padding(12).background(.regularMaterial, in: Capsule())
            }
            Button { showPlaces = true } label: {
                Label("Hae paikka", systemImage: "magnifyingglass").font(.subheadline.bold())
                    .padding(12).background(.regularMaterial, in: Capsule())
            }
        }
    }

    @ViewBuilder private var actions: some View {
        if let region {
            VStack(spacing: 8) {
                if let anchor {
                    Text("Etäisyys lähtöpisteestä · \(distance(anchor, region.center))").bold()
                } else if region.span.latitudeDelta > 2 && (fishing || ramps) {
                    Text("Lähennä nähdäksesi karttamerkit")
                } else {
                    Text("Siirrä ristikko haluamaasi paikkaan")
                }
                HStack(spacing: 14) {
                    Button { recenter() } label: { Label("Keskitä", systemImage: "scope").labelStyle(.iconOnly) }
                    Button {
                        anchor = anchor == nil ? region.center : nil
                    } label: { Label(anchor == nil ? "Mittaa" : "Lopeta", systemImage: "ruler") }
                    Button {
                        selected = Spot(id: 0, la: region.center.latitude, lo: region.center.longitude,
                                        k: .other, n: "Oma paikka", a: nil, w: nil)
                    } label: { Label("Merkitse", systemImage: "mappin.and.ellipse") }
                    .buttonStyle(.borderedProminent).foregroundStyle(.black)
                }.font(.subheadline.bold()).controlSize(.large)
            }.font(.caption).padding(10).frame(maxWidth: .infinity)
                .background(.regularMaterial)
        }
    }

    private var visibleSpots: [Spot] {
        guard let r = region, r.span.latitudeDelta <= 2 else { return [] }
        return SpotStore.visible(in: r.center, height: r.span.latitudeDelta, width: r.span.longitudeDelta,
                                 fishing: fishing, ramps: ramps)
    }

    private func recenter() {
        anchor = nil
        let r = MKCoordinateRegion(center: app.place.coordinate,
                                   span: MKCoordinateSpan(latitudeDelta: 0.18, longitudeDelta: 0.18))
        region = r
        camera = .region(r)
    }
}

private func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> String {
    let meters = CLLocation(latitude: a.latitude, longitude: a.longitude)
        .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    return meters < 1000 ? "\(Fmt.num(meters)) m" : "\(Fmt.num(meters / 1000, 2)) km"
}

struct SpotSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var saved: [SavedPlace]
    let spot: Spot
    @State private var name = ""
    @State private var failed = false

    private var title: String {
        let custom = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? spot.displayName : custom
    }

    private var isSaved: Bool {
        saved.contains { abs($0.latitude - spot.la) < 0.00005 && abs($0.longitude - spot.lo) < 0.00005 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Label(spot.displayName, systemImage: spot.kind.symbol).font(.title2.bold())
                Text("\(spot.kind.title) · \(distance(spot.coordinate, app.place.coordinate)) paikasta \(app.place.name)")
                    .font(.subheadline).foregroundStyle(.secondary)
                if let note = spot.accessNote {
                    Label(note, systemImage: "exclamationmark.circle").foregroundStyle(Theme.amber)
                }
                if spot.kind == .ramp {
                    Text("LIPAS-piste voi osoittaa satamaan. Tarkista luiskan sijainti, käyttöoikeus ja mahdolliset maksut.")
                        .font(.footnote).foregroundStyle(Theme.amber)
                }
                if !isSaved { TextField("Oma nimi paikalle", text: $name).textFieldStyle(.roundedBorder) }
                HStack {
                    Button {
                        context.insert(SavedPlace(name: title, latitude: spot.la, longitude: spot.lo))
                        do { try context.save() } catch { context.rollback(); failed = true }
                    } label: {
                        Label(isSaved ? "Tallennettu" : "Tallenna", systemImage: isSaved ? "star.fill" : "star")
                    }.disabled(isSaved)
                    Spacer()
                    ShareLink(item: "https://maps.apple.com/?ll=\(spot.la),\(spot.lo)&q=Kalapaikka") {
                        Label("Jaa sijainti", systemImage: "square.and.arrow.up")
                    }
                }.buttonStyle(.bordered)
                Button {
                    app.setPlace(Place(name: title, lat: spot.la, lon: spot.lo))
                    dismiss()
                    app.service = nil
                    app.tab = .today
                } label: {
                    Label("Näytä kalakeli", systemImage: "cloud.sun.fill").frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent).controlSize(.large).foregroundStyle(.black)
                if let url = spot.websiteURL { Link("Paikan verkkosivu", destination: url) }
                Link("Tarkista luvat ja rajoitukset", destination: URL(string: "https://www.kalastusrajoitukset.fi/")!)
                Text("Kartta on suunnitteluun. Älä käytä sitä navigointiin. © OpenStreetMap-tekijät (ODbL) · Jyväskylän yliopisto / LIPAS (CC BY 4.0).")
                    .font(.caption2).foregroundStyle(.secondary)
            }.padding(20)
        }.alert("Paikan tallennus epäonnistui", isPresented: $failed) { Button("OK") {} }
    }
}
