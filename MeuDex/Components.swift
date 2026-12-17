import SwiftUI

struct RemoteImage: View {
    let url: URL?
    var pixelated = false

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(pixelated ? .none : .high)
                    .scaledToFit()
            } else if failed {
                Image(systemName: "questionmark.circle")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .task(id: url) {
            image = nil
            failed = false
            guard let url else { failed = true; return }
            image = await ImageLoader.shared.load(url)
            failed = image == nil
        }
    }
}

struct TypeBadge: View {
    let type: String
    var small = false

    var body: some View {
        Text(PokeType.name(type))
            .font(small ? .caption2.weight(.semibold) : .caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, small ? 6 : 10)
            .padding(.vertical, small ? 2 : 4)
            .background(PokeType.color(type), in: Capsule())
    }
}

struct PokemonRow: View {
    let entry: DexEntry
    let types: [String]
    var isFavorite = false

    var body: some View {
        HStack(spacing: 12) {
            RemoteImage(url: Sprites.icon(entry.id), pixelated: true)
                .frame(width: 56, height: 56)
                .background((types.first.map(PokeType.color) ?? .gray).opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(Labels.number(entry.id))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    if isFavorite {
                        Image(systemName: "star.fill").font(.caption2).foregroundStyle(.yellow)
                    }
                }
                Text(entry.displayName).font(.headline)
                HStack(spacing: 4) {
                    ForEach(types, id: \.self) { TypeBadge(type: $0, small: true) }
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct SectionCard<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

struct LoadingView: View {
    var body: some View {
        ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
    }
}

struct ErrorView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(.secondary)
            Text(message).multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("Tentar de novo", action: retry).buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

extension View {
    /// Destinos de navegação compartilhados por todas as abas
    func withRoutes() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .pokemon(let id): PokemonDetailView(speciesId: id)
            case .move(let name): MoveDetailView(name: name)
            case .ability(let name): AbilityDetailView(name: name)
            case .type(let type): TypeDetailView(type: type)
            }
        }
    }
}
