import SwiftUI

// MARK: - Imagem remota com cache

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
                Image(systemName: "questionmark")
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

// MARK: - Tipos

struct TypeBadge: View {
    let type: String
    var small = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: PokeType.icon(type))
            Text(PokeType.name(type).uppercased())
        }
        .font(small ? .system(size: 9, weight: .bold) : .caption.weight(.bold))
        .foregroundStyle(.white)
        .padding(.horizontal, small ? 6 : 10)
        .padding(.vertical, small ? 3 : 5)
        .background(PokeType.color(type), in: Capsule())
    }
}

/// Barra larga de tipo (como na ficha e nos golpes)
struct TypeBar: View {
    let type: String
    var height: CGFloat = 30

    var body: some View {
        HStack {
            Image(systemName: PokeType.icon(type))
            Spacer()
            Text(PokeType.name(type).uppercased()).font(.caption.weight(.semibold))
            Spacer()
            Image(systemName: PokeType.icon(type)).opacity(0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(height: height)
        .background(PokeType.color(type), in: Capsule())
    }
}

struct CategoryBar: View {
    let damageClass: String
    var height: CGFloat = 30

    private var color: Color {
        switch damageClass {
        case "physical": Color(red: 0.96, green: 0.45, blue: 0.33)
        case "special": Color(red: 0.36, green: 0.47, blue: 0.85)
        default: Color(white: 0.55)
        }
    }

    private var icon: String {
        switch damageClass {
        case "physical": "burst.fill"
        case "special": "circle.dotted.circle"
        default: "circle.lefthalf.filled"
        }
    }

    var body: some View {
        HStack {
            Image(systemName: icon)
            Spacer()
            Text(Labels.damageClass(damageClass).uppercased()).font(.caption.weight(.semibold))
            Spacer()
            Image(systemName: icon).opacity(0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(height: height)
        .background(color, in: Capsule())
    }
}

// MARK: - Cartão da lista (estilo cartão colorido por tipo)

struct PokemonCard: View {
    let item: ListItem
    @EnvironmentObject private var store: DexStore

    private var types: [String] { store.types(item.entry.id) }
    private var main: Color { types.first.map(PokeType.color) ?? .gray }
    private var second: Color { types.count > 1 ? PokeType.color(types[1]) : main }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    Text(Labels.number(item.number))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                    Text(item.entry.displayName)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Button {
                        store.toggle(\.favorites, item.entry.id)
                    } label: {
                        Image(systemName: store.favorites.contains(item.entry.id) ? "heart.fill" : "heart")
                    }
                    Button {
                        store.toggle(\.caught, item.entry.id)
                    } label: {
                        Image(systemName: store.caught.contains(item.entry.id) ? "checkmark.circle.fill" : "checkmark.circle")
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.9))

                HStack(spacing: 6) {
                    if !item.entry.isDefault && item.entry.name.hasSuffix("-gmax") {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 22)
                            .background(.black.opacity(0.15), in: Capsule())
                    }
                    HStack(spacing: 4) {
                        ForEach(types, id: \.self) { t in
                            HStack(spacing: 4) {
                                Image(systemName: PokeType.icon(t))
                                Text(PokeType.name(t).uppercased())
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(height: 22)
                    .background(.black.opacity(0.15), in: Capsule())
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.vertical, 10)

            ZStack {
                UnevenRoundedRectangle(topLeadingRadius: 40, bottomLeadingRadius: 40)
                    .fill(.white.opacity(0.75))
                RemoteImage(url: Sprites.artwork(item.entry.id))
                    .padding(6)
            }
            .frame(width: 86)
        }
        .frame(height: 74)
        .background(
            LinearGradient(colors: [main, second.opacity(0.9)], startPoint: .leading, endPoint: .trailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: main.opacity(0.25), radius: 4, y: 2)
    }
}

// MARK: - Chips

struct Chip<Content: View>: View {
    var active = false
    @ViewBuilder var label: Content

    var body: some View {
        label
            .font(.caption)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(active ? Color.accentColor.opacity(0.18) : Color(.systemGray6), in: Capsule())
            .overlay(Capsule().stroke(Color(.systemGray4), lineWidth: active ? 0 : 0.5))
            .foregroundStyle(active ? Color.accentColor : .primary)
    }
}

/// Chips do jogo selecionado (canto superior direito)
struct GameChips: View {
    @EnvironmentObject private var store: DexStore
    @State private var showPicker = false

    var body: some View {
        Button { showPicker = true } label: {
            HStack(spacing: 2) {
                ForEach(store.game.versions, id: \.self) { v in
                    Text(v.short)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(minWidth: 26, minHeight: 26)
                        .padding(.horizontal, 2)
                        .background(v.color, in: RoundedRectangle(cornerRadius: 7))
                }
            }
        }
        .sheet(isPresented: $showPicker) { GamePicker() }
    }
}

struct GamePicker: View {
    @EnvironmentObject private var store: DexStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Game.all) { game in
                Button {
                    store.game = game
                    dismiss()
                } label: {
                    HStack {
                        HStack(spacing: 2) {
                            ForEach(game.versions, id: \.self) { v in
                                Text(v.short)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(minWidth: 28, minHeight: 28)
                                    .background(v.color, in: RoundedRectangle(cornerRadius: 7))
                            }
                        }
                        .frame(width: 64, alignment: .leading)
                        VStack(alignment: .leading) {
                            Text(game.name).foregroundStyle(.primary)
                            Text(game.region).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if game == store.game { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                    }
                }
            }
            .navigationTitle("Escolha o jogo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fechar") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Blocos genéricos

struct SectionCard<Content: View>: View {
    var title: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { Text(title).font(.title3.weight(.semibold)) }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20))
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

/// Caixa com valor e legenda (ex.: peso / altura)
struct ValuePill: View {
    let value: String
    let caption: String
    let icon: String

    var body: some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.subheadline)
                .frame(maxWidth: .infinity, minHeight: 36)
                .overlay(Capsule().stroke(Color(.systemGray4)))
            Label(caption, systemImage: icon).font(.caption).foregroundStyle(.secondary)
        }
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

/// Layout que quebra linha automaticamente
struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Rotas

extension View {
    /// Destinos de navegação compartilhados por todas as telas
    func withRoutes() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .pokemon(let id): PokemonDetailView(pokemonId: id)
            case .move(let name): MoveDetailView(name: name)
            case .ability(let name): AbilityDetailView(name: name)
            case .type(let type): TypeDetailView(type: type)
            case .item(let name): ItemDetailView(name: name)
            case .region(let name): RegionView(name: name)
            case .location(let name): LocationView(name: name)
            case .team(let id): TeamDetailView(teamId: id)
            }
        }
    }
}
