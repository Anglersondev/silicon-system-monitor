import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

/// macOS Debloat oficial (https://github.com/OleksandrKrupko/mac-os-debloat), aberto no Terminal.
///
/// O Silicon System Monitor NÃO contém nem reimplementa o utilitário: apenas abre o Terminal.app com o
/// comando publicado pelo autor. Toda escolha, pedido de senha e alteração acontece dentro do programa
/// oficial, sob controle da pessoa. O comando baixa e executa o conteúdo atual da branch `main` no GitHub.
public enum OfficialDebloat {
    public static let repositoryURL = "https://github.com/OleksandrKrupko/mac-os-debloat"
    public static let scriptURL = "https://raw.githubusercontent.com/OleksandrKrupko/mac-os-debloat/main/debloat"
    /// Exatamente o comando publicado pelo autor. Não alterar (há teste de integridade).
    public static let command = "curl -fsSL https://raw.githubusercontent.com/OleksandrKrupko/mac-os-debloat/main/debloat | python3"
    /// Versões principais do macOS que o projeto oficial documenta. Nas demais ele mesmo emite um aviso.
    public static let documentedMacOSMajors: [Int] = [26, 27]

    public static func isDocumented(macOSMajor: Int) -> Bool { documentedMacOSMajors.contains(macOSMajor) }

    public enum Language: Equatable { case english, portuguese }

    /// Conteúdo FIXO do arquivo `.command` aberto pelo Terminal (nenhum dado externo é interpolado).
    ///
    /// - A primeira ação apaga o próprio arquivo (o shell já o mantém aberto), então nada fica em disco.
    /// - `pipefail` faz a falha do download aparecer no código de saída, sem mudar o comando oficial.
    /// - Ao terminar, espera Return para que o resultado continue visível.
    public static func commandFile(language: Language) -> String {
        let t = texts(language)
        return """
        #!/bin/bash
        # Silicon System Monitor: opens the official macOS Debloat utility in this Terminal window.
        # Project: \(repositoryURL)
        /bin/rm -f -- "$0"
        set -o pipefail
        printf '%s\\n' '\(t.title)'
        printf '%s\\n' '\(t.source)'
        printf '%s\\n' '\(t.control)'
        printf '%s\\n\\n' '\(t.running)'
        \(command)
        status=$?
        printf '\\n%s %s\\n' '\(t.finished)' "$status"
        printf '%s' '\(t.close)'
        read -r _

        """
    }

    private struct Texts { let title, source, control, running, finished, close: String }

    // Sem aspas simples nos textos: eles ficam entre aspas simples no shell.
    private static func texts(_ language: Language) -> Texts {
        switch language {
        case .english:
            return Texts(title: "macOS Debloat (official project by Oleksandr Krupko)",
                         source: "Downloads and runs the current main branch of \(repositoryURL)",
                         control: "Silicon System Monitor only opened this window. Every choice and change happens in the official utility.",
                         running: "Running: \(command)",
                         finished: "macOS Debloat finished. Exit code:",
                         close: "Press Return to close... ")
        case .portuguese:
            return Texts(title: "macOS Debloat (projeto oficial de Oleksandr Krupko)",
                         source: "Baixa e executa a branch main atual de \(repositoryURL)",
                         control: "O Silicon System Monitor apenas abriu esta janela. Todas as escolhas e alterações acontecem no utilitário oficial.",
                         running: "Executando: \(command)",
                         finished: "macOS Debloat terminou. Código de saída:",
                         close: "Pressione Return para fechar... ")
        }
    }
}

/// Grava o `.command` temporário numa pasta privada, de forma segura contra links simbólicos e corridas.
public final class TerminalCommandFileWriter {
    public static let filePrefix = "open-mac-os-debloat-"
    public static let fileExtension = "command"

    public enum WriteError: Error, Equatable {
        case directoryUnavailable(String)
        case insecureDirectory
        case writeFailed(Int32)
    }

    public let directory: URL
    private let makeName: () -> String

    /// `directory` deve ser exclusiva do app (por padrão, dentro de `NSTemporaryDirectory()` do usuário).
    public init(directory: URL, makeName: @escaping () -> String = { UUID().uuidString }) {
        self.directory = directory
        self.makeName = makeName
    }

    public static var defaultDirectory: URL {
        URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("SiliconSystemMonitor-Terminal", isDirectory: true)
    }

    /// Cria o arquivo com O_EXCL | O_NOFOLLOW e permissão 0700 (o Terminal exige o bit de execução).
    public func write(_ contents: String) throws -> URL {
        try prepareDirectory()
        let url = directory.appendingPathComponent(Self.filePrefix + makeName() + "." + Self.fileExtension)
        let fd = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o700)
        guard fd >= 0 else { throw WriteError.writeFailed(errno) }
        let bytes = Array(contents.utf8)
        var written = 0
        var failure: Int32 = 0
        while written < bytes.count {
            let n = bytes[written...].withUnsafeBytes { posixWrite(fd, $0.baseAddress, $0.count) }
            if n < 0 {
                if errno == EINTR { continue }
                failure = errno; break
            }
            written += n
        }
        // umask pode ter removido bits: garante exatamente 0700.
        if failure == 0, fchmod(fd, 0o700) != 0 { failure = errno }
        close(fd)
        if failure != 0 {
            unlink(url.path)
            throw WriteError.writeFailed(failure)
        }
        return url
    }

    /// Apaga um arquivo criado por este gravador (só dentro da pasta, só arquivos comuns, sem seguir links).
    public func remove(_ url: URL) {
        guard url.deletingLastPathComponent().standardizedFileURL.path == directory.standardizedFileURL.path,
              url.lastPathComponent.hasPrefix(Self.filePrefix), url.pathExtension == Self.fileExtension else { return }
        var st = stat()
        guard lstat(url.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG else { return }
        unlink(url.path)
    }

    /// Remove sobras (Terminal não chegou a executar o arquivo) mais antigas que `age` segundos.
    @discardableResult
    public func removeStale(olderThan age: TimeInterval, now: Date = Date()) -> Int {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return 0 }
        var removed = 0
        for name in names where name.hasPrefix(Self.filePrefix) && name.hasSuffix("." + Self.fileExtension) {
            let url = directory.appendingPathComponent(name)
            var st = stat()
            guard lstat(url.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG else { continue }
            #if canImport(Darwin)
            let modified = TimeInterval(st.st_mtimespec.tv_sec)
            #else
            let modified = TimeInterval(st.st_mtim.tv_sec)
            #endif
            guard now.timeIntervalSince1970 - modified >= age else { continue }
            if unlink(url.path) == 0 { removed += 1 }
        }
        return removed
    }

    /// A pasta precisa ser um diretório real (não link), do usuário atual, com permissão 0700.
    private func prepareDirectory() throws {
        let path = directory.path
        if mkdir(path, 0o700) != 0 && errno != EEXIST { throw WriteError.directoryUnavailable(String(cString: strerror(errno))) }
        var st = stat()
        guard lstat(path, &st) == 0 else { throw WriteError.directoryUnavailable(String(cString: strerror(errno))) }
        guard (st.st_mode & S_IFMT) == S_IFDIR, st.st_uid == getuid() else { throw WriteError.insecureDirectory }
        if (st.st_mode & 0o077) != 0, chmod(path, 0o700) != 0 { throw WriteError.insecureDirectory }
    }
}

#if canImport(Darwin)
private let posixWrite = Darwin.write
#else
private let posixWrite = Glibc.write
#endif

/// Abre um arquivo `.command` no Terminal.app. A implementação real usa NSWorkspace.
public protocol TerminalOpening: AnyObject {
    func openInTerminal(_ commandFile: URL, completion: @escaping (Error?) -> Void)
}

/// Fluxo completo: limpa sobras, grava o arquivo fixo, abre no Terminal e apaga o arquivo se a abertura falhar.
public final class DebloatTerminalLauncher {
    public enum LaunchError: Error, Equatable {
        case couldNotWrite(String)
        case couldNotOpen(String)
    }

    /// Sobras com mais de 10 min nunca foram executadas (o próprio script se apaga ao iniciar).
    public static let staleAge: TimeInterval = 600

    private let writer: TerminalCommandFileWriter
    private let opener: TerminalOpening

    public init(writer: TerminalCommandFileWriter, opener: TerminalOpening) {
        self.writer = writer
        self.opener = opener
    }

    public func launch(language: OfficialDebloat.Language, completion: @escaping (Result<URL, LaunchError>) -> Void) {
        writer.removeStale(olderThan: Self.staleAge)
        let url: URL
        do {
            url = try writer.write(OfficialDebloat.commandFile(language: language))
        } catch {
            completion(.failure(.couldNotWrite(String(describing: error))))
            return
        }
        opener.openInTerminal(url) { [writer] error in
            if let error {
                writer.remove(url)
                completion(.failure(.couldNotOpen((error as? LocalizedError)?.errorDescription ?? String(describing: error))))
            } else {
                completion(.success(url))
            }
        }
    }
}
