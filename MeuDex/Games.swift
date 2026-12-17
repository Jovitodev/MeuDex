import SwiftUI

struct GameVersion: Hashable {
    let id: String      // nome da versão na PokéAPI (ex.: "sword")
    let short: String   // sigla exibida no chip (ex.: "Sw")
    let name: String
    let hex: UInt32

    var color: Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

struct Game: Identifiable, Hashable {
    let id: String              // version group da PokéAPI (ou "national")
    let name: String
    let region: String
    let versions: [GameVersion]
    let pokedexes: [String]

    var isNational: Bool { id == "national" }

    static let national = Game(
        id: "national", name: "Pokédex Nacional", region: "Nacional",
        versions: [GameVersion(id: "national", short: "N", name: "Nacional", hex: 0xE63946)],
        pokedexes: ["national"]
    )

    private static func v(_ id: String, _ short: String, _ name: String, _ hex: UInt32) -> GameVersion {
        GameVersion(id: id, short: short, name: name, hex: hex)
    }

    static let all: [Game] = [
        national,
        Game(id: "scarlet-violet", name: "Scarlet / Violet", region: "Paldea",
             versions: [v("scarlet", "S", "Scarlet", 0xF34134), v("violet", "V", "Violet", 0x8334B7)],
             pokedexes: ["paldea", "kitakami", "blueberry"]),
        Game(id: "legends-arceus", name: "Legends: Arceus", region: "Hisui",
             versions: [v("legends-arceus", "LA", "Legends: Arceus", 0x36597B)],
             pokedexes: ["hisui"]),
        Game(id: "brilliant-diamond-and-shining-pearl", name: "Brilliant Diamond / Shining Pearl", region: "Sinnoh",
             versions: [v("brilliant-diamond", "BD", "Brilliant Diamond", 0x44BAE5), v("shining-pearl", "SP", "Shining Pearl", 0xDA7D99)],
             pokedexes: ["original-sinnoh"]),
        Game(id: "sword-shield", name: "Sword / Shield", region: "Galar",
             versions: [v("sword", "Sw", "Sword", 0x00A1E9), v("shield", "Sh", "Shield", 0xBF004F)],
             pokedexes: ["galar", "isle-of-armor", "crown-tundra"]),
        Game(id: "lets-go-pikachu-lets-go-eevee", name: "Let's Go Pikachu / Eevee", region: "Kanto",
             versions: [v("lets-go-pikachu", "LP", "Let's Go Pikachu", 0xF5DA26), v("lets-go-eevee", "LE", "Let's Go Eevee", 0xD4924B)],
             pokedexes: ["letsgo-kanto"]),
        Game(id: "ultra-sun-ultra-moon", name: "Ultra Sun / Ultra Moon", region: "Alola",
             versions: [v("ultra-sun", "US", "Ultra Sun", 0xE95B2B), v("ultra-moon", "UM", "Ultra Moon", 0x226DB5)],
             pokedexes: ["updated-alola"]),
        Game(id: "sun-moon", name: "Sun / Moon", region: "Alola",
             versions: [v("sun", "Su", "Sun", 0xF1912B), v("moon", "Mo", "Moon", 0x5599CA)],
             pokedexes: ["original-alola"]),
        Game(id: "omega-ruby-alpha-sapphire", name: "Omega Ruby / Alpha Sapphire", region: "Hoenn",
             versions: [v("omega-ruby", "OR", "Omega Ruby", 0xCF3025), v("alpha-sapphire", "AS", "Alpha Sapphire", 0x1768D1)],
             pokedexes: ["updated-hoenn"]),
        Game(id: "x-y", name: "X / Y", region: "Kalos",
             versions: [v("x", "X", "X", 0x025DA6), v("y", "Y", "Y", 0xEA1A3E)],
             pokedexes: ["kalos-central", "kalos-coastal", "kalos-mountain"]),
        Game(id: "black-2-white-2", name: "Black 2 / White 2", region: "Unova",
             versions: [v("black-2", "B2", "Black 2", 0x424B50), v("white-2", "W2", "White 2", 0xC0C0C0)],
             pokedexes: ["updated-unova"]),
        Game(id: "black-white", name: "Black / White", region: "Unova",
             versions: [v("black", "B", "Black", 0x444444), v("white", "W", "White", 0xBBBBBB)],
             pokedexes: ["original-unova"]),
        Game(id: "heartgold-soulsilver", name: "HeartGold / SoulSilver", region: "Johto",
             versions: [v("heartgold", "HG", "HeartGold", 0xE8B502), v("soulsilver", "SS", "SoulSilver", 0xAAB9CF)],
             pokedexes: ["updated-johto"]),
        Game(id: "platinum", name: "Platinum", region: "Sinnoh",
             versions: [v("platinum", "Pt", "Platinum", 0x999999)],
             pokedexes: ["extended-sinnoh"]),
        Game(id: "diamond-pearl", name: "Diamond / Pearl", region: "Sinnoh",
             versions: [v("diamond", "D", "Diamond", 0x90BEED), v("pearl", "P", "Pearl", 0xDD7CB1)],
             pokedexes: ["original-sinnoh"]),
        Game(id: "firered-leafgreen", name: "FireRed / LeafGreen", region: "Kanto",
             versions: [v("firered", "FR", "FireRed", 0xF15C01), v("leafgreen", "LG", "LeafGreen", 0x9FDC00)],
             pokedexes: ["kanto"]),
        Game(id: "emerald", name: "Emerald", region: "Hoenn",
             versions: [v("emerald", "E", "Emerald", 0x00A000)],
             pokedexes: ["hoenn"]),
        Game(id: "ruby-sapphire", name: "Ruby / Sapphire", region: "Hoenn",
             versions: [v("ruby", "R", "Ruby", 0xCD2236), v("sapphire", "S", "Sapphire", 0x3D51A7)],
             pokedexes: ["hoenn"]),
        Game(id: "crystal", name: "Crystal", region: "Johto",
             versions: [v("crystal", "C", "Crystal", 0x3D7DCA)],
             pokedexes: ["original-johto"]),
        Game(id: "gold-silver", name: "Gold / Silver", region: "Johto",
             versions: [v("gold", "G", "Gold", 0xDAA520), v("silver", "S", "Silver", 0xC0C0C0)],
             pokedexes: ["original-johto"]),
        Game(id: "yellow", name: "Yellow", region: "Kanto",
             versions: [v("yellow", "Y", "Yellow", 0xFFD733)],
             pokedexes: ["kanto"]),
        Game(id: "red-blue", name: "Red / Blue", region: "Kanto",
             versions: [v("red", "R", "Red", 0xDA3914), v("blue", "B", "Blue", 0x2E50D8)],
             pokedexes: ["kanto"]),
    ]
}
