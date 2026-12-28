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
