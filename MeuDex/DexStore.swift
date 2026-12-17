import Foundation
import SwiftUI

struct DexEntry: Identifiable, Hashable {
    let id: Int
    let name: String
    var displayName: String { name.pretty }
}

enum Route: Hashable {
    case pokemon(Int)
    case move(String)
    case ability(String)
    case type(String)
}

@MainActor
final class DexStore: ObservableObject {
    @Published var entries: [DexEntry] = []
    @Published var typesById: [Int: [String]] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var favorites: Set<Int> {
        didSet { UserDefaults.standard.set(Array(favorites), forKey: "favorites") }
    }

    init() {
        favorites = Set(UserDefaults.standard.array(forKey: "favorites") as? [Int] ?? [])
    }

    func load() async {
        guard entries.isEmpty, !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            // 1 requisição para a lista inteira (números da Pokédex Nacional)
            let list = try await API.shared.get(PagedList.self, path: "pokemon-species?limit=2000")
            entries = list.results
                .compactMap { r in r.id.map { DexEntry(id: $0, name: r.name) } }
                .sorted { $0.id < $1.id }
        } catch {
            errorMessage = "Não foi possível carregar a Pokédex. Verifique sua conexão."
            return
        }

        // 18 requisições para descobrir o tipo de cada Pokémon (para filtros e ícones)
        var slots: [Int: [(Int, String)]] = [:]
        await withTaskGroup(of: TypeInfo?.self) { group in
            for type in PokeType.all {
                group.addTask { try? await API.shared.get(TypeInfo.self, path: "type/\(type)") }
            }
            for await info in group {
                guard let info else { continue }
                for p in info.pokemon {
                    guard let id = p.pokemon.id, id <= 10000 else { continue }
                    slots[id, default: []].append((p.slot, info.name))
                }
            }
        }
        typesById = slots.mapValues { $0.sorted { $0.0 < $1.0 }.map(\.1) }
    }

    func toggleFavorite(_ id: Int) {
        if favorites.contains(id) { favorites.remove(id) } else { favorites.insert(id) }
    }

    func entry(_ id: Int) -> DexEntry? {
        guard id >= 1, id <= entries.count, entries[id - 1].id == id else {
            return entries.first { $0.id == id }
        }
        return entries[id - 1]
    }
}
