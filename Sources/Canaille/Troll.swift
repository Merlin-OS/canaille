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
    /// Réglage qui l'autorise au hasard ; `nil` : toujours autorisée.
    var permission: String?
    let make: @MainActor () -> Troll
}

@MainActor
enum TrollCatalog {
    static let mousePermission = "volDeSouris"
    static let desktopPermission = "volDuBureau"
    static let desktopID = "chantier"
    static let typePermission = "clavierAutorise"
    static let typeID = "texte"

    static let all: [TrollEntry] = [
        TrollEntry(id: "boue", title: "Mettre de la boue partout", weight: 3) { MudTroll() },
        TrollEntry(id: "mot", title: "Apporter un petit mot", weight: 3) { DeliveryTroll(.note) },
        TrollEntry(id: "maj", title: "Fausse mise à jour du raton", weight: 1) { DeliveryTroll(.update) },
        TrollEntry(id: "poubelle", title: "Renverser une poubelle", weight: 2) { BinTroll() },
        TrollEntry(id: "souris", title: "Voler la souris", weight: 2, permission: mousePermission) { MouseTroll() },
        TrollEntry(id: "compagne", title: "Aller chercher sa compagne", weight: 2) { MateTroll() },
        TrollEntry(id: "sieste", title: "Faire la sieste", weight: 2) { NapTroll() },
        TrollEntry(id: "peinture", title: "Peindre le bureau en couleurs", weight: 1) { PaintTroll() },
        TrollEntry(id: "fenetre", title: "Voler une fenêtre", weight: 1) { WindowTroll() },
        TrollEntry(id: typeID, title: "Taper des bêtises au clavier", weight: 1, permission: typePermission) { TypeTroll() },
        TrollEntry(id: desktopID, title: "Chantier : embarquer tout le bureau", weight: 1, permission: desktopPermission) { ConstructionTroll() },
    ]

    static func random(isAllowed: (String) -> Bool) -> Troll {
        let pool = all.filter { $0.permission.map(isAllowed) ?? true }
            .flatMap { Array(repeating: $0, count: $0.weight) }
        return pool.randomElement()!.make()
    }
}
