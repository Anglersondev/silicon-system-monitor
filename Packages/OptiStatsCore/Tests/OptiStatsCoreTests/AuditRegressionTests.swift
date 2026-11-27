import XCTest
@testable import OptiStatsCore

/// Regressões encontradas na auditoria de novembro de 2026 (RELATORIO-AUDITORIA.md).
/// Cada teste reproduz um defeito confirmado no código anterior e falhava antes da correção.
final class AuditSmartBoostTests: XCTestCase {
    private func fan(rpm: Double?, mode: FanMode = .automatic, t: TimeInterval) -> FanReading {
        FanReading(index: 0, rpm: rpm, minRPM: 1200, maxRPM: 6000, mode: mode, timestamp: t)
    }
    private func obs(_ t: TimeInterval, _ fans: [FanReading], thermal: ThermalLevel = .nominal) -> FanObservation {
        FanObservation(timestamp: t, fans: fans, actuatorHealthy: true, thermal: thermal)
    }

    /// Leva o controlador até a sondagem (o automático já foi devolvido ao macOS).
    private func probingController() -> (SmartBoostController, TimeInterval) {
        var cfg = SmartBoostConfig(); cfg.probeEvery = 30; cfg.probeDuration = 10; cfg.minChangeInterval = 5
        let c = SmartBoostController(config: cfg); c.enable()
        var t: TimeInterval = 0
        for _ in 0..<3 { t += 2; _ = c.step(obs(t, [fan(rpm: 2500, t: t)])) }
        var cmds: [FanCommand] = []
        while cmds.first != .restoreAutomatic(reason: "sondagem do comportamento do macOS") {
            t += 5; cmds = c.step(obs(t, [fan(rpm: 6000, mode: .manual, t: t)]))
            if t > 300 { XCTFail("a sondagem não começou"); break }
        }
        guard case .probing = c.state else { XCTFail("\(c.state)"); return (c, t) }
        return (c, t)
    }

    func testProbeNeverReengagesBoostUnderCriticalThermalPressure() {
        let (c, t0) = probingController()
        let t = t0 + 11
        let cmds = c.step(obs(t, [fan(rpm: 2600, t: t)], thermal: .critical))
        XCTAssertFalse(cmds.contains { if case .setTarget = $0 { return true } else { return false } },
                       "pressão térmica crítica não pode voltar ao controle manual: \(cmds)")
        guard case .cooldown = c.state else { return XCTFail("\(c.state)") }
    }

    func testProbeDoesNotTakeOverAFanAnotherControllerPutInManual() {
        let (c, t0) = probingController()
        let t = t0 + 11
        let cmds = c.step(obs(t, [fan(rpm: 4000, mode: .manual, t: t)]))
        XCTAssertTrue(cmds.isEmpty, "\(cmds)")
        XCTAssertEqual(c.state, .faulted(.conflictingController))
    }
}

final class AuditStaleDisplayTests: XCTestCase {
    private func cpuZone(_ v: Double, at t: TimeInterval) -> SensorReading {
        SensorValidator.reading(SensorDescriptor(key: "Tp01", name: "Tp01", kind: .temperature, role: .cpuPerformanceZone,
                                                 source: .smc), raw: v, at: t)
    }

    func testMenuBarTemperatureExpiresWhenCollectorStopsPublishing() {
        let clock = ManualClock(start: 1000)
        let store = MetricsStore(clock: clock)
        store.updateSensors(timestamp: 1000, owner: "temperatures", readings: [cpuZone(55, at: 1000)])
        XCTAssertEqual(store.displayTemperature(id: "derived:avg-cpu")?.held, false)
        clock.advance(by: MetricsStore.maximumDisplayAge + 1)
        XCTAssertNil(store.displayTemperature(id: "derived:avg-cpu"),
                     "leitura antiga não pode aparecer como atual na barra")
    }

    func testMenuBarHidesValuesOfASuspendedCollector() {
        let clock = ManualClock(start: 1000)
        let store = MetricsStore(clock: clock)
        store.publish(memory: memorySnapshot(t: 1000))
        let cfg = WidgetConfig(kind: .ram, enabled: true, label: .short, decimals: 0)
        XCTAssertTrue(MenuBarFormatter.text(kind: .ram, config: cfg, store: store, prefs: Preferences()).isAvailable)
        clock.advance(by: MetricsStore.maximumDisplayAge + 1)
        let stale = MenuBarFormatter.text(kind: .ram, config: cfg, store: store, prefs: Preferences())
        XCTAssertFalse(stale.isAvailable)
        XCTAssertEqual(stale.value, MenuBarFormatter.unavailable)
    }

    func testRecentValuesStayVisibleAtTheSlowestScheduledInterval() {
        let clock = ManualClock(start: 1000)
        let store = MetricsStore(clock: clock)
        store.publish(memory: memorySnapshot(t: 1000))
        clock.advance(by: 120)   // maior intervalo que a política agenda
        let cfg = WidgetConfig(kind: .ram, enabled: true, label: .short, decimals: 0)
        XCTAssertTrue(MenuBarFormatter.text(kind: .ram, config: cfg, store: store, prefs: Preferences()).isAvailable)
    }
}

final class AuditDecoderAndRateTests: XCTestCase {
    func testSignedFixedPointTypesKeepTheirSign() {
        // "sp" = signed fixed point: o bit mais alto é o sinal.
        XCTAssertEqual(SMCDecoder.decode(type: "sp1e", bytes: [0xC0, 0x00])!, -1.0, accuracy: 1e-9)
        XCTAssertEqual(SMCDecoder.decode(type: "sp4b", bytes: [0xF8, 0x00])!, -1.0, accuracy: 1e-9)
        XCTAssertEqual(SMCDecoder.decode(type: "spa5", bytes: [0xFF, 0xE0])!, -1.0, accuracy: 1e-9)
        XCTAssertEqual(SMCDecoder.decode(type: "sp3c", bytes: [0x10, 0x00])!, 1.0, accuracy: 1e-9)
        // "fp" continua sem sinal.
        XCTAssertEqual(SMCDecoder.decode(type: "fpe2", bytes: [0xFF, 0xFC])!, 16383, accuracy: 1e-9)
    }

    func testCPULoadIsPublishedAtTheSlowestScheduledInterval() {
        let calc = CPULoadCalculator()
        XCTAssertNil(calc.update(ticks: [CPUTicks(user: 0, system: 0, idle: 0, nice: 0)], at: 0))
        // Perfil personalizado de 60 s + baixo consumo + pressão térmica séria = 120 s; o despertar chega um pouco depois.
        let load = calc.update(ticks: [CPUTicks(user: 50, system: 0, idle: 50, nice: 0)], at: 120.4)
        XCTAssertNotNil(load)
        XCTAssertEqual(load?.total ?? -1, 0.5, accuracy: 1e-9)
    }

    func testCounterRateAtTheSlowestScheduledInterval() {
        let r = CounterRate()
        XCTAssertNil(r.update(1000, at: 0))
        XCTAssertNotNil(r.update(2000, at: 120.4))
    }
}

final class AuditCleanupSymlinkTests: XCTestCase {
    let home = "/Users/a"

    func testFilesBehindASymlinkedCacheRootAreNeverDeletable() {
        // ~/.cache -> ~/Documents: os filhos "da cache" seriam documentos do usuário.
        let fs = FakeFS()
        fs.links = [home + "/.cache"]
        fs.tree[home + "/.cache"] = [home + "/.cache/Tese.docx"]
        fs.sizes[home + "/.cache/Tese.docx"] = 10 * MiB
        let policy = CleanupPolicy(home: home)
        XCTAssertFalse(policy.canDelete(home + "/.cache/Tese.docx", category: .packageCaches, fs: fs))
        XCTAssertTrue(CleanupScanner(policy: policy, fs: fs).scan(categories: [.packageCaches]).isEmpty)
        let report = CleanupExecutor(policy: policy, fs: fs, trash: { _ in XCTFail("nada pode ir para a Lixeira") })
            .run([CleanupItem(path: home + "/.cache/Tese.docx", category: .packageCaches, bytes: 1)])
        XCTAssertEqual(report.skipped.count, 1)
    }

    func testSymlinkedIntermediateFolderBlocksDeletion() {
        let fs = FakeFS()
        fs.links = [home + "/Library/Caches"]
        XCTAssertFalse(CleanupPolicy(home: home).canDelete(home + "/Library/Caches/com.example", category: .appCaches, fs: fs))
        fs.links = [home + "/Library"]
        XCTAssertFalse(CleanupPolicy(home: home).canDelete(home + "/Library/Logs/x.log", category: .userLogs, fs: fs))
    }

    func testRegularCacheChildStillDeletable() {
        XCTAssertTrue(CleanupPolicy(home: home).canDelete(home + "/Library/Caches/com.example", category: .appCaches, fs: FakeFS()))
    }
}

final class AuditSamplingTests: XCTestCase {
    func testQueuedSuspendIsSkippedWhenDemandReturnsBeforeItRuns() {
        let exec = ManualExecutor()
        let (coord, sched, clock) = makeCoordinator(executor: { _ in exec })
        let temps = FakeCollector(.temperatures)
        coord.register(temps)
        coord.setDemand(consumer: "bar", collector: .temperatures, visibility: .bar)
        sched.fire(clock: clock); exec.runAll()
        XCTAssertEqual(temps.collectCount, 1)
        coord.setDemand(consumer: "bar", collector: .temperatures, visibility: nil)      // enfileira suspensão
        coord.setDemand(consumer: "bar", collector: .temperatures, visibility: .bar)     // demanda volta antes de rodar
        exec.runAll()
        XCTAssertEqual(temps.suspendCount, 0, "não fechar SMC/HID de um coletor que voltou a ser usado")
        XCTAssertNotNil(coord.effectiveInterval(for: .temperatures))
    }

    func testPauseOnlySuspendsCollectorsThatWereActive() {
        let (coord, sched, clock) = makeCoordinator()
        let cpu = FakeCollector(.cpu), gpu = FakeCollector(.gpu)
        coord.register(cpu); coord.register(gpu)
        coord.setDemand(consumer: "bar", collector: .cpu, visibility: .bar)
        sched.fire(clock: clock)
        coord.pause()
        XCTAssertEqual(cpu.suspendCount, 1)
        XCTAssertEqual(gpu.suspendCount, 0, "coletor nunca usado não precisa ser acordado")
        coord.resume(settleDelay: 0)
        sched.fire(clock: clock)
        XCTAssertEqual(cpu.collectCount, 2)
        XCTAssertEqual(gpu.collectCount, 0)
    }
}

final class AuditPreferencesTests: XCTestCase {
    func testCorruptPreferencesArePreservedBeforeFallingBackToDefaults() {
        let storage = InMemoryStorage()
        let garbage = Data([0xFF, 0x00, 0x13])
        storage.set(garbage, forKey: PreferencesStore.storageKey)
        let store = PreferencesStore(storage: storage)
        XCTAssertTrue(store.lastLoadWasRecovery)
        XCTAssertEqual(storage.data(forKey: PreferencesStore.corruptBackupKey), garbage)
        store.update { $0.language = .en }
        XCTAssertEqual(storage.data(forKey: PreferencesStore.corruptBackupKey), garbage, "a cópia não é sobrescrita")
    }
}

final class AuditManualQuitProtectionTests: XCTestCase {
    /// A janela "Todos os processos" usa estas mesmas regras antes de pedir encerramento.
    func testEssentialAndOwnProcessesAreHardBlockedForManualQuit() {
        let policy = ProtectionPolicy(ownBundleIdentifier: "dev.optistats.OptiStats")
        let finder = process(10, "Finder", path: "/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder", bundle: "com.apple.finder")
        let login = process(11, "loginwindow", path: "/System/Library/CoreServices/loginwindow.app/Contents/MacOS/loginwindow")
        let own = process(12, "OptiStats", path: "/Applications/OptiStats.app/Contents/MacOS/OptiStats", bundle: "dev.optistats.OptiStats")
        let cli = process(13, "node", path: "/opt/homebrew/bin/node")
        for sample in [finder, login, own, cli] {
            XCTAssertTrue(policy.blocksManualQuit(sample), sample.name)
        }
        let notes = process(14, "Notes", path: "/System/Applications/Notes.app/Contents/MacOS/Notes", bundle: "com.apple.Notes")
        XCTAssertFalse(policy.blocksManualQuit(notes))
        // Proteção "suave" (navegador) não impede uma escolha explícita na janela de processos.
        let chrome = process(15, "Google Chrome", path: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", bundle: "com.google.Chrome")
        XCTAssertFalse(policy.blocksManualQuit(chrome))
    }
}

final class AuditDebloatSnapshotTests: XCTestCase {
    let date = Date(timeIntervalSince1970: 1_800_000_000)

    func testUnreadableStateAfterApplyKeepsRestoreInformation() {
        // Antes: tabela ilegível depois de aplicar = tudo "falhou" e saía do snapshot, deixando serviços desativados
        // sem como restaurar pelo app.
        let snap = DebloatSnapshot.beforeApplying(targets: ["a", "b"], currentlyDisabled: [], previous: nil, date: date)
        let pruned = snap.prunedAfterApply(targets: ["a", "b"], previous: nil, verifiedDisabled: { _ in nil })
        XCTAssertEqual(pruned.toRestore, ["a", "b"])
    }

    func testConfirmedNotAppliedTargetsLeaveTheSnapshot() {
        let snap = DebloatSnapshot.beforeApplying(targets: ["a", "b"], currentlyDisabled: [], previous: nil, date: date)
        let pruned = snap.prunedAfterApply(targets: ["a", "b"], previous: nil, verifiedDisabled: { $0 == "a" })
        XCTAssertEqual(pruned.toRestore, ["a"])
    }

    func testRestoreNeverReenablesServicesThatWereAlreadyDisabled() {
        let snap = DebloatSnapshot.beforeApplying(targets: ["a"], currentlyDisabled: ["x", "y"], previous: nil, date: date)
        XCTAssertEqual(snap.previouslyDisabled, ["x", "y"])
        XCTAssertEqual(snap.toRestore, ["a"])
        // Segunda operação: "x" continua desativado por terceiros e não entra em `toRestore`.
        let second = DebloatSnapshot.beforeApplying(targets: ["b"], currentlyDisabled: ["a", "x", "y"], previous: snap, date: date)
        XCTAssertEqual(second.toRestore, ["a", "b"])
        XCTAssertFalse(second.toRestore.contains("x"))
    }

    func testServiceReenabledExternallyAndDisabledAgainByTheAppIsRestorable() {
        // "x" estava desativado antes da 1ª operação; alguém o reativou; a 2ª operação do app o desativa.
        let first = DebloatSnapshot.beforeApplying(targets: ["a"], currentlyDisabled: ["x"], previous: nil, date: date)
        let second = DebloatSnapshot.beforeApplying(targets: ["x"], currentlyDisabled: ["a"], previous: first, date: date)
        XCTAssertEqual(second.toRestore, ["a", "x"])
    }

    func testRestoreOnlyClearsWhatWasConfirmedEnabled() {
        let snap = DebloatSnapshot(date: date, previouslyDisabled: ["x"], changed: ["a", "b", "c"])
        let after = snap.prunedAfterRestore(verifiedDisabled: { label in
            switch label { case "a": return false; case "b": return true; default: return nil }
        })
        XCTAssertEqual(after.toRestore, ["b", "c"], "b falhou e c não pôde ser verificado: continuam restauráveis")
    }

    func testSnapshotRoundTripsThroughJSON() throws {
        let snap = DebloatSnapshot.beforeApplying(targets: ["com.apple.a"], currentlyDisabled: ["com.apple.b"], previous: nil, date: date)
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        XCTAssertEqual(try d.decode(DebloatSnapshot.self, from: e.encode(snap)), snap)
        XCTAssertThrowsError(try d.decode(DebloatSnapshot.self, from: Data("{\"date\":".utf8)))
    }
}

// MARK: - P2: energia (Wh) nunca integrada com leituras a cada ≥ 30 s

final class AuditEnergyGapTests: XCTestCase {
    func testOldFixedThirtySecondGapDiscardedEveryEconomySample() {
        // Valor que o coletor usava antes: com amostras a 30,4 s (Economia/Baixo Consumo) tudo vira lacuna.
        let old = EnergyIntegrator(maxGap: 30)
        old.add(watts: 10, at: 0); old.add(watts: 10, at: 30.4); old.add(watts: 10, at: 60.8)
        XCTAssertEqual(old.accumulator.wattHours, 0)
        XCTAssertEqual(old.accumulator.gapCount, 2)
    }

    func testDefaultGapIntegratesUpToTheLongestScheduledInterval() {
        let e = EnergyIntegrator()
        e.add(watts: 10, at: 0); e.add(watts: 10, at: 30.4); e.add(watts: 10, at: 150.8)  // 30,4 s e 120,4 s
        XCTAssertEqual(e.accumulator.wattHours, 10 * 150.8 / 3600, accuracy: 1e-9)
        XCTAssertEqual(e.accumulator.coverage, 1, accuracy: 1e-9)
        XCTAssertEqual(e.accumulator.gapCount, 0)
    }

    func testSuspendStillBreaksIntegration() {
        let e = EnergyIntegrator()
        e.add(watts: 10, at: 0)
        e.markDiscontinuity()               // repouso/pausa: o coletor chama em suspend()
        e.add(watts: 10, at: 100)
        XCTAssertEqual(e.accumulator.wattHours, 0)
    }
}

// MARK: - P3: amostragem retomada na tela de bloqueio ao despertar

final class AuditSessionActivityTests: XCTestCase {
    func testWakeOnLockScreenStaysPausedUntilUnlock() {
        var s = SessionActivityState()
        s.apply(.screenLocked); s.apply(.willSleep)
        XCTAssertFalse(s.shouldSample)
        s.apply(.didWake, lockedNow: true)
        XCTAssertFalse(s.shouldSample, "acordou na tela de bloqueio: continua em pausa")
        s.apply(.screenUnlocked)
        XCTAssertTrue(s.shouldSample)
    }

    func testWakeUnlockedResumes() {
        var s = SessionActivityState()
        s.apply(.willSleep)
        s.apply(.didWake, lockedNow: false)
        XCTAssertTrue(s.shouldSample)
    }

    func testUnknownLockStateNeverKeepsSamplingStuck() {
        var s = SessionActivityState()
        s.apply(.screenLocked); s.apply(.willSleep)
        s.apply(.didWake, lockedNow: nil)   // leitura indisponível
        XCTAssertTrue(s.shouldSample)
    }

    func testUnlockImpliesAwakeEvenIfWakeWasMissed() {
        var s = SessionActivityState()
        s.apply(.willSleep)
        s.apply(.screenUnlocked)
        XCTAssertTrue(s.shouldSample)
    }

    func testOtherEventsDoNotChangeState() {
        var s = SessionActivityState()
        s.apply(.thermalChanged(.serious)); s.apply(.powerSourceChanged(onBattery: true))
        XCTAssertTrue(s.shouldSample)
    }
}
