import Foundation

/// Estado de repouso e de bloqueio de tela que decide se a amostragem roda.
///
/// Antes, `didWake` retomava a amostragem sempre. Com "pedir senha ao despertar" (o padrão), o Mac acorda
/// na tela de bloqueio e os coletores voltavam a rodar ali até o desbloqueio, contrariando a regra
/// "pausa com tela bloqueada". Este estado só libera a amostragem com o Mac acordado E desbloqueado.
public struct SessionActivityState: Equatable {
    public private(set) var asleep = false
    public private(set) var screenLocked = false

    public init() {}

    public var shouldSample: Bool { !asleep && !screenLocked }

    /// Aplica um evento. `lockedNow` é a leitura real do bloqueio ao despertar; `nil` (desconhecida) conta
    /// como desbloqueado, para que uma notificação perdida nunca deixe a amostragem presa em pausa.
    public mutating func apply(_ event: SystemEvent, lockedNow: Bool? = nil) {
        switch event {
        case .willSleep: asleep = true
        case .didWake: asleep = false; screenLocked = lockedNow ?? false
        case .screenLocked: screenLocked = true
        case .screenUnlocked: asleep = false; screenLocked = false   // desbloqueio implica Mac acordado
        default: break
        }
    }
}
