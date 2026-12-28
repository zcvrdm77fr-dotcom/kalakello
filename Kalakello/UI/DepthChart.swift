import SwiftUI
import MapKit
import SwiftData

extension GeoPoint {
    init(_ c: CLLocationCoordinate2D) { self.init(lat: c.latitude, lon: c.longitude) }
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
}

private struct DepthArea: Equatable {
    let center: GeoPoint
    let width: Double
    let height: Double
    let layer: DepthLayer
    var close: Bool { height <= 0.36 && width <= 0.6 }
}

struct DepthChart: View {
    @Environment(AppState.self) private var app
    let initial: GeoPoint
    @State private var area: DepthArea?
    @State private var sample = "Haetaan…"
    @State private var status = ""
    @State private var lines = [Int:[SeaGrid.Segment]]()
    @State private var generation = 0
    @State private var camera: GeoPoint?
    @State private var focusID = 0
    @State private var pin: Spot?
    @State private var locating = false
    @State private var locationError = false
    @AppStorage("ff.chart.layer") private var layer = DepthLayer.sea

    var body: some View {
        VStack(spacing: 0) {
            Picker("Vesialue", selection: $layer) {
                ForEach(DepthLayer.allCases) { mode in Text(mode.rawValue).tag(mode) }
            }.pickerStyle(.segmented).padding(.horizontal).padding(.bottom, 8)
            DepthCanvas(start: camera ?? initial, focusID: focusID, layer: layer, lines: lines,
                        generation: generation, changed: { area = $0 })
                .overlay {
                    Image(systemName: "plus").font(.title2.bold()).foregroundStyle(.white)
                        .shadow(color: .black, radius: 2).allowsHitTesting(false)
                }
                .overlay(alignment: .topTrailing) {
                    VStack {
                        Button { focus(initial) } label: { Label("Alkupiste", systemImage: "scope") }
                        Button { Task { await locate() } } label: { Label("Oma sijainti", systemImage: "location.fill") }
                            .disabled(locating)
                    }.labelStyle(.iconOnly).buttonStyle(.borderedProminent).controlSize(.large)
                        .foregroundStyle(.black).padding(10)
                }
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("SYVYYS RISTIKOSSA").font(.caption2.bold()).foregroundStyle(.secondary)
                    Text(sample).font(.title3.bold()).minimumScaleFactor(0.7)
                }
                Spacer()
                Button {
                    if let p = area?.center {
                        pin = Spot(id: 0, la: p.lat, lo: p.lon, k: .other, n: "Karttapiste", a: nil, w: nil)
                    }
                } label: { Label("Merkitse", systemImage: "mappin") }.buttonStyle(.bordered)
            }.padding(.horizontal).padding(.top, 12)
            VStack(alignment: .leading, spacing: 4) {
                if !status.isEmpty { Text(status).foregroundStyle(Theme.amber) }
                Text(layer == .sea ? "Mallin ruutukoko noin 125 m. Käyrät ovat arvioita." : "Aineisto kattaa osan järvistä.")
                Text(layer.caption + " · Ei navigointiin.")
            }.frame(maxWidth: .infinity, alignment: .leading).font(.caption)
                .foregroundStyle(.secondary).padding(.horizontal).padding(.vertical, 9)
        }
        .onChange(of: layer) { _, value in
            if let a = area { area = DepthArea(center: a.center, width: a.width, height: a.height, layer: value) }
        }
        .task(id: area) { await updateSample() }
        .task(id: area) { await updateLines() }
        .sheet(item: $pin) { spot in SpotSheet(spot: spot).presentationDetents([.medium, .large]) }
        .alert("Sijaintia ei saatu", isPresented: $locationError) { Button("OK") {} }
    }

    private func focus(_ point: GeoPoint) { camera = point; focusID += 1 }

    private func locate() async {
        locating = true
        defer { locating = false }
        if let location = await app.locationService.requestOnce() { focus(GeoPoint(location.coordinate)) }
        else { locationError = true }
    }

    private func updateSample() async {
        guard let current = area else { return }
        sample = "Haetaan…"
        do {
            try await Task.sleep(for: .milliseconds(420))
            let value = try await current.layer.sample(current.center)
            guard !Task.isCancelled, area == current else { return }
            sample = value ?? "Ei syvyystietoa"
        } catch { if !Task.isCancelled { sample = "Haku epäonnistui" } }
    }

    private func updateLines() async {
        guard let current = area else { return }
        if !lines.isEmpty { lines = [:]; generation += 1 }
        status = ""
        guard current.close else { status = "Lähennä karttaa nähdäksesi käyrät."; return }
        guard current.layer == .sea else { return }
        status = "Haetaan syvyyskäyriä…"
        do {
            try await Task.sleep(for: .milliseconds(550))
            let result = try await DepthLayer.lines(at: current.center, height: current.height, width: current.width)
            guard !Task.isCancelled, area == current else { return }
            lines = result
            generation += 1
            status = result.isEmpty ? "Ei mallikäyriä tässä näkymässä." : "Käyrät metreinä · vaalea on matalampi"
        } catch { if !Task.isCancelled { status = "Tarkempia mallikäyriä ei saatu." } }
    }
}

private final class DepthTiles: MKTileOverlay {
    let source: DepthLayer
    init(source: DepthLayer) {
        self.source = source
        super.init(urlTemplate: nil)
        minimumZ = 10
        maximumZ = 18
        canReplaceMapContent = false
    }
    override func url(forTilePath path: MKTileOverlayPath) -> URL {
        source.tile(x: path.x, y: path.y, z: path.z)
    }
}

private final class ContourLabel: MKPointAnnotation {}

private struct DepthCanvas: UIViewRepresentable {
    let start: GeoPoint
    let focusID: Int
    let layer: DepthLayer
    let lines: [Int:[SeaGrid.Segment]]
    let generation: Int
    let changed: (DepthArea) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(changed: changed) }
    func makeUIView(context: Context) -> MKMapView {
        let view = MKMapView()
        view.isPitchEnabled = false
        view.isRotateEnabled = false
        view.showsScale = true
        view.pointOfInterestFilter = .excludingAll
        view.overrideUserInterfaceStyle = .light
        view.delegate = context.coordinator
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.recenter(_:))))
        return view
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let co = context.coordinator
        if co.layer != layer {
            if let tile = co.tile { map.removeOverlay(tile) }
            let tile = DepthTiles(source: layer)
            co.tile = tile
            co.layer = layer
            map.addOverlay(tile, level: .aboveRoads)
        }
        if co.focus != focusID {
            co.focus = focusID
            map.setRegion(MKCoordinateRegion(center: start.coordinate, latitudinalMeters: 6600,
                                             longitudinalMeters: 4100), animated: false)
        }
        if generation != co.drawn {
            co.drawn = generation
            co.draw(lines, map: map)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var layer: DepthLayer?
        var tile: DepthTiles?
        var focus = -1
        var drawn = -1
        var colors = [ObjectIdentifier:UIColor]()
        let changed: (DepthArea) -> Void
        init(changed: @escaping (DepthArea) -> Void) { self.changed = changed }

        @objc func recenter(_ gesture: UITapGestureRecognizer) {
            guard let map = gesture.view as? MKMapView else { return }
            map.setCenter(map.convert(gesture.location(in: map), toCoordinateFrom: map), animated: true)
        }

        func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
            guard let layer else { return }
            let a = DepthArea(center: GeoPoint(map.centerCoordinate), width: map.region.span.longitudeDelta,
                              height: map.region.span.latitudeDelta, layer: layer)
            DispatchQueue.main.async { self.changed(a) }
        }

        func draw(_ layers: [Int:[SeaGrid.Segment]], map: MKMapView) {
            map.removeOverlays(map.overlays.filter { $0 is MKMultiPolyline })
            map.removeAnnotations(map.annotations.compactMap { $0 as? ContourLabel })
            colors.removeAll()
            var labels = [CGPoint]()
            for value in layers.keys.sorted() {
                guard let edges = layers[value], !edges.isEmpty else { continue }
                let paths = edges.map { edge -> MKPolyline in
                    let pair = [edge.start.coordinate, edge.end.coordinate]
                    return MKPolyline(coordinates: pair, count: 2)
                }
                let overlay = MKMultiPolyline(paths)
                let c = min(1, CGFloat(value)/40)
                colors[ObjectIdentifier(overlay)] = UIColor(red: 0.02, green: 0.55-0.38*c, blue: 0.71-0.22*c, alpha: 0.86)
                map.addOverlay(overlay, level: .aboveRoads)
                var count = 0
                for index in stride(from: 0, to: edges.count, by: max(1, edges.count/100)) {
                    if count >= 3 || labels.count >= 16 { break }
                    let coordinate = edges[index].start.coordinate
                    let point = map.convert(coordinate, toPointTo: map)
                    guard map.bounds.insetBy(dx: 30, dy: 38).contains(point),
                          !labels.contains(where: { hypot($0.x-point.x, $0.y-point.y) < 90 }) else { continue }
                    let label = ContourLabel()
                    label.coordinate = coordinate
                    label.title = "\(value) m"
                    map.addAnnotation(label)
                    labels.append(point)
                    count += 1
                }
            }
        }

        func mapView(_ map: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let label = annotation as? ContourLabel else { return nil }
            let pin = MKAnnotationView(annotation: label, reuseIdentifier: nil)
            let text = UILabel()
            text.text = label.title
            text.textColor = .white
            text.font = .boldSystemFont(ofSize: 10)
            text.backgroundColor = UIColor(red: 0, green: 0.22, blue: 0.34, alpha: 0.87)
            text.textAlignment = .center
            text.layer.cornerRadius = 6
            text.clipsToBounds = true
            pin.bounds = CGRect(x: 0, y: 0, width: 38, height: 17)
            text.frame = pin.bounds
            pin.addSubview(text)
            return pin
        }

        func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tiles = overlay as? MKTileOverlay { return MKTileOverlayRenderer(tileOverlay: tiles) }
            if let curves = overlay as? MKMultiPolyline {
                let pen = MKMultiPolylineRenderer(multiPolyline: curves)
                pen.strokeColor = colors[ObjectIdentifier(curves)] ?? .systemBlue
                pen.lineWidth = 1.4
                pen.lineCap = .round
                return pen
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
