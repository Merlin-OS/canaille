import Foundation

/// Range le contenu du bureau dans un dossier verrouillé, et sait tout remettre en place.
///
/// Règles : un journal est écrit sur le disque avant le premier déplacement, rien n'est jamais
/// écrasé, et seul un dossier vide est supprimé. Après un plantage, le lancement suivant rend tout.
final class DesktopHeist {
    struct Journal: Codable {
        var folder: String
        /// Position des icônes dans le Finder (origine en haut à gauche).
        var positions: [String: [Int]]
    }

    struct Report { var restored = 0; var problems: [String] = [] }

    enum Failure: Error { case alreadyActive, cannotCreateFolder }

    static let folderNames = [
        "Propriété du raton 🦝", "Butin (pas touche)", "Rien à voir ici", "Tes affaires (plus maintenant)",
        "NE PAS OUVRIR ça mord", "Zone 51 du raton", "Poubelle de luxe", "Chantier interdit au public",
    ]

    let desktop: URL
    private let journalURL: URL

    init(desktop: URL, support: URL) {
        self.desktop = desktop
        journalURL = support.appendingPathComponent("bureau.json")
    }

    var isActive: Bool { FileManager.default.fileExists(atPath: journalURL.path) }

    private func journal() throws -> Journal {
        try JSONDecoder().decode(Journal.self, from: Data(contentsOf: journalURL))
    }

    private static func exists(_ url: URL) -> Bool {
        var info = stat()
        // Seul ENOENT prouve l'absence : un accès refusé ne veut pas dire « disparu ».
        return lstat(url.path, &info) == 0 || errno != ENOENT
    }

    private static func moveWithoutOverwriting(_ from: URL, _ to: URL) -> Bool {
        renamex_np(from.path, to.path, UInt32(RENAME_EXCL)) == 0
    }

    /// Ce qui est visible sur le bureau, sauf ce qui contient l'app en cours d'exécution.
    func items() throws -> [URL] {
        let app = Bundle.main.bundleURL.resolvingSymlinksInPath().path + "/"
        let folder = isActive ? try journal().folder : nil
        return try FileManager.default.contentsOfDirectory(at: desktop, includingPropertiesForKeys: nil,
                                                           options: [.skipsHiddenFiles])
            .filter { !app.hasPrefix($0.resolvingSymlinksInPath().path + "/") && $0.lastPathComponent != folder }
    }

    func begin(positions: [String: [Int]]) throws {
        guard !isActive else { throw Failure.alreadyActive }
        let base = Self.folderNames.randomElement()!
        var name = base, n = 2
        while Self.exists(desktop.appendingPathComponent(name)) { name = "\(base) \(n)"; n += 1 }
        try FileManager.default.createDirectory(at: journalURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(Journal(folder: name, positions: positions)).write(to: journalURL, options: .atomic)
        guard mkdir(desktop.appendingPathComponent(name).path, 0o700) == 0 else {
            try? FileManager.default.removeItem(at: journalURL)
            throw Failure.cannotCreateFolder
        }
    }

    var folder: URL? { (try? journal()).map { desktop.appendingPathComponent($0.folder) } }

    @discardableResult
    func take(_ item: URL) -> Bool {
        guard let folder else { return false }
        return Self.moveWithoutOverwriting(item, folder.appendingPathComponent(item.lastPathComponent))
    }

    /// Plus moyen de l'ouvrir, ni de le mettre à la corbeille par erreur.
    func lock() {
        guard let folder else { return }
        chmod(folder.path, 0)
        chflags(folder.path, UInt32(UF_IMMUTABLE))
    }

    private func unlock(_ folder: URL) {
        chflags(folder.path, 0)
        chmod(folder.path, 0o700)
    }

    /// Remet tout à sa place. `reposition` reçoit les positions d'icônes à rétablir.
    func restore(reposition: ([String: [Int]]) -> Void = { _ in }) -> Report {
        var report = Report()
        guard isActive else { return report }
        guard let journal = try? journal() else {
            report.problems.append("Journal illisible : \(journalURL.path)")
            return report
        }
        let folder = desktop.appendingPathComponent(journal.folder)
        guard Self.exists(folder) else {
            try? FileManager.default.removeItem(at: journalURL)
            return report
        }
        unlock(folder)
        let contents: [URL]
        do { contents = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) } catch {
            lock()
            report.problems.append("Dossier inaccessible : \(folder.path)")
            return report
        }
        for item in contents where item.lastPathComponent != ".DS_Store" {
            if Self.moveWithoutOverwriting(item, desktop.appendingPathComponent(item.lastPathComponent)) {
                report.restored += 1
                continue
            }
            // Un fichier du même nom est apparu entre-temps : on garde les deux.
            let ext = item.pathExtension, stem = item.deletingPathExtension().lastPathComponent
            let moved = (1...99).contains { n in
                let name = "\(stem) (rendu par le raton \(n))" + (ext.isEmpty ? "" : ".\(ext)")
                return Self.moveWithoutOverwriting(item, desktop.appendingPathComponent(name))
            }
            if moved { report.restored += 1 } else { report.problems.append("Pas pu rendre : \(item.path)") }
        }
        if !journal.positions.isEmpty && report.restored > 0 { reposition(journal.positions) }
        if report.problems.isEmpty {
            unlink(folder.appendingPathComponent(".DS_Store").path)
            // rmdir refuse un dossier non vide : rien ne peut être perdu ici.
            if rmdir(folder.path) != 0 { report.problems.append("Dossier pas vide : \(folder.path)") }
        }
        if report.problems.isEmpty { try? FileManager.default.removeItem(at: journalURL) }
        return report
    }
}
