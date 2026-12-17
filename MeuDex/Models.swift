import Foundation

// MARK: - Genéricos

struct NamedResource: Codable, Hashable {
    let name: String
    let url: String

    /// Extrai o id numérico do final da URL (ex.: .../pokemon/25/ -> 25)
    var id: Int? {
        url.split(separator: "/").last.flatMap { Int($0) }
    }
}

struct URLResource: Codable, Hashable {
    let url: String
}

struct PagedList: Codable {
    let results: [NamedResource]
}

struct LocalizedName: Codable, Hashable {
    let name: String
    let language: NamedResource
}

// MARK: - Pokémon

struct Pokemon: Codable {
    let id: Int
    let name: String
    let height: Int
    let weight: Int
    let baseExperience: Int?
    let types: [TypeSlot]
    let stats: [StatEntry]
    let abilities: [AbilitySlot]
    let moves: [MoveEntry]
    let species: NamedResource
}

struct TypeSlot: Codable, Hashable {
    let slot: Int
    let type: NamedResource
}

struct StatEntry: Codable, Hashable {
    let baseStat: Int
    let effort: Int
    let stat: NamedResource
}

struct AbilitySlot: Codable, Hashable {
    let isHidden: Bool
    let slot: Int
    let ability: NamedResource
}

struct MoveEntry: Codable, Hashable {
    let move: NamedResource
    let versionGroupDetails: [MoveVersionDetail]
}

struct MoveVersionDetail: Codable, Hashable {
    let levelLearnedAt: Int
    let moveLearnMethod: NamedResource
    let versionGroup: NamedResource
}

// MARK: - Espécie

struct Species: Codable {
    let id: Int
    let name: String
    let names: [LocalizedName]
    let genera: [Genus]
    let flavorTextEntries: [FlavorText]
    let evolutionChain: URLResource?
    let generation: NamedResource
    let captureRate: Int
    let baseHappiness: Int?
    let genderRate: Int
    let hatchCounter: Int?
    let isLegendary: Bool
    let isMythical: Bool
    let isBaby: Bool
    let habitat: NamedResource?
    let eggGroups: [NamedResource]
    let varieties: [Variety]
}

struct Genus: Codable, Hashable {
    let genus: String
    let language: NamedResource
}

struct FlavorText: Codable, Hashable {
    let flavorText: String
    let language: NamedResource
    let version: NamedResource?
}

struct Variety: Codable, Hashable {
    let isDefault: Bool
    let pokemon: NamedResource
}

// MARK: - Evolução

struct EvolutionChain: Codable {
    let chain: ChainLink
}

struct ChainLink: Codable, Hashable {
    let species: NamedResource
    let evolvesTo: [ChainLink]
    let evolutionDetails: [EvolutionDetail]
}

struct EvolutionDetail: Codable, Hashable {
    let trigger: NamedResource
    let minLevel: Int?
    let item: NamedResource?
    let heldItem: NamedResource?
    let knownMove: NamedResource?
    let knownMoveType: NamedResource?
    let location: NamedResource?
    let minHappiness: Int?
    let minAffection: Int?
    let minBeauty: Int?
    let timeOfDay: String?
    let gender: Int?
    let needsOverworldRain: Bool?
    let tradeSpecies: NamedResource?
    let turnUpsideDown: Bool?
}

// MARK: - Locais

struct LocationAreaEncounter: Codable, Hashable {
    let locationArea: NamedResource
    let versionDetails: [EncounterVersion]
}

struct EncounterVersion: Codable, Hashable {
    let maxChance: Int
    let version: NamedResource
    let encounterDetails: [EncounterDetail]
}

struct EncounterDetail: Codable, Hashable {
    let minLevel: Int
    let maxLevel: Int
    let chance: Int
    let method: NamedResource
}

// MARK: - Golpes

struct Move: Codable {
    let id: Int
    let name: String
    let accuracy: Int?
    let power: Int?
    let pp: Int?
    let priority: Int?
    let effectChance: Int?
    let type: NamedResource
    let damageClass: NamedResource?
    let generation: NamedResource?
    let names: [LocalizedName]
    let effectEntries: [EffectEntry]
    let flavorTextEntries: [MoveFlavorText]
    let learnedByPokemon: [NamedResource]
}

struct EffectEntry: Codable, Hashable {
    let effect: String
    let shortEffect: String
    let language: NamedResource
}

struct MoveFlavorText: Codable, Hashable {
    let flavorText: String
    let language: NamedResource
    let versionGroup: NamedResource
}

// MARK: - Habilidades

struct Ability: Codable {
    let id: Int
    let name: String
    let names: [LocalizedName]
    let effectEntries: [EffectEntry]
    let flavorTextEntries: [MoveFlavorText]
    let pokemon: [AbilityPokemon]
}

// MARK: - Tipos

struct TypeInfo: Codable {
    let name: String
    let pokemon: [TypePokemon]
    let moves: [NamedResource]
}

struct TypePokemon: Codable, Hashable {
    let slot: Int
    let pokemon: NamedResource
}

// MARK: - Helpers de idioma

extension Array where Element == LocalizedName {
    func localized(fallback: String) -> String {
        Lang.pick(self, language: \.language.name, value: \.name) ?? fallback
    }
}

enum Lang {
    /// Ordem de preferência de idiomas
    static let preferred = ["pt-br", "pt", "en"]

    static func pick<T>(_ items: [T], language: KeyPath<T, String>, value: KeyPath<T, String>) -> String? {
        for lang in preferred {
            if let match = items.last(where: { $0[keyPath: language].lowercased() == lang }) {
                return match[keyPath: value]
            }
        }
        return nil
    }
}

extension String {
    /// "mr-mime" -> "Mr Mime"
    var pretty: String {
        split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// Remove quebras de linha estranhas dos textos da PokéAPI
    var cleanedFlavor: String {
        replacingOccurrences(of: "\u{0C}", with: " ")
            .replacingOccurrences(of: "\u{AD}\n", with: "")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
    }
}

struct AbilityPokemon: Codable, Hashable {
    let isHidden: Bool
    let pokemon: NamedResource
}

// MARK: - Itens

struct Item: Codable {
    let id: Int
    let name: String
    let cost: Int?
    let names: [LocalizedName]
    let category: NamedResource
    let effectEntries: [EffectEntry]
    let flavorTextEntries: [ItemFlavorText]
}

struct ItemFlavorText: Codable, Hashable {
    let text: String
    let language: NamedResource
}

struct ItemCategory: Codable {
    let name: String
    let items: [NamedResource]
}

// MARK: - Pokédex regional

struct PokedexInfo: Codable {
    let name: String
    let pokemonEntries: [PokedexEntry]
}

struct PokedexEntry: Codable, Hashable {
    let entryNumber: Int
    let pokemonSpecies: NamedResource
}

// MARK: - Regiões e locais

struct Region: Codable {
    let name: String
    let locations: [NamedResource]
}

struct Location: Codable {
    let name: String
    let names: [LocalizedName]
    let areas: [NamedResource]
}

struct LocationArea: Codable {
    let name: String
    let pokemonEncounters: [AreaEncounter]
}

struct AreaEncounter: Codable, Hashable {
    let pokemon: NamedResource
    let versionDetails: [EncounterVersion]
}

struct EvolutionChainRef: Codable {
    let id: Int
    let chain: ChainLink
}

struct URLList: Codable {
    let results: [URLResource]
}

/// Usado para /move-damage-class/{nome} e /generation/{n}
struct MovesHolder: Codable {
    let name: String
    let moves: [NamedResource]
}

struct ItemPocket: Codable {
    let name: String
    let categories: [NamedResource]
}
