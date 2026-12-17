import SwiftUI

enum PokeType {
    static let all = [
        "normal", "fire", "water", "electric", "grass", "ice", "fighting", "poison", "ground",
        "flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy",
    ]

    static func name(_ type: String) -> String {
        [
            "normal": "Normal", "fire": "Fogo", "water": "Água", "electric": "Elétrico",
            "grass": "Planta", "ice": "Gelo", "fighting": "Lutador", "poison": "Venenoso",
            "ground": "Terrestre", "flying": "Voador", "psychic": "Psíquico", "bug": "Inseto",
            "rock": "Pedra", "ghost": "Fantasma", "dragon": "Dragão", "dark": "Sombrio",
            "steel": "Aço", "fairy": "Fada",
        ][type] ?? type.pretty
    }

    static func color(_ type: String) -> Color {
        let hex: UInt32 = [
            "normal": 0x9FA19F, "fire": 0xE62829, "water": 0x2980EF, "electric": 0xFAC000,
            "grass": 0x3FA129, "ice": 0x3DCEF3, "fighting": 0xFF8000, "poison": 0x9141CB,
            "ground": 0x915121, "flying": 0x81B9EF, "psychic": 0xEF4179, "bug": 0x91A119,
            "rock": 0xAFA981, "ghost": 0x704170, "dragon": 0x5060E1, "dark": 0x624D4E,
            "steel": 0x60A1B8, "fairy": 0xEF70EF,
        ][type] ?? 0x888888
        return Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// Tabela de eficácia (Geração 6+): atacante -> defensor -> multiplicador.
    /// Pares ausentes valem 1x.
    static let chart: [String: [String: Double]] = [
        "normal": ["rock": 0.5, "ghost": 0, "steel": 0.5],
        "fire": ["fire": 0.5, "water": 0.5, "grass": 2, "ice": 2, "bug": 2, "rock": 0.5, "dragon": 0.5, "steel": 2],
        "water": ["fire": 2, "water": 0.5, "grass": 0.5, "ground": 2, "rock": 2, "dragon": 0.5],
        "electric": ["water": 2, "electric": 0.5, "grass": 0.5, "ground": 0, "flying": 2, "dragon": 0.5],
        "grass": ["fire": 0.5, "water": 2, "grass": 0.5, "poison": 0.5, "ground": 2, "flying": 0.5, "bug": 0.5, "rock": 2, "dragon": 0.5, "steel": 0.5],
        "ice": ["fire": 0.5, "water": 0.5, "grass": 2, "ice": 0.5, "ground": 2, "flying": 2, "dragon": 2, "steel": 0.5],
        "fighting": ["normal": 2, "ice": 2, "poison": 0.5, "flying": 0.5, "psychic": 0.5, "bug": 0.5, "rock": 2, "ghost": 0, "dark": 2, "steel": 2, "fairy": 0.5],
        "poison": ["grass": 2, "poison": 0.5, "ground": 0.5, "rock": 0.5, "ghost": 0.5, "steel": 0, "fairy": 2],
        "ground": ["fire": 2, "electric": 2, "grass": 0.5, "poison": 2, "flying": 0, "bug": 0.5, "rock": 2, "steel": 2],
        "flying": ["electric": 0.5, "grass": 2, "fighting": 2, "bug": 2, "rock": 0.5, "steel": 0.5],
        "psychic": ["fighting": 2, "poison": 2, "psychic": 0.5, "dark": 0, "steel": 0.5],
        "bug": ["fire": 0.5, "grass": 2, "fighting": 0.5, "poison": 0.5, "flying": 0.5, "psychic": 2, "ghost": 0.5, "dark": 2, "steel": 0.5, "fairy": 0.5],
        "rock": ["fire": 2, "ice": 2, "fighting": 0.5, "ground": 0.5, "flying": 2, "bug": 2, "steel": 0.5],
        "ghost": ["normal": 0, "psychic": 2, "ghost": 2, "dark": 0.5],
        "dragon": ["dragon": 2, "steel": 0.5, "fairy": 0],
        "dark": ["fighting": 0.5, "psychic": 2, "ghost": 2, "dark": 0.5, "fairy": 0.5],
        "steel": ["fire": 0.5, "water": 0.5, "electric": 0.5, "ice": 2, "rock": 2, "steel": 0.5, "fairy": 2],
        "fairy": ["fire": 0.5, "fighting": 2, "poison": 0.5, "dragon": 2, "dark": 2, "steel": 0.5],
    ]

    static func multiplier(attack: String, defense: [String]) -> Double {
        defense.reduce(1.0) { $0 * (chart[attack]?[$1] ?? 1) }
    }

    /// Multiplicador de dano recebido por cada tipo atacante
    static func defensiveProfile(_ defense: [String]) -> [(type: String, value: Double)] {
        all.map { (type: $0, value: multiplier(attack: $0, defense: defense)) }
    }
}

enum Generation: Int, CaseIterable, Identifiable {
    case g1 = 1, g2, g3, g4, g5, g6, g7, g8, g9
    var id: Int { rawValue }

    var range: ClosedRange<Int> {
        switch self {
        case .g1: 1...151
        case .g2: 152...251
        case .g3: 252...386
        case .g4: 387...493
        case .g5: 494...649
        case .g6: 650...721
        case .g7: 722...809
        case .g8: 810...905
        case .g9: 906...1025
        }
    }

    var title: String {
        let regions = ["Kanto", "Johto", "Hoenn", "Sinnoh", "Unova", "Kalos", "Alola", "Galar", "Paldea"]
        return "Geração \(rawValue) · \(regions[rawValue - 1])"
    }
}

enum Labels {
    static func stat(_ name: String) -> String {
        [
            "hp": "PS", "attack": "Ataque", "defense": "Defesa",
            "special-attack": "At. Esp.", "special-defense": "Def. Esp.", "speed": "Velocidade",
        ][name] ?? name.pretty
    }

    static func damageClass(_ name: String) -> String {
        ["physical": "Físico", "special": "Especial", "status": "Status"][name] ?? name.pretty
    }

    static func learnMethod(_ name: String) -> String {
        [
            "level-up": "Por nível", "machine": "TM / TR", "egg": "Ovo", "tutor": "Tutor",
        ][name] ?? name.pretty
    }

    static func encounterMethod(_ name: String) -> String {
        [
            "walk": "Grama / caverna", "surf": "Surfando", "old-rod": "Vara velha",
            "good-rod": "Vara boa", "super-rod": "Super vara", "rock-smash": "Quebra-pedra",
            "headbutt": "Cabeçada", "gift": "Presente", "only-one": "Único",
        ][name] ?? name.pretty
    }

    static func multiplier(_ value: Double) -> String {
        switch value {
        case 0: "0×"
        case 0.25: "¼×"
        case 0.5: "½×"
        default: "\(Int(value))×"
        }
    }

    static func number(_ id: Int) -> String {
        String(format: "#%04d", id)
    }
}
