import SwiftUI

struct SaalisvirtaView: View {
    @Environment(AppState.self) private var app
    @State private var posts = [PublicCatch]()
    @State private var loading = false
    @State private var failed = false
    @State private var loadedAt: Date?

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop(phase: nil)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        Button { app.service = .publish } label: {
                            Label("Julkaise saalis", systemImage: "plus.circle.fill")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 32)
                        }.buttonStyle(.borderedProminent).foregroundStyle(.black)
                        ServiceStrip(services: [.competition, .game, .login, .account])
                        if failed {
                            Label("Virran haku epäonnistui.", systemImage: "wifi.exclamationmark")
                            Button("Yritä uudelleen") { Task { await refresh() } }
                        } else if loading && posts.isEmpty {
                            ProgressView().frame(maxWidth: .infinity).padding()
                        } else if posts.isEmpty && loadedAt != nil {
                            ContentUnavailableView("Ei julkaisuja juuri nyt", systemImage: "fish",
                                description: Text("Lisää kauden saalis. Oma saaliskirjasi pysyy yksityisenä."))
                        }
                        ForEach(posts) { post in
                            PublicCatchCard(post: post)
                        }
                        Button("Avaa koko Saalisvirta ja kommentit") { app.service = .feed }
                            .buttonStyle(.bordered).frame(maxWidth: .infinity)
                        Text("Julkaiseminen, tykkäykset ja kommentointi avautuvat FastFishinin verkkopalvelussa.")
                            .foregroundStyle(.secondary).font(.footnote)
                    }.padding()
                }
                .refreshable { await refresh() }
            }
            .navigationTitle("Saalisvirta")
            .toolbar {
                Button { app.service = .account } label: { Label("Oma tili", systemImage: Service.account.symbol) }
            }
            .task(id: app.service) { if app.service == nil { await refresh() } }
        }
    }

    private func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let recent = try await CommunityAPI.latest()
            try Task.checkCancellation()
            posts = recent
            loadedAt = Date()
            failed = false
        } catch {
            if !Task.isCancelled { failed = true; posts = [] }
        }
    }
}

private struct PublicCatchCard: View {
    @Environment(AppState.self) private var app
    let post: PublicCatch
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(post.username, systemImage: "person.crop.circle.fill").font(.headline)
                Spacer()
                if post.pinned == true { Image(systemName: "pin.fill").foregroundStyle(Theme.amber) }
            }
            AsyncImage(url: post.image) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFit().frame(maxHeight: 420)
                case .failure: Label("Kuva ei ole saatavilla", systemImage: "photo").padding()
                default: ProgressView().frame(height: 160)
                }
            }.frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 16))
            HStack {
                if let fish = post.species { Text(fish.capitalized) }
                if let kg = post.weightKg { Text("\(Fmt.num(kg, 2)) kg") }
                if let cm = post.lengthCm { Text("\(Fmt.num(cm, 1)) cm") }
            }.font(.headline).foregroundStyle(Theme.accent)
            if let text = post.caption, !text.isEmpty { Text(text).lineLimit(5) }
            if let lure = post.lure, !lure.isEmpty { Label(lure, systemImage: "figure.fishing").font(.caption) }
            Button { app.service = .feed } label: {
                HStack {
                    Label("\(post.likeCount)", systemImage: "heart")
                    Label("\(post.commentCount)", systemImage: "bubble.right")
                    Spacer()
                    Text("Avaa virta").font(.subheadline.bold())
                    Image(systemName: "arrow.up.right")
                }.frame(minHeight: 42)
            }
        }.glass()
    }
}
