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
