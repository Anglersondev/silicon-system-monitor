import XCTest
@testable import OptiStatsCore

/// Regras da tela Início (avisos, volume principal, resumo de série).
final class HomeSummaryTests: XCTestCase {
    private let gib: UInt64 = 1 << 30

    private func volume(_ id: String, name: String = "Macintosh HD", total: UInt64, available: UInt64,
                        onInternal: Bool = true, removable: Bool = false) -> VolumeInfo {
        VolumeInfo(id: id, name: name, totalBytes: total, availableBytes: available, isInternal: onInternal, isRemovable: removable)
    }

    private func battery(present: Bool = true, health: Double?) -> BatterySnapshot {
        BatterySnapshot(timestamp: 1, isPresent: present, percent: 70, isCharging: false, onAC: false, minutesRemaining: nil,
                        cycleCount: 300, healthPercent: health, temperatureC: nil, voltageV: nil, amperageA: nil)
    }

    func testNoAlertsWhenEverythingIsHealthyOrUnknown() {
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: nil, battery: nil), [])
        let disk = volume("/", total: 1000 * gib, available: 400 * gib)
        XCTAssertEqual(HomeSummary.alerts(pressure: .normal, thermal: .fair, volume: disk, battery: battery(health: 95)), [])
    }

    func testMemoryPressureAlertOnlyForAttentionOrHigh() {
        XCTAssertEqual(HomeSummary.alerts(pressure: .warning, thermal: nil, volume: nil, battery: nil), [.memoryPressure(.attention)])
        XCTAssertEqual(HomeSummary.alerts(pressure: .critical, thermal: nil, volume: nil, battery: nil), [.memoryPressure(.high)])
    }

    func testThermalAlertStartsAtSerious() {
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: .fair, volume: nil, battery: nil), [])
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: .serious, volume: nil, battery: nil), [.thermal(.serious)])
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: .critical, volume: nil, battery: nil), [.thermal(.critical)])
    }

    func testLowDiskThresholdIsClampedBetweenTenAndThirtyGiB() {
        XCTAssertEqual(HomeSummary.lowDiskThreshold(totalBytes: 128 * gib), 10 * gib)
        XCTAssertEqual(HomeSummary.lowDiskThreshold(totalBytes: 400 * gib), 20 * gib)
        XCTAssertEqual(HomeSummary.lowDiskThreshold(totalBytes: 4000 * gib), 30 * gib)
    }

    func testLowDiskAlertUsesTheThreshold() {
        let ok = volume("/", total: 500 * gib, available: 26 * gib)        // limite: 25 GiB
        let low = volume("/", total: 500 * gib, available: 24 * gib)
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: ok, battery: nil), [])
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: low, battery: nil),
                       [.lowDisk(volumeName: "Macintosh HD", availableBytes: 24 * gib)])
        let empty = volume("/", total: 0, available: 0)
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: empty, battery: nil), [], "volume sem tamanho não gera aviso")
    }

    func testBatteryHealthAlertIgnoresMissingOrAbsentBattery() {
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: nil, battery: battery(health: 79)), [.batteryHealth(percent: 79)])
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: nil, battery: battery(health: 80)), [])
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: nil, battery: battery(health: nil)), [])
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: nil, battery: battery(present: false, health: 50)), [])
        XCTAssertEqual(HomeSummary.alerts(pressure: nil, thermal: nil, volume: nil, battery: battery(health: 0)), [], "0 % é leitura inválida")
    }

    func testAlertsKeepAFixedOrder() {
        let low = volume("/", total: 256 * gib, available: 2 * gib)
        let alerts = HomeSummary.alerts(pressure: .critical, thermal: .serious, volume: low, battery: battery(health: 70))
        XCTAssertEqual(alerts, [.memoryPressure(.high), .thermal(.serious),
                                .lowDisk(volumeName: "Macintosh HD", availableBytes: 2 * gib), .batteryHealth(percent: 70)])
    }

    func testPrimaryVolumePrefersBootThenDataThenInternal() {
        let external = volume("/Volumes/Backup", name: "Backup", total: 2000 * gib, available: 10 * gib, onInternal: false, removable: true)
        let data = volume("/System/Volumes/Data", name: "Data", total: 500 * gib, available: 100 * gib)
        let boot = volume("/", total: 500 * gib, available: 100 * gib)
        let other = volume("/Volumes/Work", name: "Work", total: 1000 * gib, available: 500 * gib)
        XCTAssertEqual(HomeSummary.primaryVolume([external, data, boot])?.id, "/")
        XCTAssertEqual(HomeSummary.primaryVolume([external, other, data])?.id, "/System/Volumes/Data")
        XCTAssertEqual(HomeSummary.primaryVolume([external, other])?.id, "/Volumes/Work")
        XCTAssertEqual(HomeSummary.primaryVolume([external])?.id, "/Volumes/Backup")
        XCTAssertNil(HomeSummary.primaryVolume([]))
    }

    func testSummarizeIgnoresNonFiniteValues() {
        XCTAssertNil(HomeSummary.summarize([]))
        XCTAssertNil(HomeSummary.summarize([.nan, .infinity]))
        let s = HomeSummary.summarize([10, 30, .nan, 20])
        XCTAssertEqual(s?.average ?? -1, 20, accuracy: 1e-9)
        XCTAssertEqual(s?.peak ?? -1, 30, accuracy: 1e-9)
    }
}
