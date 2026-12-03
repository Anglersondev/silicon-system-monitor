import Cocoa
import OptiStatsCore

/// Janela de Preferências em AppKit: barra lateral agrupada (Visão geral, Monitor, Manutenção, Sistema)
/// e uma aba por item. Descartada ao fechar: as abas cancelam demandas e assinaturas ao serem desalocadas.
final class PreferencesWindowController: NSObject, NSWindowDelegate {
    private let env: AppEnvironment
    private var window: NSWindow?
    private var tabs: NSTabViewController?
    private var sidebar: PrefsSidebarViewController?
    private weak var diskPane: DiskCleanupPane?
    var onClose: (() -> Void)?
    /// Abre o popover de Memória (onde fica o otimizador), usado pela aba "RAM avançada".
    var onOpenMemoryOptimizer: (() -> Void)?

    /// Posição das abas (a mesma ordem da barra lateral, sem contar os títulos dos grupos).
    enum Tab: Int {
        case home = 0
        case menuBar, sampling, sensors, fans
        case diskCleanup, memoryAdvanced, optimizer
        case general, diagnostics, privacy, about
    }

    /// Grupos da barra lateral, em ordem (calculado a cada montagem: segue o idioma escolhido).
    private static var groups: [PrefsSidebarViewController.Group] {
        [
            .init(title: L("prefs.group.overview"), tabs: [Tab.home.rawValue]),
            .init(title: L("prefs.group.monitor"), tabs: [Tab.menuBar, .sampling, .sensors, .fans].map(\.rawValue)),
            .init(title: L("prefs.group.maintenance"), tabs: [Tab.diskCleanup, .memoryAdvanced, .optimizer].map(\.rawValue)),
            .init(title: L("prefs.group.system"), tabs: [Tab.general, .diagnostics, .privacy, .about].map(\.rawValue))
        ]
    }
    private static let sidebarWidth: CGFloat = 200

    init(env: AppEnvironment) {
        self.env = env
        super.init()
    }

    func show(tab: Tab? = nil) {
        if window == nil { buildWindow(selectedIndex: tab?.rawValue ?? Tab.home.rawValue) }
        else if let tab { select(tab) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func select(_ tab: Tab) {
        guard let tabs, tab.rawValue < tabs.tabViewItems.count else { return }
        tabs.selectedTabViewItemIndex = tab.rawValue
        sidebar?.select(tab.rawValue)
    }

    /// Na mesma ordem de `Tab`.
    private func makePanes() -> [PrefsPaneViewController] {
        let home = HomePane(env: env)
        home.onNavigate = { [weak self] destination in self?.navigate(destination) }
        let ram = MemoryAdvancedPane(env: env)
        ram.onOpenOptimizer = { [weak self] in self?.onOpenMemoryOptimizer?() }
        let disk = DiskCleanupPane(env: env)
        diskPane = disk
        return [home,
                MenuBarPrefsPane(env: env), SamplingPrefsPane(env: env), SensorsPrefsPane(env: env), FansPrefsPane(env: env),
                disk, ram, OptimizerPrefsPane(env: env),
                GeneralPrefsPane(env: env), DiagnosticsPrefsPane(env: env), PrivacyPrefsPane(env: env), AboutPrefsPane(env: env)]
    }

    /// Atalhos da tela Início.
    private func navigate(_ destination: HomePane.Destination) {
        switch destination {
        case .diskOverview: openDisk(.overview)
        case .diskCaches: openDisk(.cleanup)
        case .diskLargest: openDisk(.largest)
        case .diskDuplicates: openDisk(.duplicates)
        case .memoryOptimizer: onOpenMemoryOptimizer?()
        case .loginItems: select(.memoryAdvanced)
        // O Debloat é o utilitário oficial, aberto no Terminal; o app não tem mais gerenciador interno.
        case .officialDebloat: DebloatTerminalAction.run(from: window)
        case .processes: env.openProcessBrowser?()
        }
    }

    private func openDisk(_ section: DiskCleanupPane.Section) {
        diskPane?.show(section: section)
        select(.diskCleanup)
    }

    private func buildWindow(selectedIndex: Int) {
        // Barra lateral (como os Ajustes do Sistema): todas as abas sempre visíveis, sem o menu de overflow ">>".
        let tabVC = NSTabViewController()
        tabVC.tabStyle = .unspecified
        var titles: [(title: String, symbol: String)] = []
        for pane in makePanes() {
            pane.onLanguageChanged = { [weak self] in self?.languageChanged() }
            tabVC.addChild(pane)
            titles.append((pane.paneTitle, pane.symbolName))
        }
        let index = (selectedIndex >= 0 && selectedIndex < titles.count) ? selectedIndex : 0
        tabVC.selectedTabViewItemIndex = index

        let side = PrefsSidebarViewController(items: titles, groups: Self.groups, selected: index) { [weak tabVC] i in
            tabVC?.selectedTabViewItemIndex = i
        }
        let split = NSSplitViewController()
        let sideItem = NSSplitViewItem(sidebarWithViewController: side)
        sideItem.minimumThickness = Self.sidebarWidth
        sideItem.maximumThickness = Self.sidebarWidth
        sideItem.canCollapse = false
        split.addSplitViewItem(sideItem)
        split.addSplitViewItem(NSSplitViewItem(viewController: tabVC))

        let w = NSWindow(contentViewController: split)
        w.styleMask = [.titled, .closable, .resizable]
        w.title = L("prefs.window.title")
        w.isReleasedWhenClosed = false
        w.delegate = self
        w.setContentSize(NSSize(width: Self.sidebarWidth + PrefsPaneViewController.contentSize.width,
                                height: PrefsPaneViewController.contentSize.height))
        w.minSize = NSSize(width: 780, height: 460)
        w.setFrameAutosaveName("OptiStatsPreferences")
        w.center()
        tabs = tabVC
        sidebar = side
        window = w
    }

    /// Troca de idioma: reconstrói a janela inteira na mesma aba, depois do clique atual.
    private func languageChanged() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let old = self.window else { return }
            let index = self.tabs?.selectedTabViewItemIndex ?? 0
            old.delegate = nil
            self.window = nil
            self.tabs = nil
            self.sidebar = nil
            old.close()
            self.buildWindow(selectedIndex: index)
            NSApp.activate(ignoringOtherApps: true)
            self.window?.makeKeyAndOrderFront(nil)
        }
    }

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window?.contentViewController = nil
        window = nil
        tabs = nil
        sidebar = nil
        onClose?()
    }
}

/// Aba Sobre sempre acessível na lista lateral de Preferências.
final class AboutPrefsPane: PrefsPaneViewController {
    override var paneTitle: String { L("prefs.tab.about") }
    override var symbolName: String { "info.circle" }

    override func build() {
        addSection(L("about.title"))
        let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
        addNote(L("about.version", version))
        addNote(L("about.tagline"))
        addNote(L("about.by"))

        addSection(L("about.donateButton"))
        addNote(L("about.support"))
        stack.addArrangedSubview(button(L("about.donateButton")) {
            if let url = URL(string: "https://pixgg.com/Anglerson") { NSWorkspace.shared.open(url) }
        })
        addNote("pixgg.com/Anglerson")

        addSection(L("about.licenses"))
        stack.addArrangedSubview(button(L("about.openDetails")) { [weak self] in self?.env.openAbout?() })
    }
}

/// Lista lateral de abas agrupadas (NSTableView em estilo "source list"; títulos de grupo não são selecionáveis).
final class PrefsSidebarViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    struct Group {
        let title: String
        let tabs: [Int]
    }

    private enum Row {
        case header(String)
        case tab(Int)
    }

    private let items: [(title: String, symbol: String)]
    private let rows: [Row]
    private let onSelect: (Int) -> Void
    private let table = NSTableView()
    private var initial: Int

    init(items: [(title: String, symbol: String)], groups: [Group], selected: Int, onSelect: @escaping (Int) -> Void) {
        self.items = items; self.onSelect = onSelect; self.initial = selected
        var rows: [Row] = []
        var listed = Set<Int>()
        for group in groups {
            let tabs = group.tabs.filter { $0 >= 0 && $0 < items.count && !listed.contains($0) }
            guard !tabs.isEmpty else { continue }
            rows.append(.header(group.title))
            for t in tabs { rows.append(.tab(t)); listed.insert(t) }
        }
        // Segurança: uma aba fora dos grupos ainda aparece (no fim), nunca some.
        for t in items.indices where !listed.contains(t) { rows.append(.tab(t)) }
        self.rows = rows
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) não suportado") }

    override func loadView() {
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("tab"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.style = .sourceList
        table.rowSizeStyle = .large
        table.intercellSpacing = NSSize(width: 0, height: 2)
        table.floatsGroupRows = false
        table.backgroundColor = .clear
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.allowsEmptySelection = false
        table.dataSource = self
        table.delegate = self

        let root = NSView()
        let icon = NSImageView(image: NSImage(systemSymbolName: "chart.bar.xaxis", accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = Theme.accent
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 25, weight: .medium)
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 32).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 32).isActive = true
        let name = NSTextField.label((Bundle.main.infoDictionary?["CFBundleName"] as? String) ?? "Silicon System Monitor", font: Theme.title(15), lines: 2)
        name.preferredMaxLayoutWidth = 140
        let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
        let versionLabel = NSTextField.label(L("prefs.sidebar.version", version), font: Theme.body(11), color: Theme.secondaryText)
        let masthead = NSStackView.horizontal([icon, NSStackView.vertical([name, versionLabel], spacing: 2)], spacing: 10)
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(masthead)
        root.addSubview(scroll)
        NSLayoutConstraint.activate([
            masthead.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            masthead.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            masthead.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -12),
            scroll.topAnchor.constraint(equalTo: masthead.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 6),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -6),
            scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -8)
        ])
        view = root
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        select(initial)
    }

    /// Seleciona a linha da aba `tab` (índice do NSTabViewController).
    func select(_ tab: Int) {
        guard let row = rows.firstIndex(where: { if case .tab(let t) = $0 { return t == tab } else { return false } }) else { return }
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool {
        if case .header = rows[row] { return true }
        return false
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        if case .tab = rows[row] { return true }
        return false
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        if case .header = rows[row] { return row == 0 ? 22 : 30 }
        return 30
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        switch rows[row] {
        case .header(let title):
            let label = NSTextField.label(title, font: Theme.caption(11), color: Theme.secondaryText)
            label.setAccessibilityRole(.staticText)
            let container = NSView()
            container.addSubview(label)
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
                label.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -6),
                label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -3)
            ])
            return container
        case .tab(let index):
            let item = items[index]
            let image = NSImageView(image: NSImage(systemSymbolName: item.symbol, accessibilityDescription: nil) ?? NSImage())
            image.contentTintColor = Theme.secondaryText
            image.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
            let label = NSTextField.label(item.title, font: Theme.body(12.5))
            label.toolTip = item.title
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let stack = NSStackView(views: [image, label])
            stack.orientation = .horizontal
            stack.alignment = .centerY
            stack.spacing = 8
            stack.edgeInsets = NSEdgeInsets(top: 3, left: 6, bottom: 3, right: 5)
            image.widthAnchor.constraint(equalToConstant: 20).isActive = true
            image.heightAnchor.constraint(equalToConstant: 20).isActive = true
            return stack
        }
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let row = table.selectedRow
        guard row >= 0, row < rows.count, case .tab(let index) = rows[row] else { return }
        onSelect(index)
    }
}
