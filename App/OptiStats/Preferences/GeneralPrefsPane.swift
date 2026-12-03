import Cocoa
import OptiStatsCore

/// Geral: idioma, aparência, iniciar no login, unidade de temperatura e modo de monitoramento.
final class GeneralPrefsPane: PrefsPaneViewController {
    override var paneTitle: String { L("prefs.tab.general") }
    override var symbolName: String { "gearshape" }

    override func build() {
        let p = env.preferences.current

        addSection(L("prefs.general.appearanceSection"))

        let langs = LanguageChoice.allCases
        let langTitles = langs.map { choice -> String in
            switch choice {
            case .system: return L("prefs.language.system")
            case .ptBR: return "Português (Brasil)"
            case .en: return "English"
            }
        }
        addRow(L("prefs.general.language"), popup(langTitles, selected: langs.firstIndex(of: p.language) ?? 0) { [weak self] i in
            guard let self, i < langs.count else { return }
            let choice = langs[i]
            self.change { $0.language = choice }
            self.onLanguageChanged?()
        })

        let looks = AppearanceChoice.allCases
        addRow(L("prefs.general.appearance"), popup(looks.map { L("prefs.appearance.\($0.rawValue)") },
                                                    selected: looks.firstIndex(of: p.appearance) ?? 0) { [weak self] i in
            guard i < looks.count else { return }
            self?.change { $0.appearance = looks[i] }
        })

        let units = TemperatureUnit.allCases
        addRow(L("prefs.general.temperatureUnit"), popup(units.map { L("prefs.unit.\($0.rawValue)") },
                                                         selected: units.firstIndex(of: p.temperatureUnit) ?? 0) { [weak self] i in
            guard i < units.count else { return }
            self?.change { $0.temperatureUnit = units[i] }
        })

        addSection(L("prefs.general.systemSection"))

        // O estado do macOS é lido a cada montagem; a preferência só o espelha.
        env.syncLaunchAtLoginPreference()
        let status = env.loginItem.status
        let login = checkbox(L("prefs.general.launchAtLogin"), isOn: status.isRegistered) { [weak self] on in
            guard let self else { return }
            let outcome = self.env.loginItem.setEnabled(on)
            self.change { $0.launchAtLogin = outcome.registered }
            switch outcome {
            case .enabled, .disabled: break
            case .needsApproval: self.showApprovalNeeded()
            case .notFound: self.showError(L("prefs.general.launchNotFound"))
            case .failed(let message, _):
                self.showError(L("prefs.general.launchFailed", message.isEmpty ? L("prefs.general.launchUnconfirmed") : message))
            }
            self.rebuildSoon()   // checkbox e aviso voltam ao estado real
        }
        login.setAccessibilityHelp(L("prefs.general.launchNote"))
        stack.addArrangedSubview(login)
        switch status {
        case .requiresApproval:
            addNote(L("prefs.general.launchApproval"), color: Theme.primaryText)
            stack.addArrangedSubview(button(L("prefs.general.openLoginItems")) { [weak self] in self?.env.loginItem.openSystemSettings() })
        case .notFound:
            addNote(L("prefs.general.launchNotFound"), color: Theme.primaryText)
        case .enabled, .notRegistered:
            break
        }
        addNote(L("prefs.general.launchNote"))

        addSection(L("prefs.general.modeSection"))
        let modes = MonitoringMode.allCases
        addRow(L("prefs.general.mode"), popup(modes.map { L("prefs.mode.\($0.rawValue)") },
                                              selected: modes.firstIndex(of: p.monitoringMode) ?? 0) { [weak self] i in
            guard i < modes.count else { return }
            self?.change { $0.monitoringMode = modes[i] }
        })
        addNote(L("prefs.general.modeNote"))

        addSection(L("prefs.general.resetSection"))
        stack.addArrangedSubview(button(L("prefs.general.reset")) { [weak self] in
            guard let self else { return }
            let alert = NSAlert()
            alert.messageText = L("prefs.general.resetConfirm")
            alert.informativeText = L("prefs.general.resetInfo")
            alert.addButton(withTitle: L("prefs.general.resetAction"))
            alert.addButton(withTitle: L("prefs.cancel"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            // O padrão é não iniciar com o macOS. Uma falha ao remover o registro não pode ser ignorada:
            // a preferência volta a refletir o estado real e a pessoa é avisada.
            let outcome = self.env.loginItem.resetPreferences(self.env.preferences)
            self.env.applyPreferences()
            if case .failed(let message, _) = outcome {
                let detail = message.isEmpty ? L("prefs.general.launchUnconfirmed") : message
                // Modal (não folha): a janela é reconstruída logo depois e levaria a folha junto.
                let warning = NSAlert()
                warning.alertStyle = .warning
                warning.messageText = L("prefs.general.resetLaunchFailed", detail)
                warning.addButton(withTitle: L("prefs.ok"))
                warning.runModal()
            }
            self.onLanguageChanged?()   // reconstrói a janela com o idioma padrão
        })
    }

    private func showApprovalNeeded() {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = L("prefs.general.launchApprovalTitle")
        alert.informativeText = L("prefs.general.launchApproval")
        alert.addButton(withTitle: L("prefs.general.openLoginItems"))
        alert.addButton(withTitle: L("prefs.cancel"))
        let open: (NSApplication.ModalResponse) -> Void = { [weak self] r in
            if r == .alertFirstButtonReturn { self?.env.loginItem.openSystemSettings() }
        }
        if let w = view.window { alert.beginSheetModal(for: w, completionHandler: open) } else { open(alert.runModal()) }
    }
}
