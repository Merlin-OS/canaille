import AppKit

/// Lit et rétablit la position des icônes du bureau, via le Finder (autorisation « Automatisation »).
/// Sans autorisation, les fichiers reviennent quand même, mais le Finder choisit leur place.
enum FinderIcons {
    private static func run(_ source: String) -> NSAppleEventDescriptor? {
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        return error == nil ? result : nil
    }

    static func positions() -> [String: [Int]] {
        guard let result = run("""
            with timeout of 60 seconds
                tell application "Finder" to return {name of every item of desktop, desktop position of every item of desktop}
            end timeout
            """), result.numberOfItems == 2,
            let names = result.atIndex(1), let points = result.atIndex(2),
            names.numberOfItems == points.numberOfItems, names.numberOfItems > 0 else { return [:] }
        var positions: [String: [Int]] = [:]
        for i in 1...names.numberOfItems {
            guard let name = names.atIndex(i)?.stringValue, let p = points.atIndex(i), p.numberOfItems == 2 else { continue }
            // Le Finder écrit « / » là où le disque écrit « : ».
            let key = name.replacingOccurrences(of: "/", with: ":").precomposedStringWithCanonicalMapping
            positions[key] = [Int(p.atIndex(1)!.int32Value), Int(p.atIndex(2)!.int32Value)]
        }
        return positions
    }

    static func apply(_ positions: [String: [Int]]) {
        let lines = positions.filter { $0.value.count == 2 }.map { name, p -> String in
            let quoted = name.replacingOccurrences(of: ":", with: "/")
                .replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            return "try\nset desktop position of item \"\(quoted)\" of desktop to {\(p[0]), \(p[1])}\nend try"
        }
        // Le Finder met un instant à voir revenir les fichiers.
        _ = run("with timeout of 10 seconds\ntell application \"Finder\"\ndelay 1\n\(lines.joined(separator: "\n"))\nend tell\nend timeout")
    }
}
