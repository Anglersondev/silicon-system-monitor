import Cocoa
import OptiStatsCore

/// Abre o macOS Debloat oficial no Terminal.app (sessão real e interativa).
///
/// Por que um arquivo `.command` e não AppleScript: o Terminal executa `.command` numa janela nova com o
/// teclado ligado ao TTY, sem exigir a autorização de Automação do macOS (Apple Events) nem entitlements.
/// O conteúdo é fixo (`OfficialDebloat.commandFile`), gravado em pasta privada 0700, com O_EXCL/O_NOFOLLOW;
/// o script se apaga ao iniciar e sobras não executadas são removidas na próxima abertura.
/// Nada é executado pelo app: não há Process, pipe, sudo nem senha pedida aqui.
final class MacTerminalOpener: TerminalOpening {
    static let terminalBundleID = "com.apple.Terminal"

    enum OpenError: LocalizedError {
        case terminalNotFound
        var errorDescription: String? { L("home.debloat.terminalMissing") }
    }

    func openInTerminal(_ commandFile: URL, completion: @escaping (Error?) -> Void) {
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.terminalBundleID) else {
            completion(OpenError.terminalNotFound)
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true          // Terminal visível e na frente
        configuration.promptsUserIfNeeded = true
        NSWorkspace.shared.open([commandFile], withApplicationAt: terminal, configuration: configuration) { _, error in
            DispatchQueue.main.async { completion(error) }
        }
    }
}

/// Ação "Abrir macOS Debloat no Terminal": explica o que acontece, pede confirmação e abre o Terminal.
enum DebloatTerminalAction {
    private static let launcher = DebloatTerminalLauncher(
        writer: TerminalCommandFileWriter(directory: TerminalCommandFileWriter.defaultDirectory),
        opener: MacTerminalOpener())

    static func run(from window: NSWindow?) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = L("home.debloat.confirmTitle")
        var text = L("home.debloat.confirmText", OfficialDebloat.command)
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        if !OfficialDebloat.isDocumented(macOSMajor: major) {
            text += "\n\n" + L("home.debloat.versionWarning", major)
        }
        alert.informativeText = text
        alert.addButton(withTitle: L("home.debloat.open"))
        alert.addButton(withTitle: L("prefs.cancel"))
        alert.addButton(withTitle: L("home.debloat.project"))
        let handle: (NSApplication.ModalResponse) -> Void = { response in
            switch response {
            case .alertFirstButtonReturn: launch(window: window)
            case .alertThirdButtonReturn:
                if let url = URL(string: OfficialDebloat.repositoryURL) { NSWorkspace.shared.open(url) }
            default: break
            }
        }
        if let window { alert.beginSheetModal(for: window, completionHandler: handle) } else { handle(alert.runModal()) }
    }

    private static func launch(window: NSWindow?) {
        let language: OfficialDebloat.Language = Localizer.shared.locale.identifier.hasPrefix("pt") ? .portuguese : .english
        launcher.launch(language: language) { result in
            guard case .failure(let error) = result else { return }
            let detail: String
            switch error {
            case .couldNotWrite(let d), .couldNotOpen(let d): detail = d
            }
            let failure = NSAlert()
            failure.alertStyle = .warning
            failure.messageText = L("home.debloat.failed")
            failure.informativeText = L("home.debloat.failedDetail", detail, OfficialDebloat.command)
            failure.addButton(withTitle: L("prefs.ok"))
            if let window, window.isVisible { failure.beginSheetModal(for: window, completionHandler: nil) } else { failure.runModal() }
        }
    }
}
