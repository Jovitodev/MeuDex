import SwiftUI

@main
struct MeuDexApp: App {
    @StateObject private var store = DexStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .task { await store.load() }
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { PokedexView().withRoutes() }
                .tabItem { Label("Pokédex", systemImage: "list.bullet.rectangle") }
            NavigationStack { FavoritesView().withRoutes() }
                .tabItem { Label("Favoritos", systemImage: "star") }
            NavigationStack { TypesView().withRoutes() }
                .tabItem { Label("Tipos", systemImage: "circle.hexagongrid") }
            NavigationStack { MovesView().withRoutes() }
                .tabItem { Label("Golpes", systemImage: "bolt") }
        }
    }
}

// MARK: - Pokédex

struct PokedexView: View {
    @EnvironmentObject private var store: DexStore
    @State private var search = ""
    @State private var typeFilter: String?
    @State private var generation: Generation?

    private var filtered: [DexEntry] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return store.entries.filter { e in
            if let generation, !generation.range.contains(e.id) { return false }
            if let typeFilter, !(store.typesById[e.id] ?? []).contains(typeFilter) { return false }
            if query.isEmpty { return true }
            if let n = Int(query.trimmingCharacters(in: CharacterSet(charactersIn: "#"))) { return e.id == n }
            return e.name.contains(query) || e.displayName.lowercased().contains(query)
        }
    }

    var body: some View {
        Group {
            if store.entries.isEmpty {
                if let message = store.errorMessage {
                    ErrorView(message: message) { Task { await store.load() } }
                } else {
                    LoadingView()
                }
            } else {
                List(filtered) { entry in
                    NavigationLink(value: Route.pokemon(entry.id)) {
                        PokemonRow(
                            entry: entry,
                            types: store.typesById[entry.id] ?? [],
                            isFavorite: store.favorites.contains(entry.id)
                        )
                    }
                }
                .listStyle(.plain)
                .overlay {
                    if filtered.isEmpty {
                        ContentUnavailableView.search(text: search)
                    }
                }
            }
        }
        .navigationTitle("Pokédex")
        .searchable(text: $search, prompt: "Nome ou número")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Geração", selection: $generation) {
                        Text("Todas as gerações").tag(Generation?.none)
                        ForEach(Generation.allCases) { g in
                            Text(g.title).tag(Generation?.some(g))
                        }
                    }
                    Picker("Tipo", selection: $typeFilter) {
                        Text("Todos os tipos").tag(String?.none)
                        ForEach(PokeType.all, id: \.self) { t in
                            Text(PokeType.name(t)).tag(String?.some(t))
                        }
                    }
                    if generation != nil || typeFilter != nil {
                        Button("Limpar filtros", role: .destructive) {
                            generation = nil
                            typeFilter = nil
                        }
                    }
                } label: {
                    Image(systemName: generation == nil && typeFilter == nil
                          ? "line.3.horizontal.decrease.circle"
                          : "line.3.horizontal.decrease.circle.fill")
                }
            }
        }
    }
}

// MARK: - Favoritos

struct FavoritesView: View {
    @EnvironmentObject private var store: DexStore

    private var favorites: [DexEntry] {
        store.favorites.sorted().compactMap { store.entry($0) }
    }

    var body: some View {
        Group {
            if favorites.isEmpty {
                ContentUnavailableView(
                    "Nenhum favorito",
                    systemImage: "star",
                    description: Text("Toque na estrela na ficha de um Pokémon para salvá-lo aqui.")
                )
            } else {
                List {
                    ForEach(favorites) { entry in
                        NavigationLink(value: Route.pokemon(entry.id)) {
                            PokemonRow(entry: entry, types: store.typesById[entry.id] ?? [])
                        }
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { favorites[$0].id }
                        for id in ids { store.favorites.remove(id) }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Favoritos")
    }
}
