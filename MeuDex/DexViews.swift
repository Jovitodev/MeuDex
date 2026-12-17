import SwiftUI

// MARK: - Dex de Brilhantes

enum ShinyFilter: String, CaseIterable, Identifiable {
    case all = "Todos"
    case owned = "Marcados"
    case missing = "Faltando"
    var id: String { rawValue }
}

struct ShinyDexView: View {
    @EnvironmentObject private var store: DexStore
    @State private var filter: ShinyFilter = .all
    @State private var showSearch = false
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        let base = store.items
        let done = base.filter { store.shinyCaught.contains($0.id) }.count
        let items: [ListItem] = {
            switch filter {
            case .all: return base
            case .owned: return base.filter { store.shinyCaught.contains($0.id) }
            case .missing: return base.filter { !store.shinyCaught.contains($0.id) }
            }
        }()

        VStack(spacing: 0) {
            FilterBar(showSearch: $showSearch)
            if showSearch { SearchField(text: $store.search, prompt: "Nome ou número") }

            Picker("Mostrar", selection: $filter.animation(.snappy)) {
                ForEach(ShinyFilter.allCases) { f in
                    Text(f == .owned ? "\(f.rawValue) (\(done))" : f.rawValue).tag(f)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            HStack(spacing: 10) {
                Image(systemName: "sparkles").foregroundStyle(.yellow)
                ProgressView(value: Double(done), total: Double(max(base.count, 1)))
                    .tint(.yellow)
                Text("\(base.isEmpty ? 0 : done * 100 / base.count)% · \(done)/\(base.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)

            if items.isEmpty {
                ContentUnavailableView(
                    filter == .owned ? "Nenhum brilhante marcado" : "Nada encontrado",
                    systemImage: "sparkles",
                    description: Text(filter == .owned
                                      ? "Toque no ✦ de um Pokémon para marcá-lo como brilhante capturado."
                                      : "Tente limpar os filtros.")
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(items) { item in
                            ShinyCell(item: item)
                                .scrollTransition { content, phase in
                                    content.opacity(phase.isIdentity ? 1 : 0.4).scaleEffect(phase.isIdentity ? 1 : 0.9)
                                }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 30)
                }
            }
        }
    }
}

struct SearchField: View {
    @Binding var text: String
    let prompt: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .focused($focused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
        }
        .padding(10)
        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
        .padding(.bottom, 8)
        .onAppear { focused = true }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct ShinyCell: View {
    let item: ListItem
    @EnvironmentObject private var store: DexStore

    var body: some View {
        let type = store.types(item.id).first
        let owned = store.shinyCaught.contains(item.id)
        VStack(spacing: 4) {
            RemoteImage(url: Sprites.artwork(item.id, shiny: true))
                .frame(width: 80, height: 80)
                .background(Circle().fill(.white.opacity(0.6)))
            Text(Labels.number(item.number)).font(.system(size: 10).monospacedDigit()).foregroundStyle(.secondary)
            Text(item.entry.displayName).font(.caption).lineLimit(2).multilineTextAlignment(.center)
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 150)
        .background(PokeType.pastel(type, amount: owned ? 0.5 : 0.2), in: RoundedRectangle(cornerRadius: 16))
        .overlay(alignment: .topTrailing) {
            Button { store.toggle(\.shinyCaught, item.id) } label: {
                Image(systemName: owned ? "sparkles" : "sparkle")
                    .foregroundStyle(owned ? Color.orange : Color.secondary)
                    .padding(8)
            }
        }
        .onTapGesture { store.path.append(Route.pokemon(item.id)) }
    }
}

// MARK: - Dex de Movimentos

struct MovesDexView: View {
    @EnvironmentObject private var store: DexStore
    @State private var moves: [NamedResource] = []
    @State private var search = ""
    @State private var failed = false
    @State private var typeFilter: String?
    @State private var classFilter: String?
    @State private var genFilter: Int?
    @State private var classes: [String: String] = [:]
    @State private var generations: [String: Int] = [:]

    private var filtered: [NamedResource] {
        let q = search.lowercased().replacingOccurrences(of: " ", with: "-")
        return moves.filter { m in
            if !q.isEmpty && !m.name.contains(q) { return false }
            if let typeFilter, store.moveTypes[m.name] != typeFilter { return false }
            if let classFilter, classes[m.name] != classFilter { return false }
            if let genFilter, generations[m.name] != genFilter { return false }
            return true
        }
    }

    /// Movimentos separados por tipo, na ordem da tabela de tipos
    private var grouped: [(type: String, moves: [NamedResource])] {
        var dict: [String: [NamedResource]] = [:]
        for m in filtered { dict[store.moveTypes[m.name] ?? "other", default: []].append(m) }
        return (PokeType.all + ["other"]).compactMap { t in
            guard let list = dict[t], !list.isEmpty else { return nil }
            return (type: t, moves: list)
        }
    }

    private var hasFilters: Bool { typeFilter != nil || classFilter != nil || genFilter != nil }

    var body: some View {
        VStack(spacing: 0) {
            filterBar
            if moves.isEmpty {
                if failed {
                    ErrorView(message: "Não foi possível carregar os movimentos.") { Task { await load() } }
                } else {
                    LoadingView()
                }
                Spacer()
            } else {
                let groups = grouped
                List {
                    if groups.isEmpty {
                        Text("Nenhum movimento com esses filtros.").foregroundStyle(.secondary)
                    }
                    ForEach(groups, id: \.type) { group in
                        Section {
                            ForEach(group.moves, id: \.name) { move in
                                NavigationLink(value: Route.move(move.name)) { MoveRow(name: move.name) }
                            }
                        } header: {
                            HStack {
                                if group.type == "other" {
                                    Text("Outros")
                                } else {
                                    TypePillLarge(type: group.type).frame(width: 140)
                                }
                                Spacer()
                                Text("\(group.moves.count)").font(.caption.monospacedDigit())
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .searchable(text: $search, prompt: "Buscar movimento (em inglês)")
        .task { await load() }
        .task { await loadIndexes() }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    typeFilter = nil; classFilter = nil; genFilter = nil
                } label: {
                    Chip(active: hasFilters) {
                        Image(systemName: hasFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
                    }
                }

                Menu {
                    Picker("Tipo", selection: $typeFilter) {
                        Text("Todos os tipos").tag(String?.none)
                        ForEach(PokeType.all, id: \.self) { t in
                            Label(PokeType.name(t), systemImage: PokeType.icon(t)).tag(String?.some(t))
                        }
                    }
                } label: {
                    Chip(active: typeFilter != nil) {
                        HStack(spacing: 4) {
                            Text(typeFilter.map(PokeType.name) ?? "Tipos")
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                }

                Menu {
                    Picker("Categoria", selection: $classFilter) {
                        Text("Todas as categorias").tag(String?.none)
                        ForEach(["physical", "special", "status"], id: \.self) { c in
                            Text(Labels.damageClass(c)).tag(String?.some(c))
                        }
                    }
                } label: {
                    Chip(active: classFilter != nil) {
                        HStack(spacing: 4) {
                            Text(classFilter.map(Labels.damageClass) ?? "Categoria")
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                }
                .disabled(classes.isEmpty)

                Menu {
                    Picker("Geração", selection: $genFilter) {
                        Text("Todas as gerações").tag(Int?.none)
                        ForEach(1...9, id: \.self) { g in Text("Geração \(g)").tag(Int?.some(g)) }
                    }
                } label: {
                    Chip(active: genFilter != nil) {
                        HStack(spacing: 4) {
                            Text(genFilter.map { "Geração \($0)" } ?? "Geração")
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                }
                .disabled(generations.isEmpty)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .tint(.primary)
    }

    private func load() async {
        guard moves.isEmpty else { return }
        failed = false
        do {
            moves = try await API.shared.get(PagedList.self, path: "move?limit=2000").results
                .filter { ($0.id ?? 0) < 10000 }
                .sorted { $0.name < $1.name }
        } catch {
            failed = true
        }
    }

    /// Categoria e geração de cada movimento (3 + 9 requisições, ficam em cache)
    private func loadIndexes() async {
        guard classes.isEmpty else { return }
        var classMap: [String: String] = [:]
        var genMap: [String: Int] = [:]
        await withTaskGroup(of: (String, Int, MovesHolder?).self) { group in
            for c in ["physical", "special", "status"] {
                group.addTask { (c, 0, try? await API.shared.get(MovesHolder.self, path: "move-damage-class/\(c)")) }
            }
            for g in 1...9 {
                group.addTask { ("", g, try? await API.shared.get(MovesHolder.self, path: "generation/\(g)")) }
            }
            for await (c, g, holder) in group {
                guard let holder else { continue }
                for m in holder.moves {
                    if g == 0 { classMap[m.name] = c } else { genMap[m.name] = g }
                }
            }
        }
        classes = classMap
        generations = genMap
    }
}

struct MoveRow: View {
    let name: String
    @State private var move: Move?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(move?.names.localized(fallback: name.pretty) ?? name.pretty).font(.subheadline.bold())
                Spacer()
                if let move {
                    Text("Poder \(move.power.map(String.init) ?? "-") · Prec. \(move.accuracy.map { "\($0)%" } ?? "-") · PP \(move.pp.map(String.init) ?? "-")")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            if let move {
                HStack(spacing: 8) {
                    TypeBar(type: move.type.name, height: 24)
                    CategoryBar(damageClass: move.damageClass?.name ?? "status", height: 24)
                }
            }
        }
        .task { if move == nil { move = await MoveCache.shared.get(name) } }
    }
}

struct MoveDetailView: View {
    let name: String
    @EnvironmentObject private var store: DexStore
    @State private var move: Move?
    @State private var failed = false

    var body: some View {
        List {
            if let move {
                Section {
                    HStack(spacing: 8) {
                        TypeBar(type: move.type.name)
                        CategoryBar(damageClass: move.damageClass?.name ?? "status")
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
                        TranslatedText(effect.replacingOccurrences(of: "$effect_chance", with: "\(move.effectChance ?? 0)"))
                    }
                }
                if let flavor = Lang.pick(move.flavorTextEntries, language: \.language.name, value: \.flavorText) {
                    Section("Descrição no jogo") { TranslatedText(flavor.cleanedFlavor) }
                }
                let learners = move.learnedByPokemon.compactMap { $0.id }.compactMap { store.entry($0) }
                if !learners.isEmpty {
                    Section("Pokémon que aprendem (\(learners.count))") {
                        ForEach(learners) { e in
                            NavigationLink(value: Route.pokemon(e.id)) { SmallPokemonRow(entry: e) }
                        }
                    }
                }
            } else if failed {
                Text("Não foi possível carregar este movimento.").foregroundStyle(.secondary)
            } else {
                LoadingView()
            }
        }
        .navigationTitle(move?.names.localized(fallback: name.pretty) ?? name.pretty)
        .task {
            guard move == nil else { return }
            move = await MoveCache.shared.get(name)
            failed = move == nil
        }
    }
}

struct SmallPokemonRow: View {
    let entry: DexEntry
    var note: String? = nil
    @EnvironmentObject private var store: DexStore

    var body: some View {
        HStack(spacing: 10) {
            RemoteImage(url: Sprites.artwork(entry.id))
                .frame(width: 44, height: 44)
                .background(PokeType.pastel(store.types(entry.id).first), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(Labels.number(store.number(for: entry))).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Text(entry.displayName).font(.subheadline)
                }
                HStack(spacing: 4) {
                    ForEach(store.types(entry.id), id: \.self) { TypeBadge(type: $0, small: true) }
                    if let note { Text(note).font(.caption2).foregroundStyle(.secondary) }
                }
            }
        }
    }
}

// MARK: - Dex de Habilidades

struct AbilitiesDexView: View {
    @State private var abilities: [NamedResource] = []
    @State private var search = ""
    @State private var failed = false

    private var filtered: [NamedResource] {
        let q = search.lowercased().replacingOccurrences(of: " ", with: "-")
        return q.isEmpty ? abilities : abilities.filter { $0.name.contains(q) }
    }

    var body: some View {
        Group {
            if abilities.isEmpty {
                if failed {
                    ErrorView(message: "Não foi possível carregar as habilidades.") { Task { await load() } }
                } else {
                    LoadingView()
                }
            } else {
                List(filtered, id: \.name) { a in
                    NavigationLink(value: Route.ability(a.name)) { AbilityRow(name: a.name) }
                }
                .listStyle(.plain)
            }
        }
        .searchable(text: $search, prompt: "Buscar habilidade (em inglês)")
        .task { await load() }
    }

    private func load() async {
        guard abilities.isEmpty else { return }
        failed = false
        do {
            abilities = try await API.shared.get(PagedList.self, path: "ability?limit=1000").results
                .filter { ($0.id ?? 0) < 10000 }
                .sorted { $0.name < $1.name }
        } catch {
            failed = true
        }
    }
}

struct AbilityRow: View {
    let name: String
    @State private var ability: Ability?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(ability?.names.localized(fallback: name.pretty) ?? name.pretty).font(.subheadline.bold())
            if let ability, let short = Lang.pick(ability.effectEntries, language: \.language.name, value: \.shortEffect) {
                TranslatedText(short).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .task {
            if ability == nil { ability = try? await API.shared.ability(name) }
        }
    }
}

struct AbilityDetailView: View {
    let name: String
    @EnvironmentObject private var store: DexStore
    @State private var ability: Ability?
    @State private var failed = false

    var body: some View {
        List {
            if let ability {
                if let effect = Lang.pick(ability.effectEntries, language: \.language.name, value: \.effect) {
                    Section("Efeito") { TranslatedText(effect.cleanedFlavor) }
                }
                if let flavor = Lang.pick(ability.flavorTextEntries, language: \.language.name, value: \.flavorText) {
                    Section("Descrição no jogo") { TranslatedText(flavor.cleanedFlavor) }
                }
                Section("Pokémon com esta habilidade") {
                    ForEach(ability.pokemon, id: \.pokemon.name) { p in
                        if let id = p.pokemon.id, let e = store.entry(id) {
                            NavigationLink(value: Route.pokemon(id)) {
                                SmallPokemonRow(entry: e, note: p.isHidden ? "Oculta" : nil)
                            }
                        }
                    }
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

// MARK: - Dex de Itens

enum ItemLabels {
    static let pocketOrder = ["pokeballs", "medicine", "battle", "berries", "machines", "misc", "key", "mail"]

    static func pocket(_ name: String) -> String {
        [
            "misc": "Itens", "medicine": "Remédios", "pokeballs": "Poké Bolas", "machines": "Máquinas",
            "berries": "Frutas", "mail": "Cartas", "battle": "Batalha", "key": "Itens-chave",
        ][name] ?? name.pretty
    }

    static func pocketIcon(_ name: String) -> String {
        [
            "misc": "bag.fill", "medicine": "cross.case.fill", "pokeballs": "circle.circle.fill",
            "machines": "opticaldisc.fill", "berries": "leaf.fill", "mail": "envelope.fill",
            "battle": "bolt.shield.fill", "key": "key.fill",
        ][name] ?? "shippingbox.fill"
    }

    static func pocketColor(_ name: String?) -> Color {
        switch name {
        case "misc": .brown
        case "medicine": .pink
        case "pokeballs": .red
        case "machines": .indigo
        case "berries": .green
        case "mail": .cyan
        case "battle": .orange
        case "key": .yellow
        default: .gray
        }
    }

    static func category(_ name: String) -> String {
        [
            "standard-balls": "Bolas padrão", "special-balls": "Bolas especiais", "apricorn-balls": "Bolas de Apricorn",
            "healing": "Cura", "status-cures": "Cura de status", "revival": "Reviver", "pp-recovery": "Recuperar PP",
            "vitamins": "Vitaminas", "stat-boosts": "Aumento de status", "evolution": "Evolução",
            "held-items": "Itens de segurar", "choice": "Itens de escolha", "type-enhancement": "Reforço de tipo",
            "plates": "Placas", "mega-stones": "Mega Pedras", "z-crystals": "Cristais Z", "tera-shard": "Fragmentos Tera",
            "all-machines": "Todas as máquinas", "medicine": "Remédios", "collectibles": "Colecionáveis",
            "loot": "Para vender", "mulch": "Adubo", "flutes": "Flautas", "gameplay": "Jogabilidade",
            "plot-advancement": "Enredo", "event-items": "Eventos", "training": "Treino",
            "bad-held-items": "Itens prejudiciais", "jewels": "Joias", "species-specific": "Específicos de espécie",
            "scarves": "Lenços", "effort-drop": "Reduzir EVs", "in-a-pinch": "Em apuros", "picky-healing": "Cura (sabor)",
            "type-protection": "Proteção de tipo", "other": "Outros", "spelunking": "Exploração",
            "dex-completion": "Completar a Dex", "all-mail": "Cartas", "effort-training": "Treino de EVs",
            "memories": "Memórias", "data-cards": "Cartões de dados", "unused": "Não usados",
            "baking-only": "Só para culinária", "apricorn-box": "Caixa de Apricorn", "miracle-shooter": "Miracle Shooter",
            "sandwich-ingredients": "Ingredientes de sanduíche", "picnic": "Piquenique", "tm-materials": "Materiais de MT",
        ][name] ?? name.pretty
    }
}

struct ItemsDexView: View {
    @AppStorage("hideItemTips") private var hideTips = false
    @State private var pockets: [ItemPocket] = []
    @State private var pocket: String?
    @State private var category: String?
    @State private var items: [NamedResource] = []
    @State private var search = ""
    @State private var failed = false

    private var pocketOfCategory: [String: String] {
        var map: [String: String] = [:]
        for p in pockets { for c in p.categories { map[c.name] = p.name } }
        return map
    }

    private var currentCategories: [NamedResource] {
        guard let pocket, let p = pockets.first(where: { $0.name == pocket }) else { return [] }
        return p.categories.sorted { ItemLabels.category($0.name) < ItemLabels.category($1.name) }
    }

    private var filtered: [NamedResource] {
        let q = search.lowercased().replacingOccurrences(of: " ", with: "-")
        return q.isEmpty ? items : items.filter { $0.name.contains(q) }
    }

    var body: some View {
        let pocketMap = pocketOfCategory
        ScrollView {
            VStack(spacing: 12) {
                // Bolsos (como na mochila do jogo)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        pocketButton(nil)
                        ForEach(pockets, id: \.name) { p in pocketButton(p.name) }
                    }
                    .padding(.horizontal)
                }

                // Categorias do bolso escolhido
                if !currentCategories.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            categoryChip(nil, label: "Todas")
                            ForEach(currentCategories, id: \.name) { c in
                                categoryChip(c.name, label: ItemLabels.category(c.name))
                            }
                        }
                        .padding(.horizontal)
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                if !hideTips {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Dicas", systemImage: "lightbulb.fill").font(.subheadline.bold())
                        Text("• Escolha um bolso da mochila e depois uma categoria.\n• Busque pelo nome em inglês no campo de busca.\n• Toque em um item para ver todos os detalhes.")
                            .font(.caption)
                        HStack {
                            Spacer()
                            Button("Entendi") { withAnimation { hideTips = true } }.font(.caption.bold())
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                }

                if items.isEmpty {
                    if failed {
                        ErrorView(message: "Não foi possível carregar os itens.") { Task { await loadItems() } }
                    } else {
                        LoadingView()
                    }
                } else {
                    HStack {
                        Text("\(filtered.count) itens").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal)
                    LazyVStack(spacing: 10) {
                        ForEach(filtered, id: \.name) { item in
                            NavigationLink(value: Route.item(item.name)) { ItemCard(name: item.name, pocketOf: pocketMap) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical, 8)
            .padding(.bottom, 30)
        }
        .searchable(text: $search, prompt: "Buscar item (em inglês)")
        .task {
            if pockets.isEmpty { await loadPockets() }
        }
        .task(id: "\(pocket ?? "")/\(category ?? "")") { await loadItems() }
    }

    private func pocketButton(_ name: String?) -> some View {
        let selected = pocket == name
        let color = ItemLabels.pocketColor(name)
        return Button {
            withAnimation(.snappy) {
                pocket = name
                category = nil
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: name.map(ItemLabels.pocketIcon) ?? "square.grid.2x2.fill")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.white : color)
                    .frame(width: 48, height: 48)
                    .background(selected ? color : color.opacity(0.15), in: Circle())
                Text(name.map(ItemLabels.pocket) ?? "Todos")
                    .font(.caption2)
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .lineLimit(1)
            }
            .frame(width: 72)
        }
        .buttonStyle(.plain)
    }

    private func categoryChip(_ name: String?, label: String) -> some View {
        Button {
            withAnimation(.snappy) { category = name }
        } label: {
            Chip(active: category == name) { Text(label) }
        }
        .tint(.primary)
    }

    private func loadPockets() async {
        let list = (try? await API.shared.get(PagedList.self, path: "item-pocket?limit=50").results) ?? []
        var result: [ItemPocket] = []
        await withTaskGroup(of: ItemPocket?.self) { group in
            for p in list {
                group.addTask { try? await API.shared.get(ItemPocket.self, path: "item-pocket/\(p.name)") }
            }
            for await p in group { if let p { result.append(p) } }
        }
        let order = ItemLabels.pocketOrder
        pockets = result.sorted { (order.firstIndex(of: $0.name) ?? 99) < (order.firstIndex(of: $1.name) ?? 99) }
    }

    private func loadItems() async {
        failed = false
        items = []
        do {
            if let category {
                items = try await API.shared.get(ItemCategory.self, path: "item-category/\(category)").items
            } else if let pocket {
                let cats = pockets.first { $0.name == pocket }?.categories ?? []
                var all: [NamedResource] = []
                await withTaskGroup(of: [NamedResource].self) { group in
                    for c in cats {
                        group.addTask {
                            (try? await API.shared.get(ItemCategory.self, path: "item-category/\(c.name)").items) ?? []
                        }
                    }
                    for await list in group { all += list }
                }
                items = all.sorted { $0.name < $1.name }
                if items.isEmpty { failed = true }
            } else {
                items = try await API.shared.get(PagedList.self, path: "item?limit=3000").results
                    .filter { ($0.id ?? 0) < 10000 }
            }
        } catch {
            failed = true
        }
    }
}

enum ItemSprites {
    static func url(_ name: String) -> URL? {
        URL(string: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/\(name).png")
    }
}

struct ItemCard: View {
    let name: String
    var pocketOf: [String: String] = [:]
    @State private var item: Item?

    var body: some View {
        let pocket = item.flatMap { pocketOf[$0.category.name] }
        let color = ItemLabels.pocketColor(pocket)
        HStack(alignment: .center, spacing: 12) {
            RemoteImage(url: ItemSprites.url(name), pixelated: true)
                .frame(width: 44, height: 44)
                .padding(6)
                .background(color.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 5) {
                Text(item?.names.localized(fallback: name.pretty) ?? name.pretty).font(.headline)
                if let item {
                    HStack(spacing: 4) {
                        Image(systemName: pocket.map(ItemLabels.pocketIcon) ?? "tag.fill")
                        Text(ItemLabels.category(item.category.name))
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(color.opacity(0.15), in: Capsule())
                    if let text = Lang.pick(item.flavorTextEntries, language: \.language.name, value: \.text) {
                        TranslatedText(text.cleanedFlavor).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16)
                .fill(color)
                .frame(width: 5)
        }
        .task { if item == nil { item = try? await API.shared.get(Item.self, path: "item/\(name)") } }
    }
}

struct ItemDetailView: View {
    let name: String
    @State private var item: Item?
    @State private var failed = false

    var body: some View {
        List {
            if let item {
                Section {
                    HStack {
                        Spacer()
                        RemoteImage(url: ItemSprites.url(name), pixelated: true).frame(width: 96, height: 96)
                        Spacer()
                    }
                    InfoRow(label: "Categoria", value: ItemLabels.category(item.category.name))
                    if let cost = item.cost, cost > 0 { InfoRow(label: "Preço", value: "₽ \(cost)") }
                }
                if let effect = Lang.pick(item.effectEntries, language: \.language.name, value: \.effect) {
                    Section("Efeito") { TranslatedText(effect.cleanedFlavor) }
                }
                if let text = Lang.pick(item.flavorTextEntries, language: \.language.name, value: \.text) {
                    Section("Descrição no jogo") { TranslatedText(text.cleanedFlavor) }
                }
            } else if failed {
                Text("Não foi possível carregar este item.").foregroundStyle(.secondary)
            } else {
                LoadingView()
            }
        }
        .navigationTitle(item?.names.localized(fallback: name.pretty) ?? name.pretty)
        .task {
            guard item == nil else { return }
            do { item = try await API.shared.get(Item.self, path: "item/\(name)") } catch { failed = true }
        }
    }
}

// MARK: - Dex de Tipos

struct TypesDexView: View {
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(PokeType.all, id: \.self) { type in
                    NavigationLink(value: Route.type(type)) {
                        VStack(spacing: 6) {
                            Image(systemName: PokeType.icon(type)).font(.title2)
                            Text(PokeType.name(type)).font(.subheadline.bold())
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 80)
                        .background(PokeType.color(type), in: RoundedRectangle(cornerRadius: 18))
                    }
                }
            }
            .padding()

            SectionCard(title: "Tabela de eficácia") {
                TypeChartGrid()
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
    }
}

struct TypeChartGrid: View {
    var body: some View {
        ScrollView(.horizontal) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 1) {
                    Text("Atq ↓ / Def →").font(.system(size: 8)).frame(width: 60, height: 26)
                    ForEach(PokeType.all, id: \.self) { d in
                        Image(systemName: PokeType.icon(d))
                            .font(.system(size: 11))
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(PokeType.color(d))
                    }
                }
                ForEach(PokeType.all, id: \.self) { a in
                    HStack(spacing: 1) {
                        Text(PokeType.name(a))
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 60, height: 26)
                            .background(PokeType.color(a))
                        ForEach(PokeType.all, id: \.self) { d in
                            let m = PokeType.multiplier(attack: a, defense: [d])
                            Text(m == 1 ? "" : Labels.multiplier(m))
                                .font(.system(size: 10, weight: .bold))
                                .frame(width: 26, height: 26)
                                .background(cellColor(m))
                        }
                    }
                }
            }
        }
    }

    private func cellColor(_ m: Double) -> Color {
        switch m {
        case 0: Color(.systemGray3)
        case 0.5: Color.red.opacity(0.3)
        case 2: Color.green.opacity(0.4)
        default: Color(.systemGray6)
        }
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
        store.all.filter { store.types($0.id).contains(type) }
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
                ForEach(members) { e in
                    NavigationLink(value: Route.pokemon(e.id)) { SmallPokemonRow(entry: e) }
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

// MARK: - Dex de Evolução

struct EvolutionDexView: View {
    @EnvironmentObject private var store: DexStore
    @State private var chains: [String] = []
    @State private var failed = false
    @State private var search = ""
    @State private var results: [String]?
    @State private var searching = false

    var body: some View {
        Group {
            if chains.isEmpty {
                if failed {
                    ErrorView(message: "Não foi possível carregar as evoluções.") { Task { await load() } }
                } else {
                    LoadingView()
                }
            } else {
                let list = results ?? chains
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if searching { LoadingView() }
                        if !searching && list.isEmpty {
                            ContentUnavailableView.search(text: search)
                        }
                        ForEach(list, id: \.self) { url in
                            EvolutionChainCard(url: url)
                                .transition(.opacity)
                        }
                    }
                    .padding()
                }
                .background(Color(.systemGroupedBackground))
            }
        }
        .searchable(text: $search, prompt: "Buscar Pokémon na evolução")
        .task { await load() }
        .task(id: search) { await runSearch() }
    }

    private func load() async {
        guard chains.isEmpty else { return }
        failed = false
        do {
            chains = try await API.shared.get(URLList.self, path: "evolution-chain?limit=1000").results.map(\.url)
        } catch {
            failed = true
        }
    }

    /// Acha as cadeias que contêm Pokémon com o nome (ou número) buscado
    private func runSearch() async {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else {
            results = nil
            searching = false
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        if Task.isCancelled { return }
        searching = true
        let number = Int(q)
        let matches = store.all
            .filter { $0.isDefault && ($0.speciesId == number || $0.displayName.lowercased().contains(q)) }
            .prefix(40)
            .map(\.speciesId)
        var found: [(Int, String)] = []
        await withTaskGroup(of: (Int, String?).self) { group in
            for id in matches {
                group.addTask { (id, try? await API.shared.species(id).evolutionChain?.url) }
            }
            for await (id, url) in group {
                if let url { found.append((id, url)) }
            }
        }
        if Task.isCancelled { return }
        var seen = Set<String>()
        var ordered: [String] = []
        for (_, url) in found.sorted(by: { $0.0 < $1.0 }) where !seen.contains(url) {
            seen.insert(url)
            ordered.append(url)
        }
        withAnimation { results = ordered }
        searching = false
    }
}

struct EvolutionChainCard: View {
    let url: String
    @State private var chain: EvolutionChain?

    var body: some View {
        SectionCard {
            if let chain {
                EvolutionChainView(chain: chain.chain)
            } else {
                LoadingView().frame(height: 80)
            }
        }
        .task { if chain == nil { chain = try? await API.shared.get(EvolutionChain.self, url: url) } }
    }
}

// MARK: - Dex de Naturezas

struct NaturesDexView: View {
    var body: some View {
        List {
            Section {
                ForEach(Nature.all) { n in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(n.name).font(.subheadline.bold())
                            Text(n.id.pretty).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let up = n.up, let down = n.down {
                            VStack(alignment: .trailing, spacing: 2) {
                                Label(Labels.stat(up), systemImage: "arrow.up").foregroundStyle(.red)
                                Label(Labels.stat(down), systemImage: "arrow.down").foregroundStyle(.blue)
                            }
                            .font(.caption)
                        } else {
                            Text("Neutra").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } footer: {
                Text("A natureza aumenta um status em 10% e diminui outro em 10%.")
            }
        }
    }
}

// MARK: - Dex de Localizações

struct LocationsDexView: View {
    @State private var regions: [NamedResource] = []
    @State private var allLocations: [NamedResource] = []
    @State private var failed = false
    @State private var search = ""

    private var matches: [NamedResource] {
        let q = search.lowercased().trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " ", with: "-")
        return allLocations.filter { $0.name.contains(q) }.sorted { $0.name < $1.name }
    }

    var body: some View {
        List {
            if search.isEmpty {
                if regions.isEmpty {
                    if failed {
                        ErrorView(message: "Não foi possível carregar as regiões.") { Task { await load() } }
                    } else {
                        LoadingView()
                    }
                }
                ForEach(regions, id: \.name) { r in
                    NavigationLink(value: Route.region(r.name)) {
                        Label(r.name.pretty, systemImage: "map")
                    }
                }
            } else if allLocations.isEmpty {
                LoadingView()
            } else {
                let list = matches
                if list.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
                ForEach(list, id: \.name) { loc in
                    NavigationLink(value: Route.location(loc.name)) {
                        Label(loc.name.pretty, systemImage: "mappin.and.ellipse")
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Buscar local (ex.: route 1, viridian)")
        .task { await load() }
        .task(id: search.isEmpty) {
            if !search.isEmpty && allLocations.isEmpty {
                allLocations = (try? await API.shared.get(PagedList.self, path: "location?limit=3000").results) ?? []
            }
        }
    }

    private func load() async {
        guard regions.isEmpty else { return }
        failed = false
        do {
            regions = try await API.shared.get(PagedList.self, path: "region").results
        } catch {
            failed = true
        }
    }
}

struct RegionView: View {
    let name: String
    @State private var region: Region?
    @State private var search = ""

    var body: some View {
        List {
            if let region {
                let list = region.locations
                    .filter { search.isEmpty || $0.name.contains(search.lowercased().replacingOccurrences(of: " ", with: "-")) }
                    .sorted { $0.name < $1.name }
                ForEach(list, id: \.name) { loc in
                    NavigationLink(value: Route.location(loc.name)) {
                        Text(loc.name.replacingOccurrences(of: name + "-", with: "").pretty)
                    }
                }
            } else {
                LoadingView()
            }
        }
        .searchable(text: $search, prompt: "Buscar local")
        .navigationTitle(name.pretty)
        .task { if region == nil { region = try? await API.shared.get(Region.self, path: "region/\(name)") } }
    }
}

struct LocationView: View {
    let name: String
    @EnvironmentObject private var store: DexStore
    @State private var areas: [LocationArea] = []
    @State private var loaded = false

    var body: some View {
        List {
            if !loaded {
                LoadingView()
            } else if areas.allSatisfy({ $0.pokemonEncounters.isEmpty }) {
                Text("Nenhum Pokémon registrado neste local.").foregroundStyle(.secondary)
            }
            ForEach(areas, id: \.name) { area in
                let allowed = Set(store.game.versions.map(\.id))
                let encounters = area.pokemonEncounters.filter { enc in
                    store.game.isNational || enc.versionDetails.contains { allowed.contains($0.version.name) }
                }
                if !encounters.isEmpty {
                    Section(area.name.replacingOccurrences(of: name + "-", with: "").pretty) {
                        ForEach(encounters, id: \.pokemon.name) { enc in
                            if let id = enc.pokemon.id, let e = store.entry(id) {
                                NavigationLink(value: Route.pokemon(id)) {
                                    SmallPokemonRow(
                                        entry: e,
                                        note: enc.versionDetails.map { $0.version.name.pretty }.joined(separator: ", ")
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(name.pretty)
        .task {
            guard !loaded else { return }
            if let location = try? await API.shared.get(Location.self, path: "location/\(name)") {
                var result: [LocationArea] = []
                for a in location.areas {
                    if let area = try? await API.shared.get(LocationArea.self, path: "location-area/\(a.name)") {
                        result.append(area)
                    }
                }
                areas = result
            }
            loaded = true
        }
    }
}

// MARK: - Lista de capturados global

struct CaughtListView: View {
    @EnvironmentObject private var store: DexStore
    @State private var shinyOnly = false

    private var entries: [DexEntry] {
        let ids = shinyOnly ? store.shinyCaught : store.caught
        return store.all.filter { ids.contains($0.id) }
    }

    var body: some View {
        List {
            Section {
                Picker("Lista", selection: $shinyOnly) {
                    Text("Capturados (\(store.caught.count))").tag(false)
                    Text("Brilhantes (\(store.shinyCaught.count))").tag(true)
                }
                .pickerStyle(.segmented)
                let total = store.all.filter(\.isDefault).count
                let done = store.all.filter { $0.isDefault && store.caught.contains($0.id) }.count
                VStack(alignment: .leading, spacing: 6) {
                    Text("Pokédex Nacional: \(done) de \(total)").font(.subheadline)
                    ProgressView(value: Double(done), total: Double(max(total, 1))).tint(.green)
                }
            }
            if entries.isEmpty {
                Text("Marque Pokémon como capturados pelo ícone ✓ na lista ou na ficha.")
                    .foregroundStyle(.secondary)
            }
            ForEach(entries) { e in
                NavigationLink(value: Route.pokemon(e.id)) { SmallPokemonRow(entry: e) }
                    .swipeActions {
                        Button("Remover", role: .destructive) {
                            if shinyOnly { store.toggle(\.shinyCaught, e.id) } else { store.toggle(\.caught, e.id) }
                        }
                    }
            }
        }
    }
}

// MARK: - Construtor de equipe

struct TeamsView: View {
    @EnvironmentObject private var store: DexStore

    var body: some View {
        List {
            if store.teams.isEmpty {
                ContentUnavailableView(
                    "Nenhuma equipe",
                    systemImage: "person.3",
                    description: Text("Crie uma equipe de até 6 Pokémon e veja as fraquezas dela.")
                )
            }
            ForEach(store.teams) { team in
                NavigationLink(value: Route.team(team.id)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(team.name).font(.headline)
                        HStack(spacing: 4) {
                            ForEach(team.members, id: \.self) { id in
                                RemoteImage(url: Sprites.artwork(id))
                                    .frame(width: 40, height: 40)
                                    .background(PokeType.pastel(store.types(id).first), in: Circle())
                            }
                            ForEach(0..<max(0, 6 - team.members.count), id: \.self) { _ in
                                Circle().stroke(Color(.systemGray4), style: StrokeStyle(lineWidth: 1, dash: [3]))
                                    .frame(width: 40, height: 40)
                            }
                        }
                    }
                }
            }
            .onDelete { store.teams.remove(atOffsets: $0) }
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                let team = store.newTeam()
                store.path.append(Route.team(team.id))
            } label: {
                Image(systemName: "plus")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Color.accentColor, in: Circle())
                    .shadow(radius: 4, y: 2)
            }
            .padding(20)
        }
    }
}

struct TeamDetailView: View {
    let teamId: UUID
    @EnvironmentObject private var store: DexStore
    @State private var showPicker = false

    private var index: Int? { store.teams.firstIndex { $0.id == teamId } }

    var body: some View {
        if let index {
            let team = store.teams[index]
            List {
                Section("Nome") {
                    TextField("Nome da equipe", text: $store.teams[index].name)
                }
                Section("Membros (\(team.members.count)/6)") {
                    ForEach(team.members, id: \.self) { id in
                        if let e = store.entry(id) {
                            NavigationLink(value: Route.pokemon(id)) { SmallPokemonRow(entry: e) }
                        }
                    }
                    .onDelete { store.teams[index].members.remove(atOffsets: $0) }
                    if team.members.count < 6 {
                        Button { showPicker = true } label: { Label("Adicionar Pokémon", systemImage: "plus") }
                    }
                }
                if !team.members.isEmpty {
                    Section {
                        TeamCoverage(members: team.members)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                    Section {
                        TeamOffense(members: team.members)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .navigationTitle(team.name)
            .sheet(isPresented: $showPicker) {
                PokemonPicker { id in store.toggleMember(id, team: teamId) }
            }
        } else {
            ContentUnavailableView("Equipe removida", systemImage: "trash")
        }
    }
}

/// Linha de cobertura: quantos membros contam contra (▾) e a favor (▴) para um tipo
struct CoverageRow: Identifiable {
    let type: String
    let down: Int
    let up: Int
    var index: Int { up - down }
    var id: String { type }
}

/// Cobertura defensiva da equipe com Índice de Defesa (ID):
/// ID = membros que resistem ao tipo − membros fracos ao tipo
struct TeamCoverage: View {
    let members: [Int]
    @EnvironmentObject private var store: DexStore

    private var rows: [CoverageRow] {
        PokeType.all.map { atk in
            let values = members.map { PokeType.multiplier(attack: atk, defense: store.types($0)) }
            return CoverageRow(
                type: atk,
                down: values.filter { $0 > 1 }.count,
                up: values.filter { $0 < 1 }.count
            )
        }
    }

    var body: some View {
        CoverageCard(
            title: "Cobertura defensiva",
            color: .teal,
            explanation: "O Índice de Defesa (ID) indica o quanto sua equipe resiste (ou é fraca) a um tipo específico. Quanto maior o valor positivo, maior a resistência da equipe.",
            toggleLabel: "Mostrar Índice de Defesa",
            storageKey: "showDefenseIndex",
            indexLabel: "ID",
            groupTitles: ("Resistente contra:", "Fraco contra:", "Equilibrado contra:"),
            indexName: "Índice de Defesa",
            rows: rows
        )
    }
}

/// Cobertura ofensiva com Índice de Ataque (IA), usando os tipos de cada membro (golpes com STAB):
/// ▴ = membros com um tipo super efetivo contra o tipo; ▾ = membros cujos tipos todos são pouco efetivos
struct TeamOffense: View {
    let members: [Int]
    @EnvironmentObject private var store: DexStore

    private var rows: [CoverageRow] {
        PokeType.all.map { def in
            var up = 0
            var down = 0
            for id in members {
                let values = store.types(id).map { PokeType.multiplier(attack: $0, defense: [def]) }
                guard let best = values.max() else { continue }
                if best > 1 { up += 1 } else if best < 1 { down += 1 }
            }
            return CoverageRow(type: def, down: down, up: up)
        }
    }

    var body: some View {
        CoverageCard(
            title: "Cobertura ofensiva",
            color: .orange,
            explanation: "O Índice de Ataque (IA) indica o quanto sua equipe acerta bem (ou mal) um tipo específico, considerando os ataques do mesmo tipo de cada membro (STAB). Quanto maior o valor positivo, melhor a cobertura.",
            toggleLabel: "Mostrar Índice de Ataque",
            storageKey: "showAttackIndex",
            indexLabel: "IA",
            groupTitles: ("Super efetivo contra:", "Pouco efetivo contra:", "Neutro contra:"),
            indexName: "Índice de Ataque",
            rows: rows
        )
    }
}

struct CoverageCard: View {
    let title: String
    let color: Color
    let explanation: String
    let toggleLabel: String
    let storageKey: String
    let indexLabel: String
    let groupTitles: (positive: String, negative: String, neutral: String)
    let indexName: String
    let rows: [CoverageRow]

    @AppStorage private var showIndex: Bool

    init(title: String, color: Color, explanation: String, toggleLabel: String, storageKey: String,
         indexLabel: String, groupTitles: (String, String, String), indexName: String, rows: [CoverageRow]) {
        self.title = title
        self.color = color
        self.explanation = explanation
        self.toggleLabel = toggleLabel
        self.storageKey = storageKey
        self.indexLabel = indexLabel
        self.groupTitles = (positive: groupTitles.0, negative: groupTitles.1, neutral: groupTitles.2)
        self.indexName = indexName
        self.rows = rows
        _showIndex = AppStorage(wrappedValue: false, storageKey)
    }

    var body: some View {
        let positive = sorted(rows.filter { $0.index > 0 }, descending: true)
        let negative = sorted(rows.filter { $0.index < 0 }, descending: false)
        let neutral = sorted(rows.filter { $0.index == 0 }, descending: false)

        VStack(alignment: .leading, spacing: 18) {
            Text(explanation).font(.subheadline)

            Toggle(toggleLabel, isOn: $showIndex.animation())
                .tint(.red)

            group(groupTitles.positive, "\(indexName) > 0", positive)
            group(groupTitles.negative, "\(indexName) < 0", negative)
            group(groupTitles.neutral, "\(indexName) = 0", neutral)
        }
        .padding(.horizontal, 20)
        .padding(.top, 30)
        .padding(.bottom, 24)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 28))
        .overlay(alignment: .top) {
            Text(title)
                .font(.headline)
                .foregroundStyle(color)
                .padding(.horizontal, 22)
                .padding(.vertical, 6)
                .background(Color(.systemBackground), in: Capsule())
                .overlay(Capsule().stroke(color, lineWidth: 1.5))
                .offset(y: -16)
        }
        .padding(.top, 18)
    }

    private func sorted(_ list: [CoverageRow], descending: Bool) -> [CoverageRow] {
        list.sorted { (a: CoverageRow, b: CoverageRow) -> Bool in
            if a.index != b.index { return descending ? a.index > b.index : a.index < b.index }
            return PokeType.name(a.type) < PokeType.name(b.type)
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ subtitle: String, _ list: [CoverageRow]) -> some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.secondary)
                    Text(subtitle).font(.caption).foregroundStyle(.tertiary)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(list) { row in
                        VStack(spacing: 4) {
                            TypePillLarge(type: row.type)
                            if showIndex {
                                HStack(spacing: 3) {
                                    Image(systemName: "arrowtriangle.down.fill").font(.system(size: 7)).foregroundStyle(.red)
                                    Text("\(row.down)").foregroundStyle(.red)
                                    Image(systemName: "arrowtriangle.up.fill").font(.system(size: 7)).foregroundStyle(.green)
                                    Text("\(row.up)").foregroundStyle(.green)
                                    Spacer()
                                    Text(indexLabel).font(.caption2).foregroundStyle(.secondary)
                                    Text("\(row.index)").bold()
                                }
                                .font(.caption.monospacedDigit())
                                .padding(.horizontal, 8)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Cápsula de tipo grande (ícone em círculo branco + nome)
struct TypePillLarge: View {
    let type: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: PokeType.icon(type))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(PokeType.color(type))
                .frame(width: 22, height: 22)
                .background(.white, in: Circle())
            Text(PokeType.name(type))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .padding(.trailing, 8)
        .frame(height: 34)
        .frame(maxWidth: .infinity)
        .background(PokeType.color(type), in: Capsule())
    }
}

struct PokemonPicker: View {
    let pick: (Int) -> Void
    @EnvironmentObject private var store: DexStore
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var list: [DexEntry] {
        let q = search.lowercased()
        return q.isEmpty ? store.all : store.all.filter { $0.displayName.lowercased().contains(q) || "\($0.speciesId)" == q }
    }

    var body: some View {
        NavigationStack {
            List(list) { e in
                Button {
                    pick(e.id)
                    dismiss()
                } label: {
                    SmallPokemonRow(entry: e)
                }
                .tint(.primary)
            }
            .searchable(text: $search, prompt: "Nome ou número")
            .navigationTitle("Escolher Pokémon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } } }
        }
    }
}
