import Cocoa
import SwiftUI
import OptiStatsCore

/// Janela de preferências com navegação SwiftUI e painéis AppKit existentes.
final class PreferencesWindowController: NSObject, NSWindowDelegate {
    private let env: AppEnvironment
    private var window: NSWindow?
    private var navigation: PreferencesNavigation?
    var onClose: (() -> Void)?
    var onOpenMemoryOptimizer: (() -> Void)?

    enum Tab: Int, CaseIterable {
        case home = 0
        case menuBar, sampling, sensors, fans
        case memoryAdvanced, optimizer
        case general, diagnostics, privacy, about
    }

    init(env: AppEnvironment) { self.env = env; super.init() }

    func show(tab: Tab? = nil) {
        if window == nil { buildWindow(selectedIndex: tab?.rawValue ?? Tab.home.rawValue) }
        else if let tab { select(tab) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func select(_ tab: Tab) { navigation?.selected = tab.rawValue }

    private func makePanes() -> [PrefsPaneViewController] {
        let home = HomePane(env: env)
        home.onNavigate = { [weak self] destination in self?.navigate(destination) }
        let ram = MemoryAdvancedPane(env: env)
        ram.onOpenOptimizer = { [weak self] in self?.onOpenMemoryOptimizer?() }
        return [home, MenuBarPrefsPane(env: env), SamplingPrefsPane(env: env),
                SensorsPrefsPane(env: env), FansPrefsPane(env: env), ram, OptimizerPrefsPane(env: env),
                GeneralPrefsPane(env: env), DiagnosticsPrefsPane(env: env), PrivacyPrefsPane(env: env), AboutPrefsPane(env: env)]
    }

    private func navigate(_ destination: HomePane.Destination) {
        switch destination {
        case .memoryOptimizer: onOpenMemoryOptimizer?()
        case .loginItems: select(.memoryAdvanced)
        case .processes: env.openProcessBrowser?()
        }
    }

    private func buildWindow(selectedIndex: Int) {
        let panes = makePanes()
        for pane in panes { pane.onLanguageChanged = { [weak self] in self?.languageChanged() } }
        let model = PreferencesNavigation(panes: panes, selected: selectedIndex)
        let host = NSHostingController(rootView: PreferencesNavigationView(model: model))
        let w = NSWindow(contentViewController: host)
        w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        w.title = L("prefs.window.title")
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.toolbar = NSToolbar(identifier: "PreferencesToolbar")
        w.toolbarStyle = .unified
        w.isReleasedWhenClosed = false
        w.delegate = self
        w.setContentSize(NSSize(width: 920, height: 620))
        w.minSize = NSSize(width: 780, height: 460)
        w.setFrameAutosaveName("OptiStatsPreferences")
        w.center()
        navigation = model
        window = w
    }

    private func languageChanged() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let old = self.window else { return }
            let index = self.navigation?.selected ?? 0
            old.delegate = nil
            self.window = nil
            self.navigation = nil
            old.contentViewController = nil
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
        navigation = nil
        onClose?()
    }
}

private final class PreferencesNavigation: ObservableObject {
    let panes: [PrefsPaneViewController]
    @Published var selected: Int?
    init(panes: [PrefsPaneViewController], selected: Int) {
        self.panes = panes
        self.selected = panes.indices.contains(selected) ? selected : 0
    }
}

private struct ExistingPreferencePane: NSViewControllerRepresentable {
    let controller: PrefsPaneViewController
    func makeNSViewController(context: Context) -> PrefsPaneViewController { controller }
    func updateNSViewController(_ controller: PrefsPaneViewController, context: Context) {}
}

private struct PreferencesNavigationView: View {
    @ObservedObject var model: PreferencesNavigation

    private var groups: [(String, [PreferencesWindowController.Tab])] {
        [(L("prefs.group.overview"), [.home]),
         (L("prefs.group.monitor"), [.menuBar, .sampling, .sensors, .fans]),
         (L("prefs.group.maintenance"), [.memoryAdvanced, .optimizer]),
         (L("prefs.group.system"), [.general, .diagnostics, .privacy, .about])]
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $model.selected) {
                ForEach(groups, id: \.0) { group in
                    Section(group.0) {
                        ForEach(group.1, id: \.rawValue) { tab in
                            Label(model.panes[tab.rawValue].paneTitle, systemImage: model.panes[tab.rawValue].symbolName)
                                .symbolRenderingMode(.hierarchical)
                                .tag(tab.rawValue)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 260)
        } detail: {
            if let selected = model.selected, model.panes.indices.contains(selected) {
                ExistingPreferencePane(controller: model.panes[selected])
                    .id(selected)
                    .background(Color(nsColor: .windowBackgroundColor))
            }
        }
        .navigationSplitViewStyle(.balanced)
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
