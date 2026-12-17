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

// MARK: - Raiz com menu lateral

struct RootView: View {
    @EnvironmentObject private var store: DexStore
    @State private var menuOpen = false
    /// Arraste em andamento: > 0 abrindo pela borda, < 0 fechando
    @State private var drag: CGFloat = 0
    private let menuWidth: CGFloat = 300

    /// 0 = menu fechado, 1 = menu aberto
    private var progress: CGFloat {
        if menuOpen { return max(0, 1 + min(drag, 0) / menuWidth) }
        return min(1, max(drag, 0) / menuWidth)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            NavigationStack(path: $store.path) {
                ZStack {
                    sectionView
                        .id(store.section)
                        .transition(.asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
                .navigationTitle(store.section == .pokedex ? "Pokédex" : store.section.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { setMenu(true) } label: {
                            Image(systemName: "line.3.horizontal")
                        }
                        .tint(.primary)
                    }
                    ToolbarItem(placement: .topBarTrailing) { GameChips() }
                }
                .withRoutes()
            }

            // Escurece o fundo conforme o menu abre
            Color.black
                .opacity(0.35 * progress)
                .ignoresSafeArea()
                .allowsHitTesting(progress > 0)
                .onTapGesture { setMenu(false) }
                .zIndex(1)

            SideMenu { section in
                withAnimation(.snappy(duration: 0.35)) { store.open(section) }
                setMenu(false)
            }
            .offset(x: (progress - 1) * (menuWidth + 20))
            .shadow(color: .black.opacity(0.2 * progress), radius: 12)
            .gesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { v in if menuOpen { drag = min(v.translation.width, 0) } }
                    .onEnded { v in
                        let close = v.translation.width < -80 || v.predictedEndTranslation.width < -200
                        withAnimation(.spring(duration: 0.3)) {
                            menuOpen = !close
                            drag = 0
                        }
                    }
            )
            .allowsHitTesting(progress > 0)
            .zIndex(2)

            // Faixa na borda esquerda: arraste da esquerda para a direita abre o menu
            if !menuOpen && store.path.isEmpty {
                Color.clear
                    .frame(width: 22)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .padding(.top, 110)
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { v in drag = min(max(v.translation.width, 0), menuWidth) }
                            .onEnded { v in
                                let open = v.translation.width > 90 || v.predictedEndTranslation.width > 200
                                withAnimation(.spring(duration: 0.3)) {
                                    menuOpen = open
                                    drag = 0
                                }
                            }
                    )
                    .zIndex(3)
            }
        }
    }

    private func setMenu(_ open: Bool) {
        withAnimation(.spring(duration: 0.3)) {
            menuOpen = open
            drag = 0
        }
    }

    @ViewBuilder
    private var sectionView: some View {
        switch store.section {
        case .pokedex: PokedexListView()
        case .shiny: ShinyDexView()
        case .moves: MovesDexView()
        case .abilities: AbilitiesDexView()
        case .items: ItemsDexView()
        case .types: TypesDexView()
        case .evolution: EvolutionDexView()
        case .natures: NaturesDexView()
        case .locations: LocationsDexView()
        case .caught: CaughtListView()
        case .teams: TeamsView()
        }
    }
}

struct SideMenu: View {
    @EnvironmentObject private var store: DexStore
    let select: (DexSection) -> Void
    @AppStorage("translateTexts") private var translate = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text("Meu").foregroundStyle(.primary)
                Text("Dex").foregroundStyle(Color.accentColor)
            }
            .font(.system(size: 44, weight: .heavy, design: .rounded))
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(DexSection.allCases) { section in
                        Button { select(section) } label: {
                            HStack(spacing: 14) {
                                Image(systemName: section.icon)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(section.color)
                                    .frame(width: 34, height: 34)
                                    .background(section.color.opacity(0.15), in: Circle())
                                Text(section.title)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                store.section == section ? section.color.opacity(0.15) : .clear,
                                in: Capsule()
                            )
                        }
                    }
                }
                .padding(.horizontal, 12)
            }

            Divider()
            VStack(spacing: 12) {
                Toggle(isOn: $translate) {
                    Label("Traduzir textos para português", systemImage: "character.bubble")
                }
                .tint(Color.accentColor)
                HStack {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                    Text("\(store.caught.count) capturados")
                    Spacer()
                    Image(systemName: "sparkles").foregroundStyle(.yellow)
                    Text("\(store.shinyCaught.count)")
                }
                .foregroundStyle(.secondary)
            }
            .font(.footnote)
            .padding(20)
        }
        .frame(width: 300)
        .frame(maxHeight: .infinity)
        // O fundo vai até as bordas da tela (atrás da Dynamic Island e da barra inferior),
        // e o conteúdo fica dentro da área segura, abaixo da Dynamic Island
        .background {
            UnevenRoundedRectangle(bottomTrailingRadius: 36, topTrailingRadius: 36)
                .fill(Color(.systemBackground))
                .ignoresSafeArea()
        }
    }
}

// MARK: - Pokédex

struct PokedexListView: View {
    @EnvironmentObject private var store: DexStore
    @State private var showSearch = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        let items = store.items
        VStack(spacing: 0) {
            FilterBar(showSearch: $showSearch)

            if showSearch {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Nome ou número", text: $store.search)
                        .focused($searchFocused)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !store.search.isEmpty {
                        Button { store.search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(10)
                .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
                .padding(.bottom, 8)
                .onAppear { searchFocused = true }
            }

            if store.all.isEmpty {
                if let message = store.errorMessage {
                    ErrorView(message: message) { Task { await store.load() } }
                } else {
                    LoadingView()
                }
                Spacer()
            } else if store.regionalLoading && store.regional.isEmpty && !store.game.isNational {
                LoadingView()
                Spacer()
            } else if items.isEmpty {
                ContentUnavailableView(
                    "Nada encontrado",
                    systemImage: "magnifyingglass",
                    description: Text("Tente outro nome ou limpe os filtros.")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(items) { item in
                            PokemonCard(item: item)
                                .contentShape(Rectangle())
                                .onTapGesture { store.path.append(Route.pokemon(item.id)) }
                                .scrollTransition { content, phase in
                                    content.opacity(phase.isIdentity ? 1 : 0.5).scaleEffect(phase.isIdentity ? 1 : 0.94)
                                }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top, 4)
                    .padding(.bottom, 100)
                }
                .scrollDismissesKeyboard(.immediately)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 12) {
                HStack(spacing: 18) {
                    Button { store.onlyCaught.toggle() } label: {
                        Image(systemName: store.onlyCaught ? "checkmark.circle.fill" : "checkmark.circle")
                    }
                    Button { store.onlyFavorites.toggle() } label: {
                        Image(systemName: store.onlyFavorites ? "heart.fill" : "heart")
                    }
                }
                .font(.title3)
                .padding(.horizontal, 18)
                .frame(height: 50)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.15), radius: 6, y: 2)

                Button {
                    withAnimation { showSearch.toggle() }
                    if !showSearch { store.search = "" }
                } label: {
                    Image(systemName: showSearch ? "xmark" : "magnifyingglass")
                        .font(.title3)
                        .frame(width: 54, height: 54)
                        .background(.regularMaterial, in: Circle())
                        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                }
            }
            .tint(.primary)
            .padding(.trailing, 18)
            .padding(.bottom, 12)
        }
    }
}

struct FilterBar: View {
    @EnvironmentObject private var store: DexStore
    @Binding var showSearch: Bool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { store.clearFilters() } label: {
                    Chip(active: store.hasActiveFilters) {
                        Image(systemName: store.hasActiveFilters
                              ? "line.3.horizontal.decrease.circle.fill"
                              : "line.3.horizontal.decrease")
                    }
                }

                Button { withAnimation { showSearch.toggle() } } label: {
                    Chip(active: showSearch) { Image(systemName: "magnifyingglass") }
                }

                Menu {
                    Picker("Pokédex", selection: $store.game) {
                        ForEach(Game.all) { g in
                            Text("\(g.region) · \(g.name)").tag(g)
                        }
                    }
                } label: {
                    Chip {
                        HStack(spacing: 4) {
                            Image(systemName: "globe")
                            Text(store.game.region)
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                }

                Menu {
                    Picker("Ordenar", selection: $store.sort) {
                        ForEach(SortMode.allCases) { Text($0.label).tag($0) }
                    }
                } label: {
                    Chip(active: store.sort != .numberAsc) {
                        HStack(spacing: 4) {
                            Text(store.sort.chip)
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                }

                Menu {
                    Picker("Tipo", selection: $store.typeFilter) {
                        Text("Todos os tipos").tag(String?.none)
                        ForEach(PokeType.all, id: \.self) { t in
                            Label(PokeType.name(t), systemImage: PokeType.icon(t)).tag(String?.some(t))
                        }
                    }
                } label: {
                    Chip(active: store.typeFilter != nil) {
                        HStack(spacing: 4) {
                            Text(store.typeFilter.map(PokeType.name) ?? "Tipos")
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                }

                Menu {
                    Picker("Geração", selection: $store.generation) {
                        Text("Todas as gerações").tag(Generation?.none)
                        ForEach(Generation.allCases) { g in Text(g.title).tag(Generation?.some(g)) }
                    }
                } label: {
                    Chip(active: store.generation != nil) {
                        HStack(spacing: 4) {
                            Text(store.generation.map { "Geração \($0.rawValue)" } ?? "Geração")
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                }

                Button { store.showForms.toggle() } label: {
                    Chip(active: store.showForms) {
                        HStack(spacing: 4) {
                            Image(systemName: "square.stack.3d.up")
                            Text("Formas")
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .tint(.primary)
    }
}
