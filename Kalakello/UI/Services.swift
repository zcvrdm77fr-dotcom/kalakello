import SwiftUI
import SafariServices

enum Service: String, Identifiable, CaseIterable {
    case competition = "Kalakisa"
    case game = "Jarijahti"
    case depths = "Syvyyskartta"
    case ice = "Pilkki"
    case lab = "Viehelabra"
    case chat = "Kalakaveri"
    case fish = "Kalalajit"
    case tackle = "Varusteet"
    case guide = "Kalastusoppaat"
    case feed = "Saalisvirta"
    case publish = "Julkaise saalis"
    case account = "Oma tili"
    case login = "Kirjaudu tai rekisteröidy"
    var id: String { rawValue }

    private var target: (String, String) {
        switch self {
        case .competition: return ("trophy.fill", "kisa/")
        case .game: return ("gamecontroller.fill", "peli/")
        case .depths: return ("water.waves", "#merikartta")
        case .ice: return ("snowflake", "pilkki.html")
        case .lab: return ("slider.horizontal.3", "viehelabra.html")
        case .chat: return ("bubble.left.and.bubble.right.fill", "#kalakaveri")
        case .fish: return ("fish", "#kalalajit")
        case .tackle: return ("backpack.fill", "#varusteet")
        case .guide: return ("book.fill", "kalastusoppaat.html")
        case .feed: return ("fish.fill", "#saaliit")
        case .publish: return ("plus.circle.fill", "#uusi-saalis")
        case .account: return ("person.crop.circle", "saaliit/tili.html")
        case .login: return ("person.badge.key.fill", "saaliit/")
        }
    }

    var symbol: String { target.0 }
    var url: URL { URL(string: "https://fastfishin.com/" + target.1)! }
}

struct ServiceBrowser: UIViewControllerRepresentable {
    let service: Service
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(done: dismiss) }
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let browser = SFSafariViewController(url: service.url)
        browser.preferredControlTintColor = UIColor(Theme.accent)
        browser.preferredBarTintColor = UIColor(Color(hex: 0x0C2732))
        browser.delegate = context.coordinator
        return browser
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        let done: DismissAction
        init(done: DismissAction) { self.done = done }
        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            Task { @MainActor in self.done() }
        }
    }
}

struct ServiceStrip: View {
    @Environment(AppState.self) private var app
    let services: [Service]
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(services) { item in
                    Button { app.service = item } label: {
                        Label(item.rawValue, systemImage: item.symbol)
                            .font(.subheadline.bold()).padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(.white.opacity(0.08), in: Capsule())
                    }
                    .tint(item == .competition ? Theme.amber : Theme.accent)
                }
            }
        }.scrollIndicators(.hidden)
    }
}

struct FeaturesRow: View {
    @Environment(AppState.self) private var app
    var body: some View {
        HStack(spacing: 7) {
            ForEach([Service.depths, .competition, .game, .ice]) { feature in
                Button { app.service = feature } label: {
                    VStack(spacing: 9) {
                        Image(systemName: feature.symbol).font(.system(size: 21, weight: .semibold))
                            .foregroundStyle(feature == .competition ? Theme.amber : (feature == .ice ? .cyan : Theme.accent))
                            .frame(height: 24)
                        Text(feature == .depths ? "Syvyydet" : feature.rawValue)
                            .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08)))
                }.buttonStyle(.plain)
            }
        }
    }
}

struct InAppFeature: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let service: Service

    @ViewBuilder var body: some View {
        switch service {
        case .competition: CupHome()
        case .depths, .game, .ice:
            NavigationStack {
                Group {
                    if service == .depths { DepthChart(initial: app.depthOrigin ?? GeoPoint(app.place.coordinate)) }
                    else if service == .ice { IceMode() }
                    else { GameScreen() }
                }
                .navigationTitle(service == .game ? "" : service.rawValue)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Sulje") { dismiss() } }
                    if service == .game {
                        ToolbarItem(placement: .primaryAction) {
                            Label("Oma peli · offline", systemImage: "iphone").font(.caption.bold()).foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
        default: ServiceBrowser(service: service).ignoresSafeArea()
        }
    }
}
