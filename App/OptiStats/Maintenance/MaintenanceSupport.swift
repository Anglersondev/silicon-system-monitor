import Cocoa
import OptiStatsCore

/// Execução de ferramentas do sistema (sem shell, sem sudo). Chamar SEMPRE fora da main.
enum SystemTool {
    struct Result { let status: Int32; let out: String; let err: String }
    private final class ErrorOutput {
        var data = Data()
    }

    static func run(_ path: String, _ args: [String]) -> Result {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let outPipe = Pipe(), errPipe = Pipe()
        p.standardOutput = outPipe
        p.standardError = errPipe
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return Result(status: -1, out: "", err: String(describing: error)) }
        // Drenar os dois pipes em paralelo: stderr cheio não pode bloquear o processo
        // enquanto esperamos o fim de stdout (por exemplo durante diagnóstico ou manutenção).
        let errorOutput = ErrorOutput()
        let readers = DispatchGroup()
        readers.enter()
        DispatchQueue.global(qos: .utility).async {
            errorOutput.data = errPipe.fileHandleForReading.readDataToEndOfFile()
            readers.leave()
        }
        let out = outPipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        readers.wait()
        return Result(status: p.terminationStatus,
                      out: String(data: out, encoding: .utf8) ?? "",
                      err: String(data: errorOutput.data, encoding: .utf8) ?? "")
    }
}

/// Utilidades de interface compartilhadas pelas abas.
enum MaintUI {
    static func revealInFinder(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    /// Linha "[conteúdo à esquerda] ..... [direita]".
    static func spread(_ left: NSView, _ right: [NSView]) -> NSStackView {
        let spacer = NSView(); spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        left.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return NSStackView.horizontal([left, spacer] + right, spacing: 8)
    }

    static func sizeLabel(_ text: String) -> NSTextField {
        let f = NSTextField.label(text, font: Theme.number(12, weight: .medium), alignment: .right)
        f.setContentHuggingPriority(.required, for: .horizontal)
        return f
    }

    /// Alerta de confirmação destrutiva: primeiro botão = ação; segundo = cancelar. true se confirmou a ação.
    static func confirm(window: NSWindow?, title: String, text: String, action: String, accessory: NSView? = nil,
                        _ done: @escaping (Bool) -> Void) {
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = title
        a.informativeText = text
        let b = a.addButton(withTitle: action)
        b.hasDestructiveAction = true
        a.addButton(withTitle: L("prefs.cancel"))
        a.accessoryView = accessory
        if let w = window {
            a.beginSheetModal(for: w) { done($0 == .alertFirstButtonReturn) }
        } else {
            done(a.runModal() == .alertFirstButtonReturn)
        }
    }

    static func inform(window: NSWindow?, title: String, text: String) {
        let a = NSAlert()
        a.alertStyle = .informational
        a.messageText = title
        a.informativeText = text
        a.addButton(withTitle: L("prefs.ok"))
        if let w = window { a.beginSheetModal(for: w, completionHandler: nil) } else { a.runModal() }
    }
}
