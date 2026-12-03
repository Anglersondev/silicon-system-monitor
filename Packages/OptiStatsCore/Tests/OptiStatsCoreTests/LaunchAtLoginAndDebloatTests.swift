import XCTest
@testable import OptiStatsCore
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

// Nenhum teste aqui toca em launchd, SMAppService, SMC ou no Terminal: tudo usa dublês e pastas temporárias.

// MARK: - Iniciar com o macOS

private final class FakeLoginService: LaunchAtLoginService {
    struct Failure: LocalizedError { let errorDescription: String? }

    var status: LaunchAtLoginStatus
    var statusAfterRegister: LaunchAtLoginStatus = .enabled
    var statusAfterUnregister: LaunchAtLoginStatus = .notRegistered
    var registerError: Error?
    var unregisterError: Error?
    private(set) var registerCalls = 0
    private(set) var unregisterCalls = 0
    private(set) var settingsOpened = 0

    init(_ status: LaunchAtLoginStatus) { self.status = status }

    func register() throws {
        registerCalls += 1
        status = statusAfterRegister
        if let registerError { throw registerError }
    }

    func unregister() throws {
        unregisterCalls += 1
        status = statusAfterUnregister
        if let unregisterError { throw unregisterError }
    }

    func openSystemSettingsLoginItems() { settingsOpened += 1 }
}

final class LaunchAtLoginTests: XCTestCase {
    func testStatusRegistrationCoversApprovalPending() {
        XCTAssertTrue(LaunchAtLoginStatus.enabled.isRegistered)
        XCTAssertTrue(LaunchAtLoginStatus.requiresApproval.isRegistered, "aguardando aprovação não é desativado")
        XCTAssertFalse(LaunchAtLoginStatus.notRegistered.isRegistered)
        XCTAssertFalse(LaunchAtLoginStatus.notFound.isRegistered)
    }

    func testEnableRegistersAndConfirmsByReadingStatus() {
        let service = FakeLoginService(.notRegistered)
        let outcome = LaunchAtLoginController(service: service).setEnabled(true)
        XCTAssertEqual(outcome, .enabled)
        XCTAssertTrue(outcome.registered)
        XCTAssertEqual(service.registerCalls, 1)
    }

    func testEnableAlreadyEnabledDoesNothing() {
        let service = FakeLoginService(.enabled)
        XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(true), .enabled)
        XCTAssertEqual(service.registerCalls, 0)
    }

    func testEnableThatNeedsApprovalIsReportedAsPendingNotDisabled() {
        let service = FakeLoginService(.notRegistered)
        service.statusAfterRegister = .requiresApproval
        let outcome = LaunchAtLoginController(service: service).setEnabled(true)
        XCTAssertEqual(outcome, .needsApproval)
        XCTAssertTrue(outcome.registered, "a preferência continua ligada enquanto aguarda aprovação")
    }

    func testRegisterErrorWithApprovalPendingIsNotAFailure() {
        let service = FakeLoginService(.notRegistered)
        service.statusAfterRegister = .requiresApproval
        service.registerError = FakeLoginService.Failure(errorDescription: "Operation not permitted")
        XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(true), .needsApproval)
    }

    func testEnableWhilePendingApprovalDoesNotRegisterAgain() {
        let service = FakeLoginService(.requiresApproval)
        XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(true), .needsApproval)
        XCTAssertEqual(service.registerCalls, 0)
    }

    func testRegisterFailureKeepsPreferenceOff() {
        let service = FakeLoginService(.notRegistered)
        service.statusAfterRegister = .notRegistered
        service.registerError = FakeLoginService.Failure(errorDescription: "denied")
        let outcome = LaunchAtLoginController(service: service).setEnabled(true)
        XCTAssertEqual(outcome, .failed(message: "denied", status: .notRegistered))
        XCTAssertFalse(outcome.registered)
    }

    func testAppNotFoundIsReported() {
        let service = FakeLoginService(.notRegistered)
        service.statusAfterRegister = .notFound
        let outcome = LaunchAtLoginController(service: service).setEnabled(true)
        XCTAssertEqual(outcome, .notFound)
        XCTAssertFalse(outcome.registered)
    }

    func testDisableUnregistersEnabledItem() {
        let service = FakeLoginService(.enabled)
        XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(false), .disabled)
        XCTAssertEqual(service.unregisterCalls, 1)
    }

    /// Antes: só `.enabled` era desregistrado; um item aguardando aprovação ficava registrado para sempre.
    func testDisableAlsoRemovesItemWaitingForApproval() {
        let service = FakeLoginService(.requiresApproval)
        XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(false), .disabled)
        XCTAssertEqual(service.unregisterCalls, 1)
        XCTAssertEqual(service.status, .notRegistered)
    }

    func testDisableWhenNothingIsRegisteredDoesNotCallUnregister() {
        for status in [LaunchAtLoginStatus.notRegistered, .notFound] {
            let service = FakeLoginService(status)
            XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(false), .disabled)
            XCTAssertEqual(service.unregisterCalls, 0)
        }
    }

    func testUnregisterFailureIsReportedWithRealState() {
        let service = FakeLoginService(.enabled)
        service.statusAfterUnregister = .enabled
        service.unregisterError = FakeLoginService.Failure(errorDescription: "busy")
        let outcome = LaunchAtLoginController(service: service).setEnabled(false)
        XCTAssertEqual(outcome, .failed(message: "busy", status: .enabled))
        XCTAssertTrue(outcome.registered, "a preferência deve continuar refletindo o registro que ficou")
    }

    func testUnregisterErrorButItemGoneCountsAsDisabled() {
        let service = FakeLoginService(.enabled)
        service.unregisterError = FakeLoginService.Failure(errorDescription: "already removed")
        XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(false), .disabled)
    }

    func testUnregisterWithoutErrorButStillRegisteredIsAFailure() {
        let service = FakeLoginService(.enabled)
        service.statusAfterUnregister = .enabled
        XCTAssertEqual(LaunchAtLoginController(service: service).setEnabled(false), .failed(message: "", status: .enabled))
    }

    /// Regressão de `try? setLaunchAtLogin(false)`: restaurar os padrões com falha ao desregistrar deixava a
    /// preferência "desligada" enquanto o app continuava abrindo com o macOS.
    func testResetWithUnregisterFailureKeepsPreferenceInSyncAndReportsIt() {
        let store = PreferencesStore(storage: InMemoryStorage())
        store.update { $0.launchAtLogin = true; $0.monitoringMode = .full }
        let service = FakeLoginService(.enabled)
        service.statusAfterUnregister = .enabled
        service.unregisterError = FakeLoginService.Failure(errorDescription: "busy")
        let outcome = LaunchAtLoginController(service: service).resetPreferences(store)
        XCTAssertEqual(outcome, .failed(message: "busy", status: .enabled))
        XCTAssertTrue(store.current.launchAtLogin)
        XCTAssertEqual(store.current.monitoringMode, Preferences().monitoringMode, "o resto volta ao padrão")
    }

    func testResetUnregistersAndDefaultsToOff() {
        let store = PreferencesStore(storage: InMemoryStorage())
        store.update { $0.launchAtLogin = true }
        let service = FakeLoginService(.enabled)
        XCTAssertEqual(LaunchAtLoginController(service: service).resetPreferences(store), .disabled)
        XCTAssertFalse(store.current.launchAtLogin)
        XCTAssertEqual(service.status, .notRegistered)
    }

    func testFreshInstallDefaultsToOff() {
        XCTAssertFalse(Preferences().launchAtLogin)
        XCTAssertFalse(PreferencesStore(storage: InMemoryStorage()).current.launchAtLogin)
    }

    func testPreferenceFollowsRealStatus() {
        // Removido nos Ajustes do Sistema (ou app movido/atualizado sem registro): a preferência desliga.
        XCTAssertEqual(LaunchAtLoginController.reconciledPreference(stored: true, status: .notRegistered), false)
        XCTAssertEqual(LaunchAtLoginController.reconciledPreference(stored: true, status: .notFound), false)
        // Registrado fora do app ou aguardando aprovação: a preferência liga.
        XCTAssertEqual(LaunchAtLoginController.reconciledPreference(stored: false, status: .requiresApproval), true)
        XCTAssertEqual(LaunchAtLoginController.reconciledPreference(stored: false, status: .enabled), true)
        // Já sincronizada: nada a gravar.
        XCTAssertNil(LaunchAtLoginController.reconciledPreference(stored: true, status: .enabled))
        XCTAssertNil(LaunchAtLoginController.reconciledPreference(stored: false, status: .notRegistered))
    }

    func testOpenSettingsIsForwarded() {
        let service = FakeLoginService(.requiresApproval)
        LaunchAtLoginController(service: service).openSystemSettings()
        XCTAssertEqual(service.settingsOpened, 1)
    }
}

// MARK: - macOS Debloat oficial no Terminal

final class OfficialDebloatCommandTests: XCTestCase {
    func testCommandIsExactlyTheOneThePublisherDocuments() {
        XCTAssertEqual(OfficialDebloat.command,
                       "curl -fsSL https://raw.githubusercontent.com/OleksandrKrupko/mac-os-debloat/main/debloat | python3")
        XCTAssertEqual(OfficialDebloat.scriptURL,
                       "https://raw.githubusercontent.com/OleksandrKrupko/mac-os-debloat/main/debloat")
        XCTAssertEqual(OfficialDebloat.repositoryURL, "https://github.com/OleksandrKrupko/mac-os-debloat")
        XCTAssertEqual(OfficialDebloat.command, "curl -fsSL \(OfficialDebloat.scriptURL) | python3")
    }

    func testCommandFileRunsOnlyTheOfficialCommand() {
        for language in [OfficialDebloat.Language.english, .portuguese] {
            let script = OfficialDebloat.commandFile(language: language)
            let lines = script.components(separatedBy: "\n")
            XCTAssertEqual(lines.first, "#!/bin/bash")
            XCTAssertEqual(lines.filter { $0 == OfficialDebloat.command }.count, 1, "o comando oficial aparece uma vez, sozinho na linha")
            // Nenhuma outra execução: sem sudo, sem outro download, sem outro interpretador.
            let executable = lines.filter { !$0.hasPrefix("#") && !$0.hasPrefix("printf ") }
            XCTAssertFalse(executable.contains { $0.contains("sudo") })
            XCTAssertEqual(executable.filter { $0.contains("curl") || $0.contains("python") }, [OfficialDebloat.command])
            XCTAssertTrue(lines.contains("/bin/rm -f -- \"$0\""), "o arquivo temporário se apaga ao iniciar")
            XCTAssertTrue(lines.contains("read -r _"), "a janela espera Return para continuar visível")
            for line in lines where line.hasPrefix("printf ") {
                XCTAssertEqual(line.filter { $0 == "'" }.count % 2, 0, "aspas simples balanceadas: \(line)")
            }
        }
    }

    func testCommandFileIsFixedText() {
        XCTAssertEqual(OfficialDebloat.commandFile(language: .english), OfficialDebloat.commandFile(language: .english))
        XCTAssertNotEqual(OfficialDebloat.commandFile(language: .english), OfficialDebloat.commandFile(language: .portuguese))
    }

    func testCommandFileIsValidBashSyntax() throws {
        let bash = "/bin/bash"
        guard FileManager.default.isExecutableFile(atPath: bash) else { throw XCTSkip("bash indisponível") }
        for language in [OfficialDebloat.Language.english, .portuguese] {
            let dir = try makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let file = dir.appendingPathComponent("check.command")
            try OfficialDebloat.commandFile(language: language).write(to: file, atomically: true, encoding: .utf8)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: bash)
            p.arguments = ["-n", file.path]   // só verifica a sintaxe; nada é executado
            try p.run()
            p.waitUntilExit()
            XCTAssertEqual(p.terminationStatus, 0)
        }
    }

    func testDocumentedVersionsAreOnly26And27() {
        XCTAssertTrue(OfficialDebloat.isDocumented(macOSMajor: 26))
        XCTAssertTrue(OfficialDebloat.isDocumented(macOSMajor: 27))
        for major in [13, 14, 15, 28] { XCTAssertFalse(OfficialDebloat.isDocumented(macOSMajor: major)) }
    }
}

final class TerminalCommandFileWriterTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws { root = try makeTempDir() }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func testWritesPrivateExecutableFile() throws {
        let writer = TerminalCommandFileWriter(directory: root.appendingPathComponent("term"))
        let url = try writer.write("#!/bin/bash\necho ok\n")
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "#!/bin/bash\necho ok\n")
        XCTAssertTrue(url.lastPathComponent.hasPrefix(TerminalCommandFileWriter.filePrefix))
        XCTAssertEqual(url.pathExtension, "command")
        XCTAssertEqual(mode(url.path), 0o700)
        XCTAssertEqual(mode(writer.directory.path), 0o700)
    }

    func testRefusesSymlinkedDirectory() throws {
        let real = root.appendingPathComponent("elsewhere")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        let link = root.appendingPathComponent("term")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let writer = TerminalCommandFileWriter(directory: link)
        XCTAssertThrowsError(try writer.write("x")) { XCTAssertEqual($0 as? TerminalCommandFileWriter.WriteError, .insecureDirectory) }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: real.path), [])
    }

    func testNeverFollowsOrOverwritesAPlantedFile() throws {
        let dir = root.appendingPathComponent("term")
        let writer = TerminalCommandFileWriter(directory: dir, makeName: { "fixed" })
        _ = try writer.write("first")
        let victim = root.appendingPathComponent("victim")
        try "keep".write(to: victim, atomically: true, encoding: .utf8)
        let planted = dir.appendingPathComponent(TerminalCommandFileWriter.filePrefix + "fixed.command")
        try FileManager.default.removeItem(at: planted)
        try FileManager.default.createSymbolicLink(at: planted, withDestinationURL: victim)
        XCTAssertThrowsError(try writer.write("second"))
        XCTAssertEqual(try String(contentsOf: victim, encoding: .utf8), "keep")
    }

    func testRemoveOnlyTouchesItsOwnFiles() throws {
        let writer = TerminalCommandFileWriter(directory: root.appendingPathComponent("term"))
        let url = try writer.write("x")
        let outside = root.appendingPathComponent(TerminalCommandFileWriter.filePrefix + "outside.command")
        try "y".write(to: outside, atomically: true, encoding: .utf8)
        writer.remove(outside)
        XCTAssertTrue(FileManager.default.fileExists(atPath: outside.path))
        writer.remove(url)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testRemoveStaleKeepsRecentAndUnrelatedFiles() throws {
        let writer = TerminalCommandFileWriter(directory: root.appendingPathComponent("term"))
        let old = try writer.write("old")
        let recent = try writer.write("recent")
        let unrelated = writer.directory.appendingPathComponent("notes.txt")
        try "z".write(to: unrelated, atomically: true, encoding: .utf8)
        let past = Date().addingTimeInterval(-3600)
        try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: old.path)
        try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: unrelated.path)
        XCTAssertEqual(writer.removeStale(olderThan: 600), 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: old.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: recent.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: unrelated.path))
    }
}

private final class FakeTerminal: TerminalOpening {
    struct Failure: LocalizedError { var errorDescription: String? { "Terminal refused" } }
    var error: Error?
    private(set) var opened: [URL] = []
    private(set) var contentsAtOpen: [String] = []
    func openInTerminal(_ commandFile: URL, completion: @escaping (Error?) -> Void) {
        opened.append(commandFile)
        contentsAtOpen.append((try? String(contentsOf: commandFile, encoding: .utf8)) ?? "")
        completion(error)
    }
}

final class DebloatTerminalLauncherTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws { root = try makeTempDir() }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func testLaunchOpensTheFixedScriptInTerminal() {
        let terminal = FakeTerminal()
        let launcher = DebloatTerminalLauncher(writer: TerminalCommandFileWriter(directory: root.appendingPathComponent("t")),
                                               opener: terminal)
        var result: Result<URL, DebloatTerminalLauncher.LaunchError>?
        launcher.launch(language: .portuguese) { result = $0 }
        guard case .success(let url)? = result else { return XCTFail("esperava sucesso") }
        XCTAssertEqual(terminal.opened, [url])
        XCTAssertEqual(terminal.contentsAtOpen, [OfficialDebloat.commandFile(language: .portuguese)])
    }

    func testOpenFailureRemovesTheTemporaryFile() {
        let terminal = FakeTerminal()
        terminal.error = FakeTerminal.Failure()
        let writer = TerminalCommandFileWriter(directory: root.appendingPathComponent("t"))
        var result: Result<URL, DebloatTerminalLauncher.LaunchError>?
        DebloatTerminalLauncher(writer: writer, opener: terminal).launch(language: .english) { result = $0 }
        XCTAssertEqual(result.flatMap { if case .failure(let e) = $0 { return e } else { return nil } },
                       .couldNotOpen("Terminal refused"))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: writer.directory.path), [])
    }

    func testWriteFailureNeverOpensTerminal() throws {
        let blocked = root.appendingPathComponent("t")
        try "not a directory".write(to: blocked, atomically: true, encoding: .utf8)
        let terminal = FakeTerminal()
        var result: Result<URL, DebloatTerminalLauncher.LaunchError>?
        DebloatTerminalLauncher(writer: TerminalCommandFileWriter(directory: blocked), opener: terminal)
            .launch(language: .english) { result = $0 }
        if case .failure(.couldNotWrite)? = result {} else { XCTFail("esperava couldNotWrite") }
        XCTAssertTrue(terminal.opened.isEmpty)
    }
}

// MARK: - Remoção do Debloat interno (consistência do repositório)

final class InternalDebloatRemovalTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent()   // OptiStatsCoreTests
            .deletingLastPathComponent().deletingLastPathComponent()  // Tests, OptiStatsCore
            .deletingLastPathComponent().deletingLastPathComponent()  // Packages, raiz
    }

    func testInternalManagerFilesAreGone() throws {
        let app = repoRoot.appendingPathComponent("App/OptiStats")
        guard FileManager.default.fileExists(atPath: app.path) else { throw XCTSkip("fontes do app ausentes") }
        for path in ["App/OptiStats/Maintenance/DebloatPane.swift", "App/OptiStats/Maintenance/DebloatSupport.swift",
                     "App/OptiStats/Resources/debloat-catalog.txt", "App/OptiStats/Resources/en.lproj/Debloat.strings",
                     "App/OptiStats/Resources/pt-BR.lproj/Debloat.strings",
                     "Packages/OptiStatsCore/Sources/OptiStatsCore/Debloat"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: repoRoot.appendingPathComponent(path).path), path)
        }
    }

    func testNoSourceStillManagesServicesOrEmbedsTheScript() throws {
        let app = repoRoot.appendingPathComponent("App/OptiStats")
        guard FileManager.default.fileExists(atPath: app.path) else { throw XCTSkip("fontes do app ausentes") }
        let forbidden = ["DebloatPane", "DebloatSnapshot", "UpstreamCatalog", "ServiceCatalog", "print-disabled",
                         "runAsAdmin", "EMBEDDED_LABELS", "reopen_tty_stdin"]
        var hits: [String] = []
        for dir in ["App", "Packages/OptiStatsCore/Sources", "Helper"] {
            let base = repoRoot.appendingPathComponent(dir)
            let files = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil)?
                .compactMap { $0 as? URL }.filter { ["swift", "strings", "txt", "py"].contains($0.pathExtension) } ?? []
            for file in files {
                let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
                for word in forbidden where text.contains(word) { hits.append("\(file.lastPathComponent): \(word)") }
            }
        }
        XCTAssertEqual(hits, [])
    }

    func testOnlyOneDefinitionOfTheOfficialCommand() throws {
        let sources = repoRoot.appendingPathComponent("App")
        guard FileManager.default.fileExists(atPath: sources.path) else { throw XCTSkip("fontes do app ausentes") }
        var count = 0
        for dir in ["App", "Packages/OptiStatsCore/Sources"] {
            let files = FileManager.default.enumerator(at: repoRoot.appendingPathComponent(dir), includingPropertiesForKeys: nil)?
                .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
            for file in files {
                let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
                count += text.components(separatedBy: "raw.githubusercontent.com/OleksandrKrupko").count - 1
            }
        }
        XCTAssertEqual(count, 2, "scriptURL e command, ambos em OfficialDebloat.swift")
    }
}

// MARK: - Contadores e cache de amostras

final class SampleCacheTests: XCTestCase {
    func testSessionTotalSurvivesCounterReset() {
        var t = SessionCounterTotal()
        XCTAssertEqual(t.update(1_000), 0)
        XCTAssertEqual(t.update(1_500), 500)
        // Interface recriada: o contador do kernel recomeça.
        XCTAssertEqual(t.update(200), 700, "antes ficava em 0 até passar da linha de base antiga")
        XCTAssertEqual(t.update(300), 800)
    }

    func testThrottleReusesValueUntilKeyChangesOrAges() {
        var throttle = KeyedThrottle<[String], Int>(maxAge: 30)
        var computed = 0
        func read(_ key: [String], _ now: TimeInterval) -> Int { throttle.value(key: key, now: now) { computed += 1; return computed } }
        XCTAssertEqual(read(["/"], 0), 1)
        XCTAssertEqual(read(["/"], 10), 1)
        XCTAssertEqual(read(["/", "/Volumes/USB"], 11), 2, "volume montado invalida o cache na hora")
        XCTAssertEqual(read(["/", "/Volumes/USB"], 41), 3, "idade máxima")
        throttle.invalidate()
        XCTAssertEqual(read(["/", "/Volumes/USB"], 42), 4)
        XCTAssertEqual(read(["/", "/Volumes/USB"], 5), 5, "relógio voltou (repouso): recalcula")
    }
}

// MARK: - Apoio

private func makeTempDir() throws -> URL {
    let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("ssm-tests-" + UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func mode(_ path: String) -> mode_t {
    var st = stat()
    guard lstat(path, &st) == 0 else { return 0 }
    return st.st_mode & 0o777
}
