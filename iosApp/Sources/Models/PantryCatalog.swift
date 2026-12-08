import Foundation

struct PantryGroup: Identifiable {
    let id: String
    let title: String
    let keys: [String]
}

struct PantryMatch: Identifiable {
    let recipe: Recipe
    let ownedCount: Int
    let missingKeys: [String]
    var id: String { recipe.id }
    var totalCount: Int { ownedCount + missingKeys.count }
    var isComplete: Bool { missingKeys.isEmpty }
}

/// Display names and picker groups for the `pantryKeys` used by the catalog.
enum PantryCatalog {
    static let groups: [PantryGroup] = [
        .init(id: "proteinas", title: "Proteínas", keys: ["ovo", "frango", "carne", "peixe", "camarao", "linguica", "bacon", "presunto", "peru", "tofu"]),
        .init(id: "laticinios", title: "Laticínios", keys: ["queijo", "leite", "manteiga", "iogurte"]),
        .init(id: "hortifruti", title: "Legumes e verduras", keys: ["batata", "batata-doce", "mandioca", "tomate", "cebola", "alho", "cenoura", "pimentao", "abobrinha", "berinjela", "abobora", "brocolis", "couve-flor", "cogumelo", "espinafre", "milho", "repolho", "ervilha", "palmito"]),
        .init(id: "frutas", title: "Frutas", keys: ["limao", "banana", "maca", "laranja", "coco", "abacaxi", "morango"]),
        .init(id: "despensa", title: "Armário e temperos", keys: ["farinha", "azeite", "pao", "arroz", "feijao", "grao-de-bico", "aveia", "fuba", "chocolate", "mel", "acucar", "canela", "paprica", "mostarda", "shoyu", "salsinha", "cebolinha", "alecrim"]),
    ]

    /// Short list offered during onboarding.
    static let starterKeys = ["ovo", "frango", "carne", "queijo", "batata", "tomate", "cebola", "alho", "farinha", "pao", "banana", "chocolate"]

    private static let labels: [String: String] = [
        "abacaxi": "abacaxi", "abobora": "abóbora", "acucar": "açúcar", "agua": "água", "alho-poro": "alho-poró",
        "amendoa": "amêndoa", "brocolis": "brócolis", "cafe": "café", "camarao": "camarão", "couve-de-bruxelas": "couve-de-bruxelas",
        "endivia": "endívia", "feijao": "feijão", "fuba": "fubá", "grao-de-bico": "grão-de-bico", "hortela": "hortelã",
        "limao": "limão", "linguica": "linguiça", "maca": "maçã", "manjericao": "manjericão", "maracuja": "maracujá",
        "melaco": "melaço", "mexilhao": "mexilhão", "oleo": "óleo", "oregano": "orégano", "pao": "pão", "paprica": "páprica",
        "pessego": "pêssego", "pimentao": "pimentão", "tamara": "tâmara", "zaatar": "zátar",
    ]

    static func label(for key: String) -> String {
        let name = labels[key] ?? key
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}
