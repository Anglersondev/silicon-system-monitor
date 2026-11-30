import Cocoa
import OptiStatsCore

/// Memória: uso em destaque com a pressão no cabeçalho, composição, principais apps, gerenciador (otimizador seguro)
/// e, em "Detalhes técnicos", a escala de pressão, as fórmulas, a atividade e o histórico.
final class MemoryPopover: StatPopover {
    private let pressurePill = StatusPillView()
    private let usedValue = NSTextField.label(font: Theme.number(26, weight: .semibold))
    private let usedCaption = NSTextField.label(L("mem.hero.used"), font: Theme.body(12), color: Theme.secondaryText)
    private let usageDetail = Fmt.note("", lines: 2, size: 11)
    private let pressureGauge = PressureGaugeView()
    private let compositionBar = SegmentedBarView(height: 10)
    private let appRow = KeyValueRowView(title: L("mem.app"), dotColor: NSColor.systemBlue)
    private let wiredRow = KeyValueRowView(title: L("mem.wired"), dotColor: NSColor.systemOrange)
    private let compressedRow = KeyValueRowView(title: L("mem.compressed"), dotColor: NSColor.systemPurple)
    private let cachedRow = KeyValueRowView(title: L("mem.cached"), dotColor: NSColor.systemTeal)
    private let freeRow = KeyValueRowView(title: L("mem.free"))
    private let altRow = KeyValueRowView(title: L("mem.altFormula"))
    private let swapInRow = KeyValueRowView(title: L("mem.swapIn"))
    private let swapOutRow = KeyValueRowView(title: L("mem.swapOut"))
    private let compressRow = KeyValueRowView(title: L("mem.compressions"))
    private let chart = LineChartView(height: 56)
    private let appPool = ViewPool<ProcessRowView> { ProcessRowView() }
    private let appNote = Fmt.note()
    private let allProcessesButton = NSButton(title: L("procs.open"), target: nil, action: nil)
    private lazy var optimizer = MemoryOptimizerPanel(env: env)
    private var chartSection: NSStackView!
    private var activitySection: NSStackView!
    private let technicalDetails = NSStackView.vertical(spacing: Theme.sectionSpacing)
    private let detailsToggle = NSButton()

    init(env: AppEnvironment) {
        super.init(env: env, moduleID: "memory", title: L("ram.title"), collectors: [.memory, .processes], kinds: [.memory, .processes])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) não suportado") }

    override var lastDataTimestamp: TimeInterval? { env.store.memory?.timestamp }

    override func headerAccessories() -> [NSView] {
        pressurePill.isHidden = true
        return [pressurePill]
    }

    override func buildBody() {
        pressureGauge.labels = (L("mem.pressure.normal"), L("mem.pressure.attention"), L("mem.pressure.high"))
        let hero = NSStackView.horizontal([usedValue, usedCaption], spacing: 6)
        hero.alignment = .firstBaseline
        body.addFullWidth(makeSection(L("mem.section.usage"), [hero, usageDetail]))
        body.addFullWidth(makeSection(L("mem.section.composition"), [compositionBar, appRow, wiredRow, compressedRow, cachedRow]))
        allProcessesButton.bezelStyle = .rounded
        allProcessesButton.controlSize = .small
        allProcessesButton.target = self
        allProcessesButton.action = #selector(openAllProcesses)
        body.addFullWidth(makeSection(L("mem.section.top"), [appPool.stack, appNote, allProcessesButton]))
        body.addFullWidth(makeSection(L("opt.section"), [optimizer]))
        detailsToggle.setButtonType(.pushOnPushOff)
        detailsToggle.bezelStyle = .disclosure
        detailsToggle.setAccessibilityLabel(L("mem.details"))
        detailsToggle.target = self
        detailsToggle.action = #selector(toggleDetails)
        body.addFullWidth(NSStackView.horizontal([detailsToggle, NSTextField.label(L("mem.details"), font: Theme.caption(11))], spacing: 6))
        technicalDetails.isHidden = true
        body.addFullWidth(technicalDetails)
        technicalDetails.addFullWidth(makeSection(L("mem.section.pressure"), [pressureGauge]))
        technicalDetails.addFullWidth(makeSection(L("mem.section.formulas"), [
            freeRow, Fmt.note(L("mem.formulaNote"), lines: 5, size: 10), altRow]))
        activitySection = makeSection(L("mem.section.activity"), [swapInRow, swapOutRow, compressRow])
        technicalDetails.addFullWidth(activitySection)
        chartSection = makeSection(L("mem.section.history"), [chart])
        technicalDetails.addFullWidth(chartSection)
        chart.fixedRange = 0...100
        altRow.toolTip = L("mem.altFormulaTip")
        optimizer.onLayoutChange = { [weak self] in self?.updatePreferredSize() }
    }

    @objc private func openAllProcesses() { env.openProcessBrowser?() }

    @objc private func toggleDetails() {
        technicalDetails.isHidden = detailsToggle.state != .on
        updatePreferredSize()
    }

    override func render() {
        guard let m = env.store.memory else {
            pressurePill.isHidden = true
            showEmpty(L("mem.empty"))
            return
        }
        showEmpty(nil)
        let band = PressureBand(m.pressure)

        usedValue.setText(Fmt.bytes(m.usedBytes))
        usedValue.setAccessibilityLabel("\(L("mem.used")): \(Fmt.bytes(m.usedBytes)) (\(Fmt.percent(m.usedFraction)))")
        let swap: String
        if let s = m.swap {
            swap = s.totalBytes > 0 ? L("mem.swapValue", Fmt.bytes(s.usedBytes), Fmt.bytes(s.totalBytes)) : Fmt.bytes(s.usedBytes)
        } else {
            swap = Fmt.dash
        }
        usageDetail.setText(L("mem.hero.detail", Fmt.bytes(m.totalBytes), Fmt.bytes(m.availableBytes), swap))

        pressurePill.isHidden = band == .unknown
        pressurePill.text = L("mem.hero.pressure", HomePane.pressureName(band))
        pressurePill.color = Theme.pressureColor(band)

        pressureGauge.band = band
        pressureGauge.setAccessibilityLabel(L("mem.section.pressure"))

        let total = Double(max(1, m.totalBytes))
        compositionBar.segments = [
            .init(fraction: Double(m.appBytes) / total, color: NSColor.systemBlue),
            .init(fraction: Double(m.wiredBytes) / total, color: NSColor.systemOrange),
            .init(fraction: Double(m.compressedBytes) / total, color: NSColor.systemPurple),
            .init(fraction: Double(m.cachedFilesBytes) / total, color: NSColor.systemTeal)
        ]
        appRow.value = Fmt.bytes(m.appBytes)
        wiredRow.value = Fmt.bytes(m.wiredBytes)
        compressedRow.value = Fmt.bytes(m.compressedBytes)
        cachedRow.value = Fmt.bytes(m.cachedFilesBytes)
        freeRow.value = Fmt.bytes(m.freeStrictBytes)
        altRow.value = Fmt.bytes(m.alternativeUsedBytes)

        // Taxas entre fotos recentes (contadores cumulativos → por segundo).
        let history = env.store.memoryHistory
        if history.count >= 2, let rates = MemoryRates.between(history[max(0, history.count - 3)], history[history.count - 1]) {
            swapInRow.value = Fmt.number(rates.swapInsPerSecond, decimals: 1, unit: L("mem.perSecond"))
            swapOutRow.value = Fmt.number(rates.swapOutsPerSecond, decimals: 1, unit: L("mem.perSecond"))
            compressRow.value = Fmt.number(rates.compressionsPerSecond, decimals: 1, unit: L("mem.perSecond"))
            activitySection.isHidden = false
        } else {
            activitySection.isHidden = true
        }

        let series = Fmt.values(env, .memoryUsed)
        chart.lines = [LineChartView.Line(values: series, color: Theme.accent)]
        chartSection.isHidden = series.count < 2

        renderTopApps()
    }

    private func renderTopApps() {
        guard let procs = env.store.processes else {
            appPool.show(0)
            appNote.setText(L("mem.top.waiting"))
            appNote.isHidden = false
            return
        }
        let prefs = env.preferences.current.memory
        let limit = min(15, max(3, prefs.processesShown))
        if prefs.groupByApp {
            let groups = Array(procs.byMemory.prefix(limit))
            let rows = appPool.show(groups.count)
            for (row, g) in zip(rows, groups) {
                let detail = g.processCount > 1 ? L("mem.top.processes", g.processCount) : nil
                row.configure(icon: Fmt.appIcon(path: g.bundlePath), name: g.displayName, detail: detail, value: Fmt.bytes(g.footprintBytes))
            }
            appNote.setText(groups.isEmpty ? L("mem.top.waiting") : L("mem.top.note"))
        } else {
            var flat: [ProcessSample] = []
            for g in procs.byMemory { flat.append(contentsOf: g.members) }
            flat.sort { ($0.footprintBytes ?? 0) > ($1.footprintBytes ?? 0) }
            let top = Array(flat.prefix(limit))
            let rows = appPool.show(top.count)
            for (row, p) in zip(rows, top) {
                row.configure(icon: nil, name: p.name, detail: nil, value: Fmt.bytes(p.footprintBytes))
            }
            appNote.setText(top.isEmpty ? L("mem.top.waiting") : L("mem.top.note"))
        }
        appNote.isHidden = false
        if procs.permissionLimited { appNote.setText(L("pop.permissionLimited")) }
    }
}
