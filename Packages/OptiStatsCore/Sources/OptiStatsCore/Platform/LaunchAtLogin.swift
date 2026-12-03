import Foundation

/// Estado do item de início de sessão, no mesmo vocabulário de `SMAppService.Status` (macOS 13+).
///
/// - `enabled`: registrado e aprovado; o app abre no próximo login.
/// - `requiresApproval`: registrado, mas o macOS espera a aprovação da pessoa em
///   Ajustes do Sistema → Geral → Itens de Início. NÃO é o mesmo que desativado.
/// - `notRegistered`: nada registrado.
/// - `notFound`: o macOS não encontra o serviço (por exemplo, app aberto de um local que o
///   LaunchServices não reconhece, como uma imagem de disco ou um app em quarentena/translocação).
public enum LaunchAtLoginStatus: String, Equatable, CaseIterable {
    case enabled, requiresApproval, notRegistered, notFound

    /// Há um registro do app (aprovado ou aguardando aprovação). É o que a preferência deve refletir.
    public var isRegistered: Bool { self == .enabled || self == .requiresApproval }
}

/// Fronteira com `SMAppService.mainApp`. A implementação real vive no app; os testes usam um dublê.
public protocol LaunchAtLoginService: AnyObject {
    var status: LaunchAtLoginStatus { get }
    func register() throws
    func unregister() throws
    /// Abre Ajustes do Sistema → Geral → Itens de Início.
    func openSystemSettingsLoginItems()
}

/// Resultado de uma tentativa de ligar ou desligar, sempre conferido pela releitura do estado real.
public enum LaunchAtLoginOutcome: Equatable {
    /// Registrado e aprovado.
    case enabled
    /// Sem registro (desligado de fato).
    case disabled
    /// Registrado; falta a aprovação manual da pessoa nos Ajustes do Sistema.
    case needsApproval
    /// O macOS não encontra o app para registrá-lo (local não reconhecido).
    case notFound
    /// A operação falhou e o estado real é `status` (que pode não ser o pedido).
    case failed(message: String, status: LaunchAtLoginStatus)

    /// Valor a gravar na preferência depois da operação: sempre o estado real, nunca o pedido.
    public var registered: Bool {
        switch self {
        case .enabled, .needsApproval: return true
        case .disabled, .notFound: return false
        case .failed(_, let status): return status.isRegistered
        }
    }
}

/// Regras do "Iniciar com o macOS", sem AppKit, para poderem ser testadas sem tocar no launchd.
///
/// O estado do macOS é a fonte da verdade: a preferência em UserDefaults só espelha o que
/// `SMAppService` informa. Nada é registrado de novo em silêncio (se a pessoa removeu o item em
/// Ajustes do Sistema, o app respeita).
public final class LaunchAtLoginController {
    private let service: LaunchAtLoginService

    public init(service: LaunchAtLoginService) { self.service = service }

    public var status: LaunchAtLoginStatus { service.status }

    public func openSystemSettings() { service.openSystemSettingsLoginItems() }

    /// Liga ou desliga e devolve o estado conferido.
    public func setEnabled(_ enabled: Bool) -> LaunchAtLoginOutcome {
        enabled ? enable() : disable()
    }

    /// Usado por "Restaurar padrões": o padrão é desligado. Uma falha é devolvida, nunca ignorada.
    public func disableForReset() -> LaunchAtLoginOutcome { disable() }

    /// "Restaurar configurações padrão": remove o item de início e volta as preferências ao padrão.
    /// Se o macOS não confirmar a remoção, a preferência continua refletindo o registro que ficou
    /// (antes, `try?` ignorava o erro e a preferência dizia "desligado" com o app ainda registrado).
    @discardableResult
    public func resetPreferences(_ store: PreferencesStore) -> LaunchAtLoginOutcome {
        let outcome = disable()
        store.resetToDefaults()
        if outcome.registered { store.update { $0.launchAtLogin = true } }
        return outcome
    }

    /// Valor da preferência a gravar a partir do estado real, ou nil se já está sincronizada
    /// (abertura do app e da aba Geral; cobre remoção manual nos Ajustes, app movido ou atualizado).
    public static func reconciledPreference(stored: Bool, status: LaunchAtLoginStatus) -> Bool? {
        stored == status.isRegistered ? nil : status.isRegistered
    }

    private func enable() -> LaunchAtLoginOutcome {
        switch service.status {
        case .enabled: return .enabled
        // Já registrado: chamar `register()` de novo não aprova nada; a pessoa precisa aprovar nos Ajustes.
        case .requiresApproval: return .needsApproval
        case .notRegistered, .notFound: break
        }
        do {
            try service.register()
        } catch {
            let after = service.status
            switch after {
            case .enabled: return .enabled
            // O macOS lança erro quando o login item precisa de aprovação; o registro existe.
            case .requiresApproval: return .needsApproval
            case .notFound: return .failed(message: Self.describe(error), status: .notFound)
            case .notRegistered: return .failed(message: Self.describe(error), status: .notRegistered)
            }
        }
        switch service.status {
        case .enabled: return .enabled
        case .requiresApproval: return .needsApproval
        case .notFound: return .notFound
        case .notRegistered: return .failed(message: "", status: .notRegistered)
        }
    }

    private func disable() -> LaunchAtLoginOutcome {
        let before = service.status
        // `requiresApproval` também é um registro: precisa ser removido, senão volta a valer quando aprovado.
        guard before.isRegistered else { return .disabled }
        do {
            try service.unregister()
        } catch {
            let after = service.status
            if !after.isRegistered { return .disabled }
            return .failed(message: Self.describe(error), status: after)
        }
        let after = service.status
        return after.isRegistered ? .failed(message: "", status: after) : .disabled
    }

    private static func describe(_ error: Error) -> String {
        let text = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
        return String(text.prefix(300))
    }
}
