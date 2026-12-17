import SwiftUI
import Translation

/// Cache das traduções em disco: cada texto é traduzido uma única vez
@MainActor
final class TranslationCache {
    static let shared = TranslationCache()

    private var dict: [String: String]
    private let url: URL
    private var saveTask: Task<Void, Never>?

    private init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("translations-pt.json")
        if let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            dict = saved
        } else {
            dict = [:]
        }
    }

    func get(_ text: String) -> String? { dict[text] }

    func set(_ text: String, _ translated: String) {
        dict[text] = translated
        // Agrupa as gravações para não escrever no disco a cada texto
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let data = try? JSONEncoder().encode(dict) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}

/// Texto que aparece traduzido para o português (tradução da Apple, no próprio iPhone).
/// No iOS 17 ou com a tradução desligada, mostra o texto original.
struct TranslatedText: View {
    let text: String
    @AppStorage("translateTexts") private var enabled = true
    @State private var translated: String?

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        let shown = Text(enabled ? (translated ?? text) : text)
            .animation(.easeInOut(duration: 0.25), value: translated)
            .onAppear { translated = TranslationCache.shared.get(text) }
            .onChange(of: text) { translated = TranslationCache.shared.get(text) }

        if #available(iOS 18.0, *), enabled {
            shown.modifier(TranslateModifier(text: text, translated: $translated))
        } else {
            shown
        }
    }
}

@available(iOS 18.0, *)
private struct TranslateModifier: ViewModifier {
    let text: String
    @Binding var translated: String?
    @State private var config: TranslationSession.Configuration?

    func body(content: Content) -> some View {
        content
            .translationTask(config) { session in
                let source = text
                let cached = await TranslationCache.shared.get(source)
                guard cached == nil else { return }
                do {
                    let response = try await session.translate(source)
                    let result = response.targetText
                    await MainActor.run {
                        TranslationCache.shared.set(source, result)
                        translated = result
                    }
                } catch {
                    // Sem pacote de idioma ou sem conexão: continua em inglês
                }
            }
            .task(id: text) {
                guard TranslationCache.shared.get(text) == nil, !text.isEmpty else { return }
                if config == nil {
                    config = TranslationSession.Configuration(
                        source: Locale.Language(identifier: "en"),
                        target: Locale.Language(identifier: "pt-BR")
                    )
                } else {
                    config?.invalidate()
                }
            }
    }
}
