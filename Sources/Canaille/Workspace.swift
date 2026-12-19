import Foundation

/// Les dossiers réels utilisés par l'app.
/// `--bureau <dossier>` remplace le vrai bureau, pour essayer un chantier sans risque.
enum Workspace {
    private static let fakeDesktop: String? = {
        let arguments = CommandLine.arguments
        guard let i = arguments.firstIndex(of: "--bureau"), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }()

    static let support: URL = {
        if let fakeDesktop { return URL(fileURLWithPath: fakeDesktop + ".canaille") }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Canaille", isDirectory: true)
    }()

    static let heist = DesktopHeist(
        desktop: fakeDesktop.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0],
        support: support)

    static func iconPositions() -> [String: [Int]] { fakeDesktop == nil ? FinderIcons.positions() : [:] }

    static func giveBack() -> DesktopHeist.Report {
        heist.restore(reposition: fakeDesktop == nil ? FinderIcons.apply : { _ in })
    }

    /// Une seule instance à la fois : deux ratons se disputeraient le journal.
    static func claim() -> Bool {
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        return open(support.appendingPathComponent("verrou").path, O_CREAT | O_RDWR | O_EXLOCK | O_NONBLOCK | O_CLOEXEC, 0o600) >= 0
    }
}
