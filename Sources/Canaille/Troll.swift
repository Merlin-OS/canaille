import Foundation

/// Une bêtise du raton. Pour en ajouter une : créer un fichier dans `Trolls/`,
/// puis l'inscrire dans `TrollCatalog.all`.
@MainActor
protocol Troll: AnyObject {
    /// Appelé à chaque image. Renvoie `true` quand la bêtise est terminée.
    func update(_ stage: Stage, dt: Double) -> Bool
    /// Appelé à la fin, y compris si la bêtise est interrompue.
    func finish(_ stage: Stage)
}

extension Troll {
    func finish(_ stage: Stage) {}
}

struct TrollEntry {
    let id: String
    let title: String
    /// Poids dans le tirage au sort.
    let weight: Int
    let make: @MainActor () -> Troll
}

@MainActor
enum TrollCatalog {
    static let mouseID = "souris"

    static let all: [TrollEntry] = [
        TrollEntry(id: "boue", title: "Mettre de la boue partout", weight: 3) { MudTroll() },
        TrollEntry(id: "mot", title: "Apporter un petit mot", weight: 3) { DeliveryTroll(.note) },
        TrollEntry(id: "maj", title: "Fausse mise à jour du raton", weight: 1) { DeliveryTroll(.update) },
        TrollEntry(id: "poubelle", title: "Renverser une poubelle", weight: 2) { BinTroll() },
        TrollEntry(id: mouseID, title: "Voler la souris", weight: 2) { MouseTroll() },
    ]

    static func random(allowMouse: Bool) -> Troll {
        let pool = all.filter { allowMouse || $0.id != mouseID }
            .flatMap { Array(repeating: $0, count: $0.weight) }
        return pool.randomElement()!.make()
    }
}
