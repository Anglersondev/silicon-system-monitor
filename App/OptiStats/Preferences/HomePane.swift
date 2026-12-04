import Cocoa
import OptiStatsCore

/// Tela Início: resumo do Mac com o que o app já coleta, avisos e atalhos para as outras telas.
///
/// Leveza (mesmas regras das outras abas):
/// - Nenhum timer e nenhum coletor novo. A demanda existe só com a aba visível e a janela não encoberta,
///   e usa o ritmo da barra de menus (`.bar`), não o ritmo mais rápido dos painéis.
/// - As views são criadas em `build()`; `render()` só troca valores.
/// - Redesenha quando o `MetricsStore` avisa que chegou dado novo, agrupando os avisos em 0,25 s.
final class HomePane: PrefsPaneViewController {
    enum Destination { case memoryOptimizer, loginItems, processes }

    /// Ligado pela janela de Preferências: troca de aba ou abre o painel certo.
    var onNavigate: ((Destination) -> Void)?

    private static let consumer = "prefs.home"
    private static let baseCollectors: [CollectorID] = [.cpu, .gpu, .memory, .disk, .battery, .temperatures]
    private static let kinds: [MetricKind] = [.cpu, .gpu, .memory, .disk, .battery, .sensors, .power]
    /// Largura útil aproximada do card de avisos (para a quebra de linha dos textos).
    private static let attentionTextWidth: CGFloat = 190

    private let cpuCard = HomeStatCard(symbol: "cpu", title: L("home.card.cpu"))
    private let memoryCard = HomeStatCard(symbol: "memorychip", title: L("home.card.memory"))
    private let diskCard = HomeStatCard(symbol: "internaldrive", title: L("home.card.disk"))
    private let energyCard = HomeStatCard(symbol: "battery.75percent", title: L("home.card.battery"))

    private let chart = LineChartView(height: 120)
    private let chartTitle = NSTextField.label(font: Theme.title(13))
    private let chartSummary = NSTextField.label(font: Theme.body(11), color: Theme.secondaryText)
    private let chartStart = NSTextField.label(font: Theme.body(10), color: Theme.secondaryText)
    private let chartEnd = NSTextField.label(L("home.chart.now"), font: Theme.body(10), color: Theme.secondaryText)
    private var seriesTarget: ActionTarget?
    private var showGPU = false

    private let attentionList = NSStackView.vertical(spacing: 12)
    private var shownAlerts: [HomeAlert]?
    private var alertTargets: [ActionTarget] = []

    private var tokens: [SubscriptionToken] = []
    private var paneVisible = false
    private var demanding = false
    private var wantsPower = false
    private var renderScheduled = false
    private var occlusionObserver: NSObjectProtocol?

    override var paneTitle: String { L("home.title") }
    override var symbolName: String { "house" }

    // MARK: Montagem

    override func build() {
        shownAlerts = nil
        alertTargets.removeAll()
        addNote(L("home.intro"))
        addNote(machineLine())

        let cards = NSStackView.horizontal([cpuCard.view, memoryCard.view, diskCard.view, energyCard.view], spacing: 10)
        cards.distribution = .fillEqually
        cards.alignment = .top
        for card in [cpuCard.view, diskCard.view, energyCard.view] {
            card.heightAnchor.constraint(equalTo: memoryCard.view.heightAnchor).isActive = true
        }
        stack.setCustomSpacing(16, after: stack.arrangedSubviews.last ?? cards)
        stack.addFullWidth(cards)
        stack.setCustomSpacing(12, after: cards)

        let chartCard = makeChartCard()
        let attentionCard = PanelSectionView()
        attentionCard.spacing = 10
        attentionCard.addFullWidth(NSTextField.label(L("home.attention.title"), font: Theme.title(13)))
        attentionCard.addFullWidth(attentionList)
        let row = NSStackView.horizontal([chartCard, attentionCard], spacing: 10)
        row.alignment = .top
        row.distribution = .fill
        attentionCard.widthAnchor.constraint(equalTo: chartCard.widthAnchor, multiplier: 0.6).isActive = true
        let sameHeight = attentionCard.heightAnchor.constraint(equalTo: chartCard.heightAnchor)
        sameHeight.priority = .defaultHigh
        sameHeight.isActive = true
        stack.addFullWidth(row)
        stack.setCustomSpacing(20, after: row)

        let header = NSStackView.horizontal([NSTextField.label(L("home.actions.title"), font: Theme.title(13)),
                                             NSTextField.label(L("home.actions.note"), font: Theme.body(11), color: Theme.secondaryText)],
                                            spacing: 10)
        header.alignment = .firstBaseline
        stack.addFullWidth(header)
        let tiles = actionTiles()
        for chunk in stride(from: 0, to: tiles.count, by: 3) {
            let line = NSStackView.horizontal(Array(tiles[chunk..<min(chunk + 3, tiles.count)]), spacing: 10)
            line.distribution = .fillEqually
            stack.addFullWidth(line)
        }

        updateChartLabels()
        render()
    }

    private func makeChartCard() -> PanelSectionView {
        let card = PanelSectionView()
        card.spacing = 8
        let target = ActionTarget { [weak self] c in
            guard let self, let seg = c as? NSSegmentedControl else { return }
            self.showGPU = seg.selectedSegment == 1
            self.updateChartLabels()
            self.render()
        }
        seriesTarget = target
        let picker = NSSegmentedControl(labels: [L("home.chart.cpu"), L("home.chart.gpu")], trackingMode: .selectOne,
                                        target: target, action: #selector(ActionTarget.fire(_:)))
        picker.selectedSegment = showGPU ? 1 : 0
        picker.controlSize = .small
        picker.setAccessibilityLabel(L("home.chart.series"))
        picker.translatesAutoresizingMaskIntoConstraints = false
        chartTitle.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let titleSpacer = flexibleSpace()
        let header = NSStackView.horizontal([chartTitle, titleSpacer, picker], spacing: 8)
        card.addFullWidth(header)
        card.addFullWidth(chartSummary)
        chart.fixedRange = 0...100
        card.addFullWidth(chart)
        let axis = NSStackView.horizontal([chartStart, flexibleSpace(), chartEnd], spacing: 8)
        card.addFullWidth(axis)
        return card
    }

    private func actionTiles() -> [HomeActionTile] {
        let specs: [(symbol: String, key: String, destination: Destination)] = [
            ("memorychip", "home.action.memory", .memoryOptimizer),
            ("power", "home.action.login", .loginItems),
            ("list.bullet.rectangle", "home.action.processes", .processes)
        ]
        return specs.map { spec in
            HomeActionTile(symbol: spec.symbol, title: L(spec.key), detail: L(spec.key + ".detail")) { [weak self] in
                self?.onNavigate?(spec.destination)
            }
        }
    }

    private func flexibleSpace() -> NSView {
        let v = NSView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return v
    }

    /// "MacBook Pro · Apple M4 Pro · 24 GB · macOS 15.1": só o que o perfil do sistema informa.
    private func machineLine() -> String {
        let s = env.system
        var parts: [String] = []
        if let model = s.marketingModel ?? s.modelIdentifier, !model.isEmpty { parts.append(model) }
        if let chip = s.chip?.displayName, !chip.isEmpty { parts.append(chip) }
        if s.totalMemoryBytes > 0 { parts.append(Fmt.bytes(s.totalMemoryBytes)) }
        let os = ProcessInfo.processInfo.operatingSystemVersion
        parts.append("macOS \(os.majorVersion).\(os.minorVersion)")
        return parts.joined(separator: " · ")
    }

    private var historyMinutes: Int { max(1, Int((env.store.seriesRetention / 60).rounded())) }

    private func updateChartLabels() {
        chartTitle.setText(L("home.chart.title", historyMinutes))
        chartStart.setText(L("home.chart.start", historyMinutes))
    }

    // MARK: Valores

    private func render() {
        guard isViewLoaded else { return }
        let store = env.store

        if let cpu = store.cpu, store.isDisplayable(cpu.load.timestamp) {
            let detail: String
            if let celsius = store.displayTemperature(id: "derived:avg-cpu")?.reading.value {
                detail = L("home.cpu.temperature", Fmt.temperature(celsius, unit: env.preferences.current.temperatureUnit))
            } else {
                detail = L("home.cpu.cores", env.system.logicalCPUs)
            }
            cpuCard.update(value: Fmt.percent(cpu.load.total), detail: detail, progress: cpu.load.total)
        } else {
            cpuCard.update(value: Fmt.dash, detail: L("home.waiting"))
        }

        let memory = store.memory.flatMap { store.isDisplayable($0.timestamp) ? $0 : nil }
        if let m = memory {
            let swap = m.swap.map { Fmt.bytes($0.usedBytes) } ?? Fmt.dash
            memoryCard.update(value: Fmt.bytes(m.usedBytes), detail: L("home.memory.detail", Fmt.bytes(m.totalBytes), swap), progress: m.usedFraction)
            let band = PressureBand(m.pressure)
            memoryCard.setPill(band == .unknown ? nil : Self.pressureName(band), color: Theme.pressureColor(band))
        } else {
            memoryCard.update(value: Fmt.dash, detail: L("home.waiting"))
            memoryCard.setPill(nil, color: Theme.track)
        }

        let volume = store.disk.flatMap { store.isDisplayable($0.timestamp) ? HomeSummary.primaryVolume($0.volumes) : nil }
        if let v = volume {
            diskCard.update(value: Fmt.bytes(v.availableBytes, style: .decimal),
                            detail: L("home.disk.detail", Fmt.bytes(v.totalBytes, style: .decimal)), progress: v.usedFraction)
        } else {
            diskCard.update(value: Fmt.dash, detail: L("home.waiting"))
        }

        let battery = store.battery.flatMap { store.isDisplayable($0.timestamp) ? $0 : nil }
        renderEnergy(battery)
        renderChart()

        let thermal = store.cpu.flatMap { store.isDisplayable($0.load.timestamp) ? $0.thermal : nil }
        let alerts = HomeSummary.alerts(pressure: memory?.pressure, thermal: thermal, volume: volume, battery: battery)
        if alerts != shownAlerts {
            shownAlerts = alerts
            rebuildAlerts(alerts)
        }
    }

    private func renderEnergy(_ battery: BatterySnapshot?) {
        if let b = battery, b.isPresent {
            let state = b.isCharging ? L("battery.state.charging") : (b.onAC ? L("battery.state.onACIdle") : L("battery.state.discharging"))
            let detail = b.cycleCount.map { L("home.battery.cycles", state, $0) } ?? state
            energyCard.update(title: L("home.card.battery"), symbol: "battery.75percent",
                              value: Fmt.percent(b.percent.map { min(1, max(0, $0 / 100)) }), detail: detail,
                              progress: b.percent.map { min(1, max(0, $0 / 100)) }, battery: true)
        } else if let b = battery, !b.isPresent {
            // Mac sem bateria: mostra o consumo. O coletor de energia só é pedido a partir daqui.
            if !wantsPower {
                wantsPower = true
                updateDemand()
            }
            let watts = env.store.power.flatMap { env.store.isDisplayable($0.timestamp) ? $0.movingAverageWatts : nil }
            energyCard.update(title: L("home.card.power"), symbol: "bolt", value: Fmt.watts(watts), detail: L("home.power.detail"))
        } else {
            energyCard.update(value: Fmt.dash, detail: L("home.waiting"))
        }
    }

    private func renderChart() {
        let name = showGPU ? L("home.chart.gpu") : L("home.chart.cpu")
        let values = Fmt.values(env, showGPU ? .gpuUtilization : .cpuTotal, seconds: env.store.seriesRetention, maxPoints: 180)
        chart.lines = [LineChartView.Line(values: values, color: Theme.accent)]
        if values.count >= 2, let s = HomeSummary.summarize(values) {
            let average = Fmt.percent(s.average / 100), peak = Fmt.percent(s.peak / 100)
            chartSummary.setText(L("home.chart.summary", average, peak))
            chart.setAccessibilityLabel(L("home.chart.a11y", name, average, peak))
        } else {
            chartSummary.setText(L("home.chart.waiting"))
            chart.setAccessibilityLabel(name)
        }
    }

    // MARK: Avisos

    private func rebuildAlerts(_ alerts: [HomeAlert]) {
        for v in attentionList.arrangedSubviews {
            attentionList.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        alertTargets.removeAll()

        guard !alerts.isEmpty else {
            let icon = symbolView("checkmark.circle", color: Theme.good, size: 20)
            attentionList.addArrangedSubview(icon)
            attentionList.addFullWidth(wrappingLabel(L("home.ok.title"), font: Theme.title(12), color: Theme.primaryText))
            attentionList.addFullWidth(wrappingLabel(L("home.ok.detail"), font: Theme.body(11), color: Theme.secondaryText))
            return
        }
        for alert in alerts {
            let info = describe(alert)
            let text = NSStackView.vertical([wrappingLabel(info.title, font: Theme.title(12), color: Theme.primaryText),
                                             wrappingLabel(info.detail, font: Theme.body(11), color: Theme.secondaryText)], spacing: 3)
            if let action = info.action {
                let destination = action.destination
                let target = ActionTarget { [weak self] _ in self?.onNavigate?(destination) }
                alertTargets.append(target)
                let b = NSButton(title: action.title, target: target, action: #selector(ActionTarget.fire(_:)))
                b.bezelStyle = .rounded
                b.controlSize = .small
                b.translatesAutoresizingMaskIntoConstraints = false
                text.setCustomSpacing(6, after: text.arrangedSubviews.last ?? b)
                text.addArrangedSubview(b)
            }
            let row = NSStackView.horizontal([symbolView("exclamationmark.triangle", color: Theme.warn, size: 15), text], spacing: 8)
            row.alignment = .top
            attentionList.addFullWidth(row)
        }
    }

    private struct AlertAction {
        let title: String
        let destination: Destination
    }

    private struct AlertInfo {
        let title: String
        let detail: String
        let action: AlertAction?
    }

    private func describe(_ alert: HomeAlert) -> AlertInfo {
        switch alert {
        case .memoryPressure(let band):
            return AlertInfo(title: L("home.alert.memory", Self.pressureName(band)), detail: L("home.alert.memory.detail"),
                             action: AlertAction(title: L("home.action.memory"), destination: .memoryOptimizer))
        case .thermal(let level):
            return AlertInfo(title: L("home.alert.thermal", Fmt.thermalText(level)), detail: L("home.alert.thermal.detail"),
                             action: nil)
        case .lowDisk(let name, let available):
            return AlertInfo(title: L("home.alert.disk"),
                             detail: L("home.alert.disk.detail", Fmt.bytes(available, style: .decimal), name),
                             action: nil)
        case .batteryHealth(let percent):
            return AlertInfo(title: L("home.alert.battery"),
                             detail: L("home.alert.battery.detail", Fmt.number(percent, decimals: 0, unit: "%")), action: nil)
        }
    }

    private func wrappingLabel(_ text: String, font: NSFont, color: NSColor) -> NSTextField {
        let f = NSTextField.label(text, font: font, color: color, lines: 0)
        f.preferredMaxLayoutWidth = Self.attentionTextWidth
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return f
    }

    private func symbolView(_ name: String, color: NSColor, size: CGFloat) -> NSImageView {
        let v = NSImageView(image: NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage())
        v.contentTintColor = color
        v.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }

    static func pressureName(_ band: PressureBand) -> String {
        switch band {
        case .normal: return L("mem.pressure.normal")
        case .attention: return L("mem.pressure.attention")
        case .high: return L("mem.pressure.high")
        case .unknown: return Fmt.dash
        }
    }

    // MARK: Demanda (só com a aba visível e a janela à vista)

    override func paneDidAppear() {
        paneVisible = true
        observeOcclusion()
        updateDemand()
    }

    override func paneDidDisappear() {
        paneVisible = false
        updateDemand()
    }

    private var windowOnScreen: Bool {
        guard let w = view.window else { return false }
        return w.isVisible && w.occlusionState.contains(.visible)
    }

    private var collectors: [CollectorID] { wantsPower ? Self.baseCollectors + [.power] : Self.baseCollectors }

    private func updateDemand() {
        if paneVisible && windowOnScreen {
            env.setDemand(consumer: Self.consumer, collectors: collectors, visibility: .bar)
            guard !demanding else { return }
            demanding = true
            tokens = Self.kinds.map { kind in env.store.subscribe(kind) { [weak self] in self?.scheduleRender() } }
            render()
        } else if demanding {
            demanding = false
            tokens.forEach { $0.cancel() }
            tokens = []
            renderScheduled = false
            env.setDemand(consumer: Self.consumer, collectors: Self.baseCollectors + [.power], visibility: nil)
        }
    }

    private func observeOcclusion() {
        guard occlusionObserver == nil, let w = view.window else { return }
        occlusionObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: w, queue: .main) { [weak self] _ in
            self?.updateDemand()
        }
    }

    private func scheduleRender() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.demanding, !self.renderScheduled else { return }
            self.renderScheduled = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                guard let self else { return }
                self.renderScheduled = false
                if self.demanding { self.render() }
            }
        }
    }

    deinit {
        if let o = occlusionObserver { NotificationCenter.default.removeObserver(o) }
        tokens.forEach { $0.cancel() }
        if demanding { env.setDemand(consumer: Self.consumer, collectors: Self.baseCollectors + [.power], visibility: nil) }
    }
}

/// Card de resumo: ícone, título, etiqueta opcional, valor grande e uma linha de detalhe.
final class HomeStatCard {
    let view = PanelSectionView()
    private let progressBar = DashboardProgressView()
    private let pill = StatusPillView()
    private let icon = NSImageView()
    private let titleLabel: NSTextField
    private let valueLabel = NSTextField.label(font: Theme.number(22, weight: .semibold))
    private let detailLabel = NSTextField.label(font: Theme.body(11), color: Theme.secondaryText)
    private var symbol: String

    init(symbol: String, title: String) {
        self.symbol = symbol
        titleLabel = NSTextField.label(title, font: Theme.title(12), color: Theme.secondaryText)
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        icon.contentTintColor = Theme.accent
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 18).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 18).isActive = true
        pill.isHidden = true
        let spacer = NSView()
        spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = NSStackView.horizontal([icon, titleLabel, spacer], spacing: 6)
        for label in [titleLabel, valueLabel, detailLabel] {
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        view.spacing = 4
        view.addFullWidth(header)
        view.setCustomSpacing(10, after: header)
        view.addFullWidth(valueLabel)
        view.addFullWidth(detailLabel)
        view.addArrangedSubview(pill)
        let fill = NSView()
        fill.translatesAutoresizingMaskIntoConstraints = false
        fill.setContentHuggingPriority(.defaultLow, for: .vertical)
        fill.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        fill.heightAnchor.constraint(greaterThanOrEqualToConstant: 4).isActive = true
        view.addFullWidth(fill)
        view.addFullWidth(progressBar)
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.group)
        view.setAccessibilityLabel(title)
    }

    func update(title: String? = nil, symbol: String? = nil, value: String, detail: String,
                progress: Double? = nil, battery: Bool = false) {
        if let title {
            titleLabel.setText(title)
            view.setAccessibilityLabel(title)
        }
        if let symbol, symbol != self.symbol {
            self.symbol = symbol
            icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
        valueLabel.setText(value)
        detailLabel.setText(detail)
        detailLabel.toolTip = detail
        progressBar.update(progress, battery: battery)
        view.setAccessibilityValue("\(value), \(detail)")
    }

    func setPill(_ text: String?, color: NSColor) {
        pill.isHidden = text == nil
        if let text {
            pill.text = text
            pill.color = color
        }
    }
}

/// Barra desenhada diretamente, sem camadas ou atualização independente.
private final class DashboardProgressView: NSView {
    private var fraction: Double?
    private var battery = false
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 4) }
    func update(_ value: Double?, battery: Bool) {
        let clamped = value.flatMap { $0.isFinite ? min(1, max(0, $0)) : nil }
        guard clamped != fraction || battery != self.battery else { return }
        fraction = clamped
        self.battery = battery
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        let track = NSBezierPath(roundedRect: bounds, xRadius: 2, yRadius: 2)
        Theme.primaryText.withAlphaComponent(0.08).setFill()
        track.fill()
        guard let value = fraction, value > 0 else { return }
        let risk = battery ? 1 - value : value
        (risk > 0.9 ? Theme.bad : risk > 0.75 ? Theme.warn : Theme.accent).setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: bounds.width * value, height: bounds.height), xRadius: 2, yRadius: 2).fill()
    }
}

private final class ActionIconBackground: NSView {
    private let color: NSColor
    init(color: NSColor, icon: NSImageView) {
        self.color = color
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        addSubview(icon)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 32), heightAnchor.constraint(equalToConstant: 32),
            icon.centerXAnchor.constraint(equalTo: centerXAnchor), icon.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) não suportado") }
    override func draw(_ dirtyRect: NSRect) {
        color.withAlphaComponent(0.12).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()
    }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); needsDisplay = true }
}

/// Atalho em forma de bloco: ícone, título e uma linha de explicação. Funciona com clique, teclado
/// (espaço/Return com o acesso total pelo teclado) e VoiceOver (ação "pressionar").
final class HomeActionTile: NSView {
    private let action: () -> Void
    private var pressed = false { didSet { if pressed != oldValue { needsDisplay = true } } }
    private var hovering = false { didSet { if hovering != oldValue { needsDisplay = true } } }
    private var tracking: NSTrackingArea?

    init(symbol: String, title: String, detail: String, action: @escaping () -> Void) {
        self.action = action
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        let tint: NSColor = symbol == "memorychip" ? .systemGreen : .systemBlue
        icon.contentTintColor = tint
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 24).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 24).isActive = true
        let titleLabel = NSTextField.label(title, font: Theme.title(12.5))
        let detailLabel = NSTextField.label(detail, font: Theme.body(10.5), color: Theme.secondaryText, lines: 2)
        detailLabel.cell?.truncatesLastVisibleLine = true
        detailLabel.preferredMaxLayoutWidth = 150
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        detailLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let text = NSStackView.vertical([titleLabel, detailLabel], spacing: 2)
        let iconTile = ActionIconBackground(color: tint, icon: icon)
        let row = NSStackView.horizontal([iconTile, text], spacing: 10)
        row.alignment = .centerY
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 68)
        ])

        toolTip = detail
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(title)
        setAccessibilityHelp(detail)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) não suportado") }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12)
        NSColor.controlBackgroundColor.withAlphaComponent(0.45).setFill()
        path.fill()
        if pressed || hovering {
            NSColor.quaternaryLabelColor.withAlphaComponent(pressed ? 0.6 : 0.3).setFill()
            path.fill()
        }
        Theme.separator.withAlphaComponent(0.32).setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    // MARK: Mouse

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false; pressed = false }
    override func mouseDown(with event: NSEvent) { pressed = true }
    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        pressed = false
        if inside { action() }
    }

    // MARK: Teclado e acessibilidade

    override var acceptsFirstResponder: Bool { true }
    override var canBecomeKeyView: Bool { NSApp.isFullKeyboardAccessEnabled }

    override func keyDown(with event: NSEvent) {
        // Espaço, Return ou Enter do teclado numérico.
        if event.charactersIgnoringModifiers == " " || event.keyCode == 36 || event.keyCode == 76 {
            action()
        } else {
            super.keyDown(with: event)
        }
    }

    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: 10, yRadius: 10).fill()
    }

    override func accessibilityPerformPress() -> Bool {
        action()
        return true
    }
}
