import Foundation
import UIKit

/// Cliente da PokéAPI (https://pokeapi.co) com cache em disco.
/// Tudo que for aberto uma vez fica disponível offline.
final class API {
    static let shared = API()
    static let base = "https://pokeapi.co/api/v2"

    let session: URLSession
    private let decoder: JSONDecoder

    private init() {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(
            memoryCapacity: 64 * 1024 * 1024,
            diskCapacity: 1024 * 1024 * 1024
        )
        // Dados da PokéAPI são estáticos: usa o cache sempre que existir
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)

        decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
    }

    func get<T: Decodable>(_ type: T.Type, url: String) async throws -> T {
        guard let u = URL(string: url) else { throw URLError(.badURL) }
        let (data, response) = try await session.data(from: u)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return try decoder.decode(T.self, from: data)
    }

    func get<T: Decodable>(_ type: T.Type, path: String) async throws -> T {
        try await get(type, url: "\(API.base)/\(path)")
    }

    // MARK: Atalhos

    func pokemon(_ id: Int) async throws -> Pokemon { try await get(Pokemon.self, path: "pokemon/\(id)") }
    func species(_ id: Int) async throws -> Species { try await get(Species.self, path: "pokemon-species/\(id)") }
    func encounters(_ id: Int) async throws -> [LocationAreaEncounter] {
        try await get([LocationAreaEncounter].self, path: "pokemon/\(id)/encounters")
    }
    func move(_ name: String) async throws -> Move { try await get(Move.self, path: "move/\(name)") }
    func ability(_ name: String) async throws -> Ability { try await get(Ability.self, path: "ability/\(name)") }
}

// MARK: - Imagens

enum Sprites {
    static let root = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon"

    static func artwork(_ id: Int, shiny: Bool = false) -> URL? {
        URL(string: "\(root)/other/official-artwork/\(shiny ? "shiny/" : "")\(id).png")
    }

    static func icon(_ id: Int) -> URL? {
        URL(string: "\(root)/\(id).png")
    }
}

actor ImageLoader {
    static let shared = ImageLoader()
    private let memory = NSCache<NSURL, UIImage>()

    func load(_ url: URL) async -> UIImage? {
        if let cached = memory.object(forKey: url as NSURL) { return cached }
        guard let result = try? await API.shared.session.data(from: url),
              let image = UIImage(data: result.0) else { return nil }
        memory.setObject(image, forKey: url as NSURL)
        return image
    }
}
