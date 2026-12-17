import SwiftUI

enum DetailTab: String, CaseIterable, Identifiable {
    case info = "Informações"
    case moves = "Movimentos"
    case gallery = "Galeria"
    case teams = "Equipes"
    var id: String { rawValue }
}

struct GalleryImage: Identifiable, Hashable {
    let title: String
    let url: URL?
    var pixelated = false
    var id: String { title + (url?.absoluteString ?? "") }
}

struct PokemonDetailView: View {
    @EnvironmentObject private var store: DexStore
    @State private var pokemonId: Int
    @State private var species: Species?
    @State private var pokemon: Pokemon?
    @State private var errorMessage: String?
    @State private var reloadToken = 0
    @State private var tab: DetailTab = .info
    @State private var showShiny = false
    @State private var fullscreen: GalleryImage?
    @State private var forward = true
    @Namespace private var tabNamespace

    init(pokemonId: Int) {
        _pokemonId = State(initialValue: pokemonId)
    }

    private var entry: DexEntry? { store.entry(pokemonId) }
    private var types: [String] {
        if let pokemon { return pokemon.types.sorted { $0.slot < $1.slot }.map(\.type.name) }
        return store.types(pokemonId)
    }
    private var main: Color { types.first.map(PokeType.color) ?? .gray }
    private var numberText: String {
        Labels.number(entry.map { store.number(for: $0) } ?? pokemonId)
    }
    private var displayName: String {
        entry?.displayName ?? species?.names.localized(fallback: species?.name.pretty ?? "") ?? ""
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(spacing: 14) {
                    header
                    actions
                    tabBar
                    Group {
                        if let pokemon, let species, pokemon.id == pokemonId {
                            switch tab {
                            case .info: InfoTab(pokemon: pokemon, species: species, color: main)
                            case .moves: MovesTab(pokemon: pokemon)
                            case .gallery: GalleryTab(pokemonId: pokemonId) { fullscreen = $0 }
                            case .teams: TeamsTab(pokemonId: pokemonId)
                            }
                        } else if let errorMessage {
                            ErrorView(message: errorMessage) { reloadToken += 1 }
                        } else {
                            LoadingView()
                        }
                    }
                    .id("\(pokemonId)-\(tab.rawValue)-\(pokemon?.id == pokemonId)")
                    .transition(.opacity.combined(with: .offset(y: 24)))
                    .padding(.horizontal)
                }
                .padding(.bottom, 110)
            }
            .background(
                ZStack {
                    Color(.systemBackground)
                    main.opacity(0.18)
                }
                .ignoresSafeArea()
            )

            BottomNav(pokemonId: pokemonId) { newId, isForward in
                go(to: newId, forward: isForward)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { GameChips() } }
        .task(id: "\(pokemonId)-\(reloadToken)") { await load() }
        .fullScreenCover(item: $fullscreen) { image in
            ImageViewer(image: image, title: "\(numberText) \(displayName)", color: main)
        }
    }

    /// Troca para outro Pokémon com animação deslizando na direção certa
    private func go(to newId: Int, forward isForward: Bool) {
        forward = isForward
        withAnimation(.spring(duration: 0.4, bounce: 0.2)) { pokemonId = newId }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { v in
                guard abs(v.translation.width) > abs(v.translation.height), abs(v.translation.width) > 60 else { return }
                let n = store.neighbors(of: pokemonId)
                if v.translation.width < 0, let next = n.next {
                    go(to: next.id, forward: true)
                } else if v.translation.width > 0, let prev = n.prev {
                    go(to: prev.id, forward: false)
                }
            }
    }

    private func load() async {
        errorMessage = nil
        do {
            let speciesId = entry?.speciesId ?? pokemonId
            if species?.id != speciesId {
                let s = try await API.shared.species(speciesId)
                withAnimation(.easeOut(duration: 0.25)) { species = s }
            }
            if pokemon?.id != pokemonId {
                let p = try await API.shared.pokemon(pokemonId)
                withAnimation(.easeOut(duration: 0.3)) { pokemon = p }
            }
        } catch {
            errorMessage = "Não foi possível carregar este Pokémon."
        }
    }

    // MARK: Cabeçalho

    private var header: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .top) {
                Circle()
                    .fill(main.opacity(0.28))
                    .frame(width: 430, height: 430)
                    .offset(y: -170)
                RemoteImage(url: Sprites.artwork(pokemonId, shiny: showShiny))
                    .frame(width: 240, height: 240)
                    .padding(.top, 6)
                    .id("\(pokemonId)-\(showShiny)")
                    .transition(.asymmetric(
                        insertion: .move(edge: forward ? .trailing : .leading)
                            .combined(with: .opacity)
                            .combined(with: .scale(scale: 0.7)),
                        removal: .move(edge: forward ? .leading : .trailing)
                            .combined(with: .opacity)
                    ))
                    .onTapGesture {
                        fullscreen = GalleryImage(title: "Arte oficial", url: Sprites.artwork(pokemonId, shiny: showShiny))
                    }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 260, alignment: .top)
            .clipped()
            .contentShape(Rectangle())
            .gesture(swipe)

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(numberText)
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text(displayName)
                    .font(.title.weight(.semibold))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)
            .id("name-\(pokemonId)")
            .transition(.opacity.combined(with: .offset(x: forward ? 40 : -40)))

            HStack(spacing: 6) {
                if let species, let genus = Lang.pick(species.genera, language: \.language.name, value: \.genus) {
                    TranslatedText(genus)
                }
                if let entry, !entry.isDefault {
                    Text("•")
                    Text(entry.name.hasSuffix("-gmax") ? "Forma Gigantamax" : "Forma alternativa")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    private var actions: some View {
        HStack(spacing: 26) {
            actionButton(store.caught.contains(pokemonId) ? "checkmark.circle.fill" : "checkmark.circle",
                         active: store.caught.contains(pokemonId), color: .green) {
                store.toggle(\.caught, pokemonId)
            }
            actionButton("sparkles", active: showShiny, color: .orange) {
                withAnimation(.spring(duration: 0.35)) { showShiny.toggle() }
            }
            actionButton(store.favorites.contains(pokemonId) ? "heart.fill" : "heart",
                         active: store.favorites.contains(pokemonId), color: .pink) {
                store.toggle(\.favorites, pokemonId)
            }
            actionButton(store.shinyCaught.contains(pokemonId) ? "star.fill" : "star",
                         active: store.shinyCaught.contains(pokemonId), color: .yellow) {
                store.toggle(\.shinyCaught, pokemonId)
            }
        }
        .padding(.vertical, 4)
    }

    private func actionButton(_ icon: String, active: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(active ? color : Color.secondary)
                .symbolEffect(.bounce, value: active)
                .scaleEffect(active ? 1.1 : 1)
                .animation(.spring(duration: 0.3, bounce: 0.5), value: active)
                .frame(width: 36, height: 36)
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(DetailTab.allCases) { t in
                Button {
                    withAnimation(.spring(duration: 0.35, bounce: 0.25)) { tab = t }
                } label: {
                    VStack(spacing: 6) {
                        Text(t.rawValue)
                            .font(.subheadline)
                            .foregroundStyle(tab == t ? Color.primary : Color.secondary)
                        ZStack {
                            if tab == t {
                                Capsule()
                                    .fill(main)
                                    .matchedGeometryEffect(id: "underline", in: tabNamespace)
                            }
                        }
                        .frame(width: 50, height: 3)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal)
    }
}

// MARK: - Barra inferior (anterior / início / próximo)

struct BottomNav: View {
    @EnvironmentObject private var store: DexStore
    let pokemonId: Int
    let go: (Int, Bool) -> Void

    var body: some View {
        let n = store.neighbors(of: pokemonId)
        HStack(spacing: 10) {
            side(n.prev, leading: true)
            Button { store.goHome() } label: {
                Image(systemName: "house.fill")
                    .font(.title3)
                    .frame(width: 52, height: 52)
                    .background(.regularMaterial, in: Circle())
            }
            .tint(.primary)
            side(n.next, leading: false)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private func side(_ entry: DexEntry?, leading: Bool) -> some View {
        if let entry {
            let color = store.types(entry.id).first.map(PokeType.color) ?? .gray
            Button { go(entry.id, !leading) } label: {
                HStack(spacing: 6) {
                    if leading { Image(systemName: "chevron.left").font(.caption.bold()) }
                    if !leading {
                        RemoteImage(url: Sprites.artwork(entry.id)).frame(width: 40, height: 40)
                    }
                    VStack(spacing: 0) {
                        Text(Labels.number(store.number(for: entry))).font(.system(size: 10).monospacedDigit())
                        Text(entry.displayName).font(.system(size: 11, weight: .semibold)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    if leading {
                        RemoteImage(url: Sprites.artwork(entry.id)).frame(width: 40, height: 40)
                    }
                    if !leading { Image(systemName: "chevron.right").font(.caption.bold()) }
                }
                .padding(.horizontal, 10)
                .frame(height: 52)
                .frame(maxWidth: .infinity)
                .background(color.opacity(0.35), in: Capsule())
                .background(.regularMaterial, in: Capsule())
            }
            .tint(.primary)
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: 52)
        }
    }
}

// MARK: - Aba Informações

struct InfoTab: View {
    let pokemon: Pokemon
    let species: Species
    let color: Color

    @EnvironmentObject private var store: DexStore
    @State private var showAllEntries = false

    private var types: [String] { pokemon.types.sorted { $0.slot < $1.slot }.map(\.type.name) }

    /// Entradas da Pokédex para as versões do jogo selecionado (ou as mais recentes)
    private var entries: [(version: String, color: Color, text: String)] {
        let flavors = species.flavorTextEntries.filter { Lang.preferred.contains($0.language.name.lowercased()) }
        var result: [(String, Color, String)] = []
        if !store.game.isNational {
            for v in store.game.versions {
                if let f = flavors.last(where: { $0.version?.name == v.id }) {
                    result.append(("Pokémon \(v.name)", v.color, f.flavorText.cleanedFlavor))
                }
            }
        }
        if result.isEmpty {
            for f in flavors.suffix(2) {
                result.append(("Pokémon \(f.version?.name.pretty ?? "")", color, f.flavorText.cleanedFlavor))
            }
        }
        return result.map { (version: $0.0, color: $0.1, text: $0.2) }
    }

    private var weightText: String {
        let kg = Double(pokemon.weight) / 10
        return String(format: "%.1f lbs (%.1f kg)", kg * 2.20462, kg).replacingOccurrences(of: ".", with: ",")
    }

    private var heightText: String {
        let m = Double(pokemon.height) / 10
        let totalInches = Int((m * 39.3701).rounded())
        return String(format: "%d'%02d\" (%.1f m)", totalInches / 12, totalInches % 12, m)
            .replacingOccurrences(of: ".", with: ",")
    }

    var body: some View {
        VStack(spacing: 14) {
            SectionCard {
                HStack(spacing: 8) {
                    ForEach(types, id: \.self) { t in
                        NavigationLink(value: Route.type(t)) { TypeBar(type: t) }
                    }
                }
                Label("Tipo", systemImage: "tag").font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)

                if !entries.isEmpty {
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.offset) { i, e in
                            if i > 0 { Divider() }
                            VStack(spacing: 6) {
                                Text(e.version).font(.caption).foregroundStyle(e.color)
                                TranslatedText(e.text).font(.caption).multilineTextAlignment(.center)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.systemGray5)))
                }

                Button { showAllEntries = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "book")
                        Text("Registros na Pokédex")
                        Image(systemName: "chevron.up.chevron.down")
                        Text("Menu")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                }

                HStack(spacing: 10) {
                    ValuePill(value: weightText, caption: "Peso", icon: "scalemass")
                    ValuePill(value: heightText, caption: "Altura", icon: "ruler")
                }
            }

            SectionCard(title: "Habilidades") {
                ForEach(pokemon.abilities.sorted { $0.slot < $1.slot }, id: \.ability.name) { a in
                    NavigationLink(value: Route.ability(a.ability.name)) {
                        HStack {
                            Spacer()
                            Text(a.ability.name.pretty).font(.subheadline)
                            Spacer()
                            Image(systemName: "info.circle")
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(color.opacity(0.3), in: Capsule())
                    }
                    .tint(.primary)
                    if a.isHidden {
                        Text("Habilidade Oculta").font(.caption).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }

            StatsCard(pokemon: pokemon, color: color)

            SectionCard(title: "Eficácia de tipos") {
                WeaknessGrid(types: types)
            }

            EvolutionSection(chainURL: species.evolutionChain?.url)

            LocationsSection(pokemonId: pokemon.id)

            SectionCard(title: "Reprodução e treino") {
                InfoRow(label: "Gênero", value: genderText)
                InfoRow(label: "Grupos de ovo", value: species.eggGroups.map(\.name.pretty).joined(separator: ", "))
                if let hatch = species.hatchCounter {
                    InfoRow(label: "Passos para chocar", value: "\(hatch * 255)")
                }
                InfoRow(label: "Taxa de captura", value: "\(species.captureRate)")
                if let happiness = species.baseHappiness {
                    InfoRow(label: "Amizade base", value: "\(happiness)")
                }
                if let exp = pokemon.baseExperience {
                    InfoRow(label: "Experiência base", value: "\(exp)")
                }
                let evs = pokemon.stats.filter { $0.effort > 0 }
                if !evs.isEmpty {
                    InfoRow(label: "EVs", value: evs.map { "\($0.effort) \(Labels.stat($0.stat.name))" }.joined(separator: ", "))
                }
                if let habitat = species.habitat {
                    InfoRow(label: "Habitat", value: habitat.name.pretty)
                }
                if species.isLegendary { InfoRow(label: "Categoria", value: "Lendário") }
                if species.isMythical { InfoRow(label: "Categoria", value: "Mítico") }
                if species.isBaby { InfoRow(label: "Categoria", value: "Bebê") }
            }
        }
        .sheet(isPresented: $showAllEntries) {
            NavigationStack {
                List {
                    let flavors = species.flavorTextEntries.filter { Lang.preferred.contains($0.language.name.lowercased()) }
                    ForEach(Array(flavors.enumerated()), id: \.offset) { _, f in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Pokémon \(f.version?.name.pretty ?? "")").font(.caption.bold()).foregroundStyle(color)
                            TranslatedText(f.flavorText.cleanedFlavor).font(.subheadline)
                        }
                    }
                }
                .navigationTitle("Registros na Pokédex")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var genderText: String {
        if species.genderRate < 0 { return "Sem gênero" }
        let female = Double(species.genderRate) / 8 * 100
        return String(format: "♂ %.1f%% · ♀ %.1f%%", 100 - female, female)
    }
}

struct StatsCard: View {
    let pokemon: Pokemon
    let color: Color

    var body: some View {
        SectionCard(title: "Status base") {
            HStack {
                Spacer()
                Text("Mín").frame(width: 40)
                Text("Máx").frame(width: 40)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)

            ForEach(pokemon.stats, id: \.stat.name) { s in
                HStack(spacing: 8) {
                    Text(Labels.stat(s.stat.name))
                        .font(.caption)
                        .frame(width: 74, alignment: .leading)
                    Text("\(s.baseStat)")
                        .font(.subheadline.monospacedDigit().bold())
                        .frame(width: 32, alignment: .trailing)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.secondary.opacity(0.15))
                            Capsule().fill(barColor(s.baseStat))
                                .frame(width: geo.size.width * min(Double(s.baseStat) / 200, 1))
                        }
                    }
                    .frame(height: 8)
                    let range = statRange(s)
                    Text("\(range.0)").frame(width: 40)
                    Text("\(range.1)").frame(width: 40)
                }
                .font(.caption.monospacedDigit())
            }
            Divider()
            HStack {
                Text("Total").font(.subheadline.bold())
                Spacer()
                Text("\(pokemon.stats.reduce(0) { $0 + $1.baseStat })").font(.subheadline.monospacedDigit().bold())
            }
            Text("Mín/Máx no nível 100 (0 IV/EV com natureza negativa até 31 IV/252 EV com natureza positiva)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func statRange(_ s: StatEntry) -> (Int, Int) {
        let b = s.baseStat
        if s.stat.name == "hp" {
            if pokemon.name == "shedinja" { return (1, 1) }
            return (2 * b + 110, 2 * b + 204)
        }
        return (Int(Double(2 * b + 5) * 0.9), Int(Double(2 * b + 99) * 1.1))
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

struct WeaknessGrid: View {
    let types: [String]

    var body: some View {
        let profile = PokeType.defensiveProfile(types)
        let groups: [(String, Double)] = [("4×", 4), ("2×", 2), ("½×", 0.5), ("¼×", 0.25), ("0×", 0)]
        VStack(alignment: .leading, spacing: 10) {
            ForEach(groups, id: \.0) { group in
                let list = profile.filter { $0.value == group.1 }.map(\.type)
                if !list.isEmpty {
                    HStack(alignment: .top) {
                        Text(group.0).font(.subheadline.bold()).frame(width: 30, alignment: .leading)
                        FlowLayout(spacing: 4) {
                            ForEach(list, id: \.self) { TypeBadge(type: $0, small: true) }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Evolução

struct EvolutionSection: View {
    let chainURL: String?

    @State private var chain: EvolutionChain?
    @State private var failed = false

    var body: some View {
        SectionCard(title: "Evolução") {
            if let chain {
                EvolutionChainView(chain: chain.chain)
            } else if failed || chainURL == nil {
                Text("Não foi possível carregar a evolução.").foregroundStyle(.secondary)
            } else {
                LoadingView()
            }
        }
        .task(id: chainURL) {
            guard let chainURL else { return }
            do { chain = try await API.shared.get(EvolutionChain.self, url: chainURL) } catch { failed = true }
        }
    }
}

struct EvolutionChainView: View {
    let chain: ChainLink

    private struct Step: Hashable {
        let from: NamedResource
        let to: NamedResource
        let conditions: String
    }

    private func steps(_ link: ChainLink) -> [Step] {
        link.evolvesTo.flatMap { next -> [Step] in
            let conditions = next.evolutionDetails.map(EvolutionText.describe).joined(separator: " ou ")
            return [Step(from: link.species, to: next.species, conditions: conditions)] + steps(next)
        }
    }

    var body: some View {
        let list = steps(chain)
        VStack(spacing: 8) {
            if list.isEmpty {
                card(chain.species)
                Text("Este Pokémon não evolui.").font(.caption).foregroundStyle(.secondary)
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
                }
            }
        }
    }

    private func card(_ species: NamedResource) -> some View {
        let id = species.id ?? 0
        return NavigationLink(value: Route.pokemon(id)) {
            VStack(spacing: 2) {
                RemoteImage(url: Sprites.artwork(id))
                    .frame(width: 64, height: 64)
                    .padding(6)
                    .background(Color(.systemGray6), in: Circle())
                Text(species.name.pretty).font(.caption).lineLimit(1)
            }
            .frame(width: 88)
        }
        .buttonStyle(.plain)
    }
}

enum EvolutionText {
    static func describe(_ d: EvolutionDetail) -> String {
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

// MARK: - Locais

struct LocationsSection: View {
    let pokemonId: Int
    @EnvironmentObject private var store: DexStore

    @State private var encounters: [LocationAreaEncounter]?
    @State private var failed = false

    private struct Row: Hashable {
        let area: String
        let method: String
        let levels: String
        let chance: Int
    }

    private var byVersion: [(version: String, rows: [Row])] {
        guard let encounters else { return [] }
        let allowed = Set(store.game.versions.map(\.id))
        var dict: [String: [Row]] = [:]
        for enc in encounters {
            for v in enc.versionDetails {
                if !store.game.isNational && !allowed.contains(v.version.name) { continue }
                for method in Set(v.encounterDetails.map(\.method.name)) {
                    let details = v.encounterDetails.filter { $0.method.name == method }
                    let minL = details.map(\.minLevel).min() ?? 0
                    let maxL = details.map(\.maxLevel).max() ?? 0
                    dict[v.version.name, default: []].append(
                        Row(
                            area: enc.locationArea.name.replacingOccurrences(of: "-area", with: "").pretty,
                            method: method,
                            levels: minL == maxL ? "Nv. \(minL)" : "Nv. \(minL)–\(maxL)",
                            chance: min(details.reduce(0) { $0 + $1.chance }, 100)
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
        SectionCard(title: "Localizações") {
            if let encounters {
                let groups = byVersion
                if groups.isEmpty {
                    Text(encounters.isEmpty
                         ? "Não aparece na natureza. Pode ser obtido por evolução, ovo, troca ou evento."
                         : "Não aparece na natureza em \(store.game.name).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(groups, id: \.version) { group in
                        Text("Pokémon \(group.version.pretty)").font(.subheadline.bold())
                        ForEach(group.rows, id: \.self) { row in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.area).font(.subheadline)
                                Text("\(Labels.encounterMethod(row.method)) · \(row.levels) · \(row.chance)%")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } else if failed {
                Text("Não foi possível carregar os locais.").foregroundStyle(.secondary)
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

// MARK: - Aba Movimentos

actor MoveCache {
    static let shared = MoveCache()
    private var cache: [String: Move] = [:]

    func get(_ name: String) async -> Move? {
        if let m = cache[name] { return m }
        guard let m = try? await API.shared.move(name) else { return nil }
        cache[name] = m
        return m
    }
}

struct MovesTab: View {
    let pokemon: Pokemon
    @EnvironmentObject private var store: DexStore

    @State private var method = "level-up"
    @State private var versionGroup = ""
    @State private var details: [String: Move] = [:]

    private var versionGroups: [NamedResource] {
        let all = Set(pokemon.moves.flatMap { $0.versionGroupDetails.map(\.versionGroup) })
        return all.sorted { ($0.id ?? 0) > ($1.id ?? 0) }
    }

    private struct Learned: Hashable {
        let move: String
        let level: Int
    }

    private func learned(_ method: String) -> [Learned] {
        var result: [Learned] = []
        for m in pokemon.moves {
            for d in m.versionGroupDetails where d.versionGroup.name == versionGroup && d.moveLearnMethod.name == method {
                result.append(Learned(move: m.move.name, level: d.levelLearnedAt))
            }
        }
        result.sort { (a: Learned, b: Learned) -> Bool in
            if a.level != b.level { return a.level < b.level }
            return a.move < b.move
        }
        return result
    }

    private var methods: [String] {
        var present = Set<String>()
        for m in pokemon.moves {
            for d in m.versionGroupDetails where d.versionGroup.name == versionGroup {
                present.insert(d.moveLearnMethod.name)
            }
        }
        let base = ["level-up", "machine", "egg", "tutor"]
        return base.filter { present.contains($0) } + present.subtracting(base).sorted()
    }

    /// Escolhe o jogo: o selecionado no app, senão o mais recente que tenha golpes por nível
    private func defaultVersionGroup() -> String {
        let groups = versionGroups
        if groups.contains(where: { $0.name == store.game.id }) { return store.game.id }
        for g in groups {
            let hasLevelUp = pokemon.moves.contains { m in
                m.versionGroupDetails.contains { $0.versionGroup.name == g.name && $0.moveLearnMethod.name == "level-up" }
            }
            if hasLevelUp { return g.name }
        }
        return groups.first?.name ?? ""
    }

    var body: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(methods, id: \.self) { m in
                        Button { method = m } label: {
                            Chip(active: method == m) { Text(Labels.learnMethod(m)) }
                        }
                        .tint(.primary)
                    }
                    Menu {
                        Picker("Jogo", selection: $versionGroup) {
                            ForEach(versionGroups, id: \.name) { Text($0.name.pretty).tag($0.name) }
                        }
                    } label: {
                        Chip {
                            HStack(spacing: 4) {
                                Image(systemName: "gamecontroller")
                                Text(versionGroup.pretty)
                                Image(systemName: "chevron.down").font(.caption2)
                            }
                        }
                    }
                    .tint(.primary)
                }
            }

            let list = learned(method)
            SectionCard {
                HStack {
                    Text(method == "level-up" ? "Nível" : "").frame(width: 40, alignment: .leading)
                    Text("Movimento").frame(maxWidth: .infinity)
                    Text("Poder").frame(width: 40)
                    Text("Prec.").frame(width: 40)
                    Text("PP").frame(width: 28)
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)

                if list.isEmpty {
                    Text("Nenhum movimento por este método neste jogo.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                ForEach(list, id: \.self) { item in
                    let move = details[item.move]
                    NavigationLink(value: Route.move(item.move)) {
                        VStack(spacing: 6) {
                            HStack {
                                Group {
                                    if method == "level-up" {
                                        Text(item.level == 0 ? "Evo" : "\(item.level)")
                                    } else {
                                        Text("")
                                    }
                                }
                                .frame(width: 40, alignment: .leading)
                                Text(move?.names.localized(fallback: item.move.pretty) ?? item.move.pretty)
                                    .frame(maxWidth: .infinity)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(move?.power.map(String.init) ?? "-").frame(width: 40)
                                Text(move?.accuracy.map { "\($0)%" } ?? "-").frame(width: 40)
                                Text(move?.pp.map(String.init) ?? "-").frame(width: 28)
                            }
                            .font(.subheadline)
                            if let move {
                                HStack(spacing: 8) {
                                    TypeBar(type: move.type.name, height: 26)
                                    CategoryBar(damageClass: move.damageClass?.name ?? "status", height: 26)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
            }
            .task(id: "\(versionGroup)-\(method)") { await loadDetails(list.map(\.move)) }
        }
        .onAppear {
            if versionGroup.isEmpty { versionGroup = defaultVersionGroup() }
            if !methods.contains(method) { method = methods.first ?? "level-up" }
        }
        .onChange(of: versionGroup) {
            if !methods.contains(method) { method = methods.first ?? "level-up" }
        }
    }

    private func loadDetails(_ names: [String]) async {
        let missing = names.filter { details[$0] == nil }
        await withTaskGroup(of: (String, Move?).self) { group in
            for name in missing {
                group.addTask { (name, await MoveCache.shared.get(name)) }
            }
            for await (name, move) in group {
                if let move { details[name] = move }
            }
        }
    }
}

// MARK: - Aba Galeria

struct GalleryTab: View {
    let pokemonId: Int
    let open: (GalleryImage) -> Void

    private var images: [GalleryImage] {
        let r = Sprites.root
        let id = pokemonId
        return [
            GalleryImage(title: "Arte oficial", url: Sprites.artwork(id)),
            GalleryImage(title: "Arte oficial brilhante", url: Sprites.artwork(id, shiny: true)),
            GalleryImage(title: "HOME", url: URL(string: "\(r)/other/home/\(id).png")),
            GalleryImage(title: "HOME brilhante", url: URL(string: "\(r)/other/home/shiny/\(id).png")),
            GalleryImage(title: "Sprite", url: URL(string: "\(r)/\(id).png"), pixelated: true),
            GalleryImage(title: "Sprite brilhante", url: URL(string: "\(r)/shiny/\(id).png"), pixelated: true),
            GalleryImage(title: "Costas", url: URL(string: "\(r)/back/\(id).png"), pixelated: true),
            GalleryImage(title: "Costas brilhante", url: URL(string: "\(r)/back/shiny/\(id).png"), pixelated: true),
        ]
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(images) { image in
                Button { open(image) } label: {
                    VStack(spacing: 6) {
                        RemoteImage(url: image.url, pixelated: image.pixelated)
                            .frame(height: 130)
                        Text(image.title).font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct ImageViewer: View {
    let image: GalleryImage
    let title: String
    let color: Color

    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            LinearGradient(colors: [color.opacity(0.35), Color(.systemBackground), color.opacity(0.35)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            RemoteImage(url: image.url, pixelated: image.pixelated)
                .padding()
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in scale = max(1, lastScale * value.magnification) }
                        .onEnded { _ in lastScale = scale }
                        .simultaneously(with: DragGesture()
                            .onChanged { value in
                                guard scale > 1 else { return }
                                offset = CGSize(width: lastOffset.width + value.translation.width,
                                                height: lastOffset.height + value.translation.height)
                            }
                            .onEnded { _ in lastOffset = offset })
                )
                .onTapGesture(count: 2) {
                    withAnimation {
                        if scale > 1 {
                            scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero
                        } else {
                            scale = 2.5; lastScale = 2.5
                        }
                    }
                }

            VStack {
                HStack {
                    Spacer()
                    Text(title)
                        .font(.subheadline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                    Spacer()
                }
                .overlay(alignment: .trailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.title3).padding()
                    }
                    .tint(.primary)
                }
                Spacer()
                Text("Toque duas vezes ou faça pinça para dar zoom.\n\(image.title)")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding()
        }
    }
}

// MARK: - Aba Equipes

struct TeamsTab: View {
    let pokemonId: Int
    @EnvironmentObject private var store: DexStore

    var body: some View {
        SectionCard(title: "Adicionar a uma equipe") {
            if store.teams.isEmpty {
                Text("Você ainda não tem equipes.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(store.teams) { team in
                let inTeam = team.members.contains(pokemonId)
                Button { store.toggleMember(pokemonId, team: team.id) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(team.name).font(.subheadline.bold())
                            HStack(spacing: 2) {
                                ForEach(team.members, id: \.self) { id in
                                    RemoteImage(url: Sprites.icon(id), pixelated: true).frame(width: 30, height: 30)
                                }
                                if team.members.isEmpty {
                                    Text("Vazia").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer()
                        Image(systemName: inTeam ? "checkmark.circle.fill" : (team.members.count >= 6 ? "xmark.circle" : "plus.circle"))
                            .font(.title3)
                            .foregroundStyle(inTeam ? Color.green : Color.secondary)
                    }
                }
                .buttonStyle(.plain)
                Divider()
            }
            Button {
                let team = store.newTeam()
                store.toggleMember(pokemonId, team: team.id)
            } label: {
                Label("Nova equipe com este Pokémon", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }
}
