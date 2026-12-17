import Foundation
import SwiftUI

struct DexEntry: Identifiable, Hashable {
    let id: Int            // id do Pokémon (formas têm id > 10000)
    let speciesId: Int     // número na Pokédex Nacional
    let name: String
    let speciesName: String
    let displayName: String

    var isDefault: Bool { id < 10000 }

    init(id: Int, speciesId: Int, name: String, speciesName: String) {
        self.id = id
        self.speciesId = speciesId
        self.name = name
        self.speciesName = speciesName
        self.displayName = DexEntry.formName(pokemon: name, species: speciesName, isDefault: id < 10000)
    }

    static func formName(pokemon: String, species: String, isDefault: Bool) -> String {
        let base = species.pretty
        if isDefault || !pokemon.hasPrefix(species + "-") { return isDefault ? base : pokemon.pretty }
        let suffix = String(pokemon.dropFirst(species.count + 1))
        switch suffix {
        case "gmax": return "Gigantamax \(base)"
        case "mega": return "Mega \(base)"
        case "mega-x": return "Mega \(base) X"
        case "mega-y": return "Mega \(base) Y"
        case "primal": return "\(base) Primitivo"
        case "alola": return "\(base) de Alola"
        case "galar": return "\(base) de Galar"
        case "hisui": return "\(base) de Hisui"
        case "paldea": return "\(base) de Paldea"
        default: return "\(base) (\(suffix.pretty))"
        }
    }
}

struct ListItem: Identifiable, Hashable {
    let entry: DexEntry
    let number: Int
    var id: Int { entry.id }
}

enum SortMode: String, CaseIterable, Identifiable {
    case numberAsc, numberDesc, nameAsc, nameDesc
    var id: String { rawValue }

    var label: String {
        switch self {
        case .numberAsc: "Nº crescente"
        case .numberDesc: "Nº decrescente"
        case .nameAsc: "Alfabética (A-Z)"
        case .nameDesc: "Alfabética (Z-A)"
        }
    }

    var chip: String {
        switch self {
        case .numberAsc: "↑ Nº"
        case .numberDesc: "↓ Nº"
        case .nameAsc: "↑ A-Z"
        case .nameDesc: "↓ Z-A"
        }
    }
}

enum DexSection: String, CaseIterable, Identifiable {
    case pokedex, shiny, moves, abilities, items, types, evolution, natures, locations, caught, teams
    var id: String { rawValue }

    var title: String {
        switch self {
        case .pokedex: "Pokédex"
        case .shiny: "Dex de Brilhantes"
        case .moves: "Dex de Movimentos"
        case .abilities: "Dex de Habilidades"
        case .items: "Dex de Itens"
        case .types: "Dex de Tipos"
        case .evolution: "Dex de Evolução"
        case .natures: "Dex de Naturezas"
        case .locations: "Dex de Localizações"
        case .caught: "Lista de capturados global"
        case .teams: "Construtor de equipe"
        }
    }

    var icon: String {
        switch self {
        case .pokedex: "book.closed.fill"
        case .shiny: "star.fill"
        case .moves: "figure.fencing"
        case .abilities: "brain.fill"
        case .items: "bag.fill"
        case .types: "circle.hexagongrid.fill"
        case .evolution: "point.3.connected.trianglepath.dotted"
        case .natures: "leaf.fill"
        case .locations: "mappin.and.ellipse"
        case .caught: "checkmark.seal.fill"
        case .teams: "person.3.fill"
        }
    }

    var color: Color {
        switch self {
        case .pokedex: .red
        case .shiny: .yellow
        case .moves: .orange
        case .abilities: .pink
        case .items: .indigo
        case .types: .green
        case .evolution: .blue
        case .natures: .mint
        case .locations: .teal
        case .caught: .brown
        case .teams: .purple
        }
    }
}

struct Team: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var members: [Int]
}

enum Route: Hashable {
    case pokemon(Int)
    case move(String)
    case ability(String)
    case type(String)
    case item(String)
    case region(String)
    case location(String)
    case team(UUID)
}

@MainActor
final class DexStore: ObservableObject {
    // Dados
    @Published var all: [DexEntry] = []
    @Published var typesById: [Int: [String]] = [:]
    @Published var moveTypes: [String: String] = [:]
    @Published var regional: [Int: Int] = [:]
    @Published var isLoading = false
    @Published var regionalLoading = false
    @Published var errorMessage: String?

    // Jogo selecionado (define Pokédex regional, textos e golpes)
    @Published var game: Game {
        didSet {
            UserDefaults.standard.set(game.id, forKey: "game")
            Task { await loadRegional() }
        }
    }

    // Marcações do usuário
    @Published var favorites: Set<Int> { didSet { save(favorites, "favorites") } }
    @Published var caught: Set<Int> { didSet { save(caught, "caught") } }
    @Published var shinyCaught: Set<Int> { didSet { save(shinyCaught, "shinyCaught") } }
    @Published var teams: [Team] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(teams), forKey: "teams") }
    }

    // Filtros da lista
    @Published var search = ""
    @Published var typeFilter: String?
    @Published var generation: Generation?
    @Published var sort: SortMode = .numberAsc
    @Published var onlyCaught = false
    @Published var onlyFavorites = false
    @Published var showForms = true

    // Navegação
    @Published var section: DexSection = .pokedex
    @Published var path = NavigationPath()

    init() {
        let d = UserDefaults.standard
        let gameId = d.string(forKey: "game") ?? "sword-shield"
        game = Game.all.first { $0.id == gameId } ?? .national
        favorites = Set(d.array(forKey: "favorites") as? [Int] ?? [])
        caught = Set(d.array(forKey: "caught") as? [Int] ?? [])
        shinyCaught = Set(d.array(forKey: "shinyCaught") as? [Int] ?? [])
        if let data = d.data(forKey: "teams"), let saved = try? JSONDecoder().decode([Team].self, from: data) {
            teams = saved
        } else {
            teams = []
        }
    }

    private func save(_ set: Set<Int>, _ key: String) {
        UserDefaults.standard.set(Array(set), forKey: key)
    }

    // MARK: Carregamento

    func load() async {
        guard all.isEmpty, !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            async let speciesList = API.shared.get(PagedList.self, path: "pokemon-species?limit=3000")
            async let pokemonList = API.shared.get(PagedList.self, path: "pokemon?limit=3000")
            let (species, pokemon) = try await (speciesList, pokemonList)

            var speciesById: [Int: String] = [:]
            for r in species.results { if let id = r.id { speciesById[id] = r.name } }
            // Nomes mais longos primeiro, para casar "mr-mime-galar" com "mr-mime" e não "mr"
            let byLength = speciesById.sorted { $0.value.count > $1.value.count }

            var result: [DexEntry] = []
            for r in pokemon.results {
                guard let id = r.id else { continue }
                if id < 10000 {
                    guard let sn = speciesById[id] else { continue }
                    result.append(DexEntry(id: id, speciesId: id, name: r.name, speciesName: sn))
                } else if let match = byLength.first(where: { r.name.hasPrefix($0.value + "-") }) {
                    if r.name.hasSuffix("-totem") || r.name.contains("-totem-") { continue }
                    result.append(DexEntry(id: id, speciesId: match.key, name: r.name, speciesName: match.value))
                }
            }
            all = result.sorted { ($0.speciesId, $0.id) < ($1.speciesId, $1.id) }
        } catch {
            errorMessage = "Não foi possível carregar a Pokédex. Verifique sua conexão."
            return
        }

        var slots: [Int: [(Int, String)]] = [:]
        var moveTypeMap: [String: String] = [:]
        await withTaskGroup(of: TypeInfo?.self) { group in
            for type in PokeType.all {
                group.addTask { try? await API.shared.get(TypeInfo.self, path: "type/\(type)") }
            }
            for await info in group {
                guard let info else { continue }
                for m in info.moves { moveTypeMap[m.name] = info.name }
                for p in info.pokemon {
                    guard let id = p.pokemon.id else { continue }
                    slots[id, default: []].append((p.slot, info.name))
                }
            }
        }
        typesById = slots.mapValues { $0.sorted { $0.0 < $1.0 }.map(\.1) }
        moveTypes = moveTypeMap

        await loadRegional()
    }

    func loadRegional() async {
        let current = game
        if current.isNational {
            regional = [:]
            return
        }
        regionalLoading = true
        defer { regionalLoading = false }

        var map: [Int: Int] = [:]
        var offset = 0
        for dex in current.pokedexes {
            guard let info = try? await API.shared.get(PokedexInfo.self, path: "pokedex/\(dex)") else { continue }
            var highest = 0
            for e in info.pokemonEntries {
                guard let sid = e.pokemonSpecies.id, map[sid] == nil else { continue }
                map[sid] = offset + e.entryNumber
                highest = max(highest, e.entryNumber)
            }
            offset += highest
        }
        guard current == game else { return }
        regional = map
    }

    // MARK: Lista filtrada

    var items: [ListItem] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        let numberQuery = Int(query.trimmingCharacters(in: CharacterSet(charactersIn: "#")))
        var list: [ListItem] = []

        for e in all {
            if !showForms && !e.isDefault { continue }
            let number: Int
            if game.isNational {
                number = e.speciesId
            } else {
                guard let n = regional[e.speciesId] else { continue }
                number = n
            }
            if let generation, !generation.range.contains(e.speciesId) { continue }
            if let typeFilter, !(typesById[e.id] ?? []).contains(typeFilter) { continue }
            if onlyCaught && !caught.contains(e.id) { continue }
            if onlyFavorites && !favorites.contains(e.id) { continue }
            if !query.isEmpty {
                if let numberQuery {
                    if number != numberQuery && e.speciesId != numberQuery { continue }
                } else if !e.displayName.lowercased().contains(query) && !e.name.contains(query) {
                    continue
                }
            }
            list.append(ListItem(entry: e, number: number))
        }

        switch sort {
        case .numberAsc: list.sort { ($0.number, $0.id) < ($1.number, $1.id) }
        case .numberDesc: list.sort { ($0.number, $0.id) > ($1.number, $1.id) }
        case .nameAsc: list.sort { $0.entry.displayName < $1.entry.displayName }
        case .nameDesc: list.sort { $0.entry.displayName > $1.entry.displayName }
        }
        return list
    }

    var hasActiveFilters: Bool {
        typeFilter != nil || generation != nil || onlyCaught || onlyFavorites || !search.isEmpty || sort != .numberAsc
    }

    func clearFilters() {
        typeFilter = nil
        generation = nil
        onlyCaught = false
        onlyFavorites = false
        search = ""
        sort = .numberAsc
    }

    // MARK: Consultas

    func entry(_ id: Int) -> DexEntry? {
        all.first { $0.id == id }
    }

    func types(_ id: Int) -> [String] {
        typesById[id] ?? []
    }

    func number(for entry: DexEntry) -> Int {
        game.isNational ? entry.speciesId : (regional[entry.speciesId] ?? entry.speciesId)
    }

    /// Anterior e próximo Pokémon conforme a lista atual
    func neighbors(of id: Int) -> (prev: DexEntry?, next: DexEntry?) {
        let list = items.map(\.entry)
        let source = list.contains(where: { $0.id == id }) ? list : all
        guard let i = source.firstIndex(where: { $0.id == id }) else { return (nil, nil) }
        return (i > 0 ? source[i - 1] : nil, i + 1 < source.count ? source[i + 1] : nil)
    }

    // MARK: Ações

    func toggle(_ set: ReferenceWritableKeyPath<DexStore, Set<Int>>, _ id: Int) {
        if self[keyPath: set].contains(id) {
            self[keyPath: set].remove(id)
        } else {
            self[keyPath: set].insert(id)
        }
    }

    func goHome() {
        path = NavigationPath()
    }

    func open(_ section: DexSection) {
        self.section = section
        path = NavigationPath()
    }

    @discardableResult
    func newTeam(name: String? = nil) -> Team {
        let team = Team(name: name ?? "Equipe \(teams.count + 1)", members: [])
        teams.append(team)
        return team
    }

    func toggleMember(_ pokemonId: Int, team: UUID) {
        guard let i = teams.firstIndex(where: { $0.id == team }) else { return }
        if let j = teams[i].members.firstIndex(of: pokemonId) {
            teams[i].members.remove(at: j)
        } else if teams[i].members.count < 6 {
            teams[i].members.append(pokemonId)
        }
    }
}
