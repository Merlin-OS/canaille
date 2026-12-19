import AppKit

@main
@MainActor
enum CanailleApp {
    // NSApplication ne retient pas son délégué.
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let arguments = CommandLine.arguments

        if arguments.contains("--selftest") { exit(Tools.selfTest()) }
        if let i = arguments.firstIndex(of: "--render"), i + 1 < arguments.count {
            exit(Tools.render(to: arguments[i + 1]))
        }

        guard Workspace.claim() else {
            print("Canaille tourne déjà. Quitte-la d'abord.")
            exit(1)
        }
        if arguments.contains("--restore") {
            let report = Workspace.giveBack()
            report.problems.forEach { print($0) }
            exit(report.problems.isEmpty ? 0 : 1)
        }

        app.delegate = delegate
        app.run()
    }
}
