import SwiftUI

enum DetailTab: String, CaseIterable, Identifiable {
    case about = "Sobre"
    case stats = "Status"
    case evolution = "Evolução"
    case moves = "Golpes"
    case locations = "Locais"
    var id: String { rawValue }
}

struct PokemonDetailView: View {
    let speciesId: Int

    @EnvironmentObject private var store: DexStore
    @State private var species: Species?
    @State private var pokemon: Pokemon?
    @State private var formId: Int?
    @State private var tab: DetailTab = .about
    @State private var shiny = false
    @State private var errorMessage: String?
    @State private var reloadToken = 0

    private var types: [String] { pokemon?.types.sorted { $0.slot < $1.slot }.map(\.type.name) ?? [] }
    private var mainColor: Color { types.first.map(PokeType.color) ?? .gray }
    private var title: String {
        species?.names.localized(fallback: species?.name.pretty ?? "") ?? store.entry(speciesId)?.displayName ?? ""
    }

    var body: some View {
        ScrollView {
            if let pokemon, let species {
                VStack(spacing: 16) {
                    header(pokemon, species)
                    Picker("Seção", selection: $tab) {
                        ForEach(DetailTab.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch tab {
                    case .about: AboutSection(pokemon: pokemon, species: species)
                    case .stats: StatsSection(pokemon: pokemon, color: mainColor)
                    case .evolution: EvolutionSection(chainURL: species.evolutionChain?.url)
                    case .moves: MovesSection(pokemon: pokemon)
                    case .locations: LocationsSection(pokemonId: pokemon.id)
                    }
                }
                .padding()
            } else if let errorMessage {
                ErrorView(message: errorMessage) { reloadToken += 1 }
            } else {
                LoadingView()
            }
        }
        .background(
            LinearGradient(colors: [mainColor.opacity(0.25), .clear], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    store.toggleFavorite(speciesId)
                } label: {
                    Image(systemName: store.favorites.contains(speciesId) ? "star.fill" : "star")
                        .foregroundStyle(.yellow)
                }
            }
        }
        .task(id: "\(formId ?? speciesId)-\(reloadToken)") { await load() }
    }

    private func load() async {
        errorMessage = nil
        do {
            if species == nil { species = try await API.shared.species(speciesId) }
            let id = formId ?? species?.varieties.first(where: \.isDefault)?.pokemon.id ?? speciesId
            pokemon = try await API.shared.pokemon(id)
        } catch {
            errorMessage = "Não foi possível carregar este Pokémon."
        }
    }

    @ViewBuilder
    private func header(_ pokemon: Pokemon, _ species: Species) -> some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                RemoteImage(url: Sprites.artwork(pokemon.id, shiny: shiny))
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                Button {
                    shiny.toggle()
                } label: {
                    Label("Shiny", systemImage: shiny ? "sparkles" : "sparkle")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(shiny ? Color.yellow : Color.secondary)
            }

            Text(Labels.number(species.id))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)

            if let genus = Lang.pick(species.genera, language: \.language.name, value: \.genus) {
                Text(genus).font(.subheadline).foregroundStyle(.secondary)
            }

            HStack {
                ForEach(types, id: \.self) { t in
                    NavigationLink(value: Route.type(t)) { TypeBadge(type: t) }
                }
            }

            if species.varieties.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(species.varieties, id: \.pokemon.name) { v in
                            let id = v.pokemon.id ?? speciesId
                            let selected = id == pokemon.id
                            Button(formLabel(v, species: species)) { formId = id }
                                .buttonStyle(.bordered)
                                .tint(selected ? mainColor : Color.secondary)
                                .font(.caption)
                        }
                    }
                }
            }
        }
    }

    private func formLabel(_ v: Variety, species: Species) -> String {
        if v.isDefault { return "Padrão" }
        let suffix = v.pokemon.name.replacingOccurrences(of: species.name + "-", with: "")
        return suffix.pretty
    }
}

// MARK: - Sobre

struct AboutSection: View {
    let pokemon: Pokemon
    let species: Species

    private var flavor: String? {
        Lang.pick(species.flavorTextEntries, language: \.language.name, value: \.flavorText)?.cleanedFlavor
    }

    private var genderText: String {
        if species.genderRate < 0 { return "Sem gênero" }
        let female = Double(species.genderRate) / 8 * 100
        return String(format: "♂ %.1f%% · ♀ %.1f%%", 100 - female, female)
    }

    private var defense: [(type: String, value: Double)] {
        PokeType.defensiveProfile(pokemon.types.map(\.type.name)).filter { $0.value != 1 }
    }

    var body: some View {
        VStack(spacing: 16) {
            if let flavor {
                SectionCard(title: "Descrição") { Text(flavor) }
            }

            SectionCard(title: "Dados") {
                InfoRow(label: "Altura", value: String(format: "%.1f m", Double(pokemon.height) / 10))
                InfoRow(label: "Peso", value: String(format: "%.1f kg", Double(pokemon.weight) / 10))
                InfoRow(label: "Gênero", value: genderText)
                InfoRow(label: "Taxa de captura", value: "\(species.captureRate)")
                if let happiness = species.baseHappiness {
                    InfoRow(label: "Amizade base", value: "\(happiness)")
                }
                if let exp = pokemon.baseExperience {
                    InfoRow(label: "Experiência base", value: "\(exp)")
                }
                if let hatch = species.hatchCounter {
                    InfoRow(label: "Passos para chocar", value: "\(hatch * 255)")
                }
                InfoRow(label: "Grupos de ovo", value: species.eggGroups.map(\.name.pretty).joined(separator: ", "))
                if let habitat = species.habitat {
                    InfoRow(label: "Habitat", value: habitat.name.pretty)
                }
                InfoRow(label: "Geração", value: species.generation.name.replacingOccurrences(of: "generation-", with: "").uppercased())
                if species.isLegendary { InfoRow(label: "Categoria", value: "Lendário") }
                if species.isMythical { InfoRow(label: "Categoria", value: "Mítico") }
                if species.isBaby { InfoRow(label: "Categoria", value: "Bebê") }
            }

            SectionCard(title: "Habilidades") {
                ForEach(pokemon.abilities.sorted { $0.slot < $1.slot }, id: \.ability.name) { a in
                    NavigationLink(value: Route.ability(a.ability.name)) {
                        HStack {
                            Text(a.ability.name.pretty)
                            if a.isHidden {
                                Text("Oculta").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            SectionCard(title: "Dano recebido") {
                let groups: [(String, Double)] = [("4×", 4), ("2×", 2), ("½×", 0.5), ("¼×", 0.25), ("0×", 0)]
                ForEach(groups, id: \.0) { group in
                    let list = defense.filter { $0.value == group.1 }.map(\.type)
                    if !list.isEmpty {
                        HStack(alignment: .top) {
                            Text(group.0).font(.subheadline.bold()).frame(width: 32, alignment: .leading)
                            FlowLayout(spacing: 4) {
                                ForEach(list, id: \.self) { TypeBadge(type: $0, small: true) }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Layout simples que quebra linha automaticamente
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

// MARK: - Status

struct StatsSection: View {
    let pokemon: Pokemon
    let color: Color

    var body: some View {
        SectionCard(title: "Status base") {
            ForEach(pokemon.stats, id: \.stat.name) { s in
                HStack {
                    Text(Labels.stat(s.stat.name))
                        .font(.subheadline)
                        .frame(width: 90, alignment: .leading)
                    Text("\(s.baseStat)")
                        .font(.subheadline.monospacedDigit().bold())
                        .frame(width: 36, alignment: .trailing)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.secondary.opacity(0.2))
                            Capsule().fill(barColor(s.baseStat))
                                .frame(width: geo.size.width * min(Double(s.baseStat) / 255, 1))
                        }
                    }
                    .frame(height: 8)
                }
            }
            Divider()
            HStack {
                Text("Total").font(.subheadline.bold())
                Spacer()
                Text("\(pokemon.stats.reduce(0) { $0 + $1.baseStat })").font(.subheadline.monospacedDigit().bold())
            }
            let evs = pokemon.stats.filter { $0.effort > 0 }
            if !evs.isEmpty {
                InfoRow(
                    label: "EVs concedidos",
                    value: evs.map { "\($0.effort) \(Labels.stat($0.stat.name))" }.joined(separator: ", ")
                )
            }
        }
    }

    private func barColor(_ value: Int) -> Color {
        switch value {
        case ..<50: .red
        case ..<80: .orange
        case ..<100: .yellow
        case ..<130: .green
        default: .teal
        }
    }
}

// MARK: - Evolução

struct EvolutionSection: View {
    let chainURL: String?

    @State private var chain: EvolutionChain?
    @State private var failed = false

    private struct Step: Hashable {
        let from: NamedResource
        let to: NamedResource
        let conditions: String
    }

    private func steps(_ link: ChainLink) -> [Step] {
        link.evolvesTo.flatMap { next -> [Step] in
            let conditions = next.evolutionDetails.map(describe).joined(separator: " ou ")
            return [Step(from: link.species, to: next.species, conditions: conditions)] + steps(next)
        }
    }

    var body: some View {
        SectionCard(title: "Cadeia evolutiva") {
            if let chain {
                let list = steps(chain.chain)
                if list.isEmpty {
                    Text("Este Pokémon não evolui.").foregroundStyle(.secondary)
                    card(chain.chain.species)
                } else {
                    ForEach(list, id: \.self) { step in
                        HStack {
                            card(step.from)
                            VStack(spacing: 4) {
                                Image(systemName: "arrow.right")
                                Text(step.conditions)
                                    .font(.caption2)
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            card(step.to)
                        }
                        Divider()
                    }
                }
            } else if failed || chainURL == nil {
                Text("Não foi possível carregar a evolução.").foregroundStyle(.secondary)
            } else {
                LoadingView()
            }
        }
        .task {
            guard let chainURL, chain == nil else { return }
            do { chain = try await API.shared.get(EvolutionChain.self, url: chainURL) } catch { failed = true }
        }
    }

    private func card(_ species: NamedResource) -> some View {
        let id = species.id ?? 0
        return NavigationLink(value: Route.pokemon(id)) {
            VStack(spacing: 2) {
                RemoteImage(url: Sprites.artwork(id)).frame(width: 72, height: 72)
                Text(species.name.pretty).font(.caption).lineLimit(1)
            }
            .frame(width: 90)
        }
        .buttonStyle(.plain)
    }

    private func describe(_ d: EvolutionDetail) -> String {
        var parts: [String] = []
        switch d.trigger.name {
        case "level-up": parts.append(d.minLevel.map { "Nível \($0)" } ?? "Subir de nível")
        case "trade": parts.append("Troca")
        case "use-item": parts.append("Usar \(d.item?.name.pretty ?? "item")")
        case "shed": parts.append("Espaço livre na equipe")
        default: parts.append(d.trigger.name.pretty)
        }
        if d.trigger.name != "level-up", let level = d.minLevel { parts.append("nível \(level)") }
        if let h = d.minHappiness { parts.append("amizade \(h)+") }
        if let a = d.minAffection { parts.append("afeição \(a)+") }
        if let b = d.minBeauty { parts.append("beleza \(b)+") }
        if let t = d.timeOfDay, !t.isEmpty {
            parts.append(["day": "de dia", "night": "à noite", "dusk": "ao entardecer"][t] ?? t)
        }
        if let item = d.heldItem { parts.append("segurando \(item.name.pretty)") }
        if let move = d.knownMove { parts.append("sabendo \(move.name.pretty)") }
        if let type = d.knownMoveType { parts.append("com golpe \(PokeType.name(type.name))") }
        if let loc = d.location { parts.append("em \(loc.name.pretty)") }
        if let g = d.gender { parts.append(g == 1 ? "fêmea" : "macho") }
        if d.needsOverworldRain == true { parts.append("com chuva") }
        if let s = d.tradeSpecies { parts.append("por \(s.name.pretty)") }
        if d.turnUpsideDown == true { parts.append("console de cabeça para baixo") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Golpes

struct MovesSection: View {
    let pokemon: Pokemon

    @State private var versionGroup: String = ""

    private var versionGroups: [NamedResource] {
        let all = Set(pokemon.moves.flatMap { $0.versionGroupDetails.map(\.versionGroup) })
        return all.sorted { ($0.id ?? 0) > ($1.id ?? 0) }
    }

    private struct Learned: Hashable {
        let move: String
        let method: String
        let level: Int
    }

    private var learned: [Learned] {
        pokemon.moves.flatMap { m in
            m.versionGroupDetails
                .filter { $0.versionGroup.name == versionGroup }
                .map { Learned(move: m.move.name, method: $0.moveLearnMethod.name, level: $0.levelLearnedAt) }
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            if versionGroups.isEmpty {
                SectionCard(title: "Golpes") { Text("Nenhum golpe registrado.").foregroundStyle(.secondary) }
            } else {
                Picker("Jogo", selection: $versionGroup) {
                    ForEach(versionGroups, id: \.name) { Text($0.name.pretty).tag($0.name) }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)

                let methods = ["level-up", "machine", "egg", "tutor"]
                let others = Set(learned.map(\.method)).subtracting(methods).sorted()
                ForEach(methods + others, id: \.self) { method in
                    let list = learned.filter { $0.method == method }
                        .sorted { $0.level == $1.level ? $0.move < $1.move : $0.level < $1.level }
                    if !list.isEmpty {
                        SectionCard(title: Labels.learnMethod(method)) {
                            ForEach(list, id: \.self) { item in
                                NavigationLink(value: Route.move(item.move)) {
                                    HStack {
                                        if method == "level-up" {
                                            Text(item.level == 0 ? "Evo" : "Nv. \(item.level)")
                                                .font(.caption.monospacedDigit())
                                                .foregroundStyle(.secondary)
                                                .frame(width: 44, alignment: .leading)
                                        }
                                        Text(item.move.pretty)
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            if versionGroup.isEmpty || !versionGroups.contains(where: { $0.name == versionGroup }) {
                versionGroup = versionGroups.first?.name ?? ""
            }
        }
    }
}

// MARK: - Locais

struct LocationsSection: View {
    let pokemonId: Int

    @State private var encounters: [LocationAreaEncounter]?
    @State private var failed = false

    private struct Row: Hashable {
        let area: String
        let method: String
        let levels: String
        let chance: Int
    }

    /// Agrupa por jogo -> local
    private var byVersion: [(version: String, rows: [Row])] {
        guard let encounters else { return [] }
        var dict: [String: [Row]] = [:]
        for enc in encounters {
            for v in enc.versionDetails {
                let methods = Set(v.encounterDetails.map(\.method.name))
                for method in methods {
                    let details = v.encounterDetails.filter { $0.method.name == method }
                    let minL = details.map(\.minLevel).min() ?? 0
                    let maxL = details.map(\.maxLevel).max() ?? 0
                    let chance = min(details.reduce(0) { $0 + $1.chance }, 100)
                    dict[v.version.name, default: []].append(
                        Row(
                            area: enc.locationArea.name.replacingOccurrences(of: "-area", with: "").pretty,
                            method: method,
                            levels: minL == maxL ? "Nv. \(minL)" : "Nv. \(minL)–\(maxL)",
                            chance: chance
                        )
                    )
                }
            }
        }
        return dict.keys.sorted().map { key in
            (version: key, rows: (dict[key] ?? []).sorted { a, b in a.area < b.area })
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            if let encounters {
                if encounters.isEmpty {
                    SectionCard(title: "Locais") {
                        Text("Não aparece na natureza. Pode ser obtido por evolução, ovo, troca ou evento.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(byVersion, id: \.version) { group in
                        SectionCard(title: "Pokémon \(group.version.pretty)") {
                            ForEach(group.rows, id: \.self) { row in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.area).font(.subheadline.bold())
                                    Text("\(Labels.encounterMethod(row.method)) · \(row.levels) · \(row.chance)%")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            } else if failed {
                SectionCard(title: "Locais") {
                    Text("Não foi possível carregar os locais.").foregroundStyle(.secondary)
                }
            } else {
                LoadingView()
            }
        }
        .task(id: pokemonId) {
            encounters = nil
            failed = false
            do { encounters = try await API.shared.encounters(pokemonId) } catch { failed = true }
        }
    }
}
