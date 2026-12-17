import SwiftUI

// MARK: - Tipos

struct TypesView: View {
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(PokeType.all, id: \.self) { type in
                    NavigationLink(value: Route.type(type)) {
                        Text(PokeType.name(type))
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(PokeType.color(type), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Tipos")
    }
}

struct TypeDetailView: View {
    let type: String
    @EnvironmentObject private var store: DexStore

    private func attack(_ value: Double) -> [String] {
        PokeType.all.filter { PokeType.multiplier(attack: type, defense: [$0]) == value }
    }

    private func defense(_ value: Double) -> [String] {
        PokeType.all.filter { PokeType.multiplier(attack: $0, defense: [type]) == value }
    }

    private var members: [DexEntry] {
        store.entries.filter { (store.typesById[$0.id] ?? []).contains(type) }
    }

    var body: some View {
        List {
            Section("Ataque") {
                relation("Super efetivo (2×) contra", attack(2))
                relation("Pouco efetivo (½×) contra", attack(0.5))
                relation("Sem efeito (0×) contra", attack(0))
            }
            Section("Defesa") {
                relation("Fraco (2×) contra", defense(2))
                relation("Resiste (½×) a", defense(0.5))
                relation("Imune (0×) a", defense(0))
            }
            Section("Pokémon deste tipo (\(members.count))") {
                ForEach(members) { entry in
                    NavigationLink(value: Route.pokemon(entry.id)) {
                        PokemonRow(entry: entry, types: store.typesById[entry.id] ?? [])
                    }
                }
            }
        }
        .navigationTitle(PokeType.name(type))
    }

    @ViewBuilder
    private func relation(_ title: String, _ types: [String]) -> some View {
        if !types.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.subheadline).foregroundStyle(.secondary)
                FlowLayout(spacing: 4) {
                    ForEach(types, id: \.self) { TypeBadge(type: $0, small: true) }
                }
            }
        }
    }
}

// MARK: - Golpes

struct MovesView: View {
    @State private var moves: [NamedResource] = []
    @State private var search = ""
    @State private var failed = false

    private var filtered: [NamedResource] {
        let q = search.lowercased().replacingOccurrences(of: " ", with: "-")
        return q.isEmpty ? moves : moves.filter { $0.name.contains(q) }
    }

    var body: some View {
        Group {
            if moves.isEmpty {
                if failed {
                    ErrorView(message: "Não foi possível carregar os golpes.") { Task { await load() } }
                } else {
                    LoadingView()
                }
            } else {
                List(filtered, id: \.name) { move in
                    NavigationLink(value: Route.move(move.name)) { Text(move.name.pretty) }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Golpes")
        .searchable(text: $search, prompt: "Buscar golpe (em inglês)")
        .task { await load() }
    }

    private func load() async {
        guard moves.isEmpty else { return }
        failed = false
        do {
            moves = try await API.shared.get(PagedList.self, path: "move?limit=2000").results
                .sorted { $0.name < $1.name }
        } catch {
            failed = true
        }
    }
}

struct MoveDetailView: View {
    let name: String
    @State private var move: Move?
    @State private var failed = false

    var body: some View {
        List {
            if let move {
                Section {
                    HStack {
                        NavigationLink(value: Route.type(move.type.name)) { TypeBadge(type: move.type.name) }
                        if let dc = move.damageClass {
                            Text(Labels.damageClass(dc.name)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    InfoRow(label: "Poder", value: move.power.map(String.init) ?? "—")
                    InfoRow(label: "Precisão", value: move.accuracy.map { "\($0)%" } ?? "—")
                    InfoRow(label: "PP", value: move.pp.map(String.init) ?? "—")
                    if let p = move.priority, p != 0 { InfoRow(label: "Prioridade", value: p > 0 ? "+\(p)" : "\(p)") }
                    if let g = move.generation {
                        InfoRow(label: "Introduzido na", value: g.name.replacingOccurrences(of: "generation-", with: "Geração ").uppercased())
                    }
                }
                if let effect = Lang.pick(move.effectEntries, language: \.language.name, value: \.shortEffect) {
                    Section("Efeito") {
                        Text(effect.replacingOccurrences(of: "$effect_chance", with: "\(move.effectChance ?? 0)"))
                    }
                }
                if let flavor = Lang.pick(move.flavorTextEntries, language: \.language.name, value: \.flavorText) {
                    Section("Descrição no jogo") { Text(flavor.cleanedFlavor) }
                }
            } else if failed {
                Text("Não foi possível carregar este golpe.").foregroundStyle(.secondary)
            } else {
                LoadingView()
            }
        }
        .navigationTitle(move?.names.localized(fallback: name.pretty) ?? name.pretty)
        .task {
            guard move == nil else { return }
            do { move = try await API.shared.move(name) } catch { failed = true }
        }
    }
}

// MARK: - Habilidades

struct AbilityDetailView: View {
    let name: String
    @State private var ability: Ability?
    @State private var failed = false

    var body: some View {
        List {
            if let ability {
                if let effect = Lang.pick(ability.effectEntries, language: \.language.name, value: \.effect) {
                    Section("Efeito") { Text(effect.cleanedFlavor) }
                }
                if let flavor = Lang.pick(ability.flavorTextEntries, language: \.language.name, value: \.flavorText) {
                    Section("Descrição no jogo") { Text(flavor.cleanedFlavor) }
                }
            } else if failed {
                Text("Não foi possível carregar esta habilidade.").foregroundStyle(.secondary)
            } else {
                LoadingView()
            }
        }
        .navigationTitle(ability?.names.localized(fallback: name.pretty) ?? name.pretty)
        .task {
            guard ability == nil else { return }
            do { ability = try await API.shared.ability(name) } catch { failed = true }
        }
    }
}
