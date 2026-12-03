import Foundation

/// Total acumulado de um contador cumulativo (bytes de rede) desde a primeira leitura.
///
/// Corrige o caso em que a interface é recriada (adaptador USB/Thunderbolt reconectado, VPN, despertar):
/// o contador do kernel recomeça de zero e o total da sessão ficava preso em 0 até ultrapassar a linha de
/// base antiga. Agora uma queda do contador é tratada como reinício e o tráfego novo continua somando.
public struct SessionCounterTotal: Equatable {
    private var last: UInt64?
    public private(set) var total: UInt64 = 0

    public init() {}

    @discardableResult
    public mutating func update(_ value: UInt64) -> UInt64 {
        if let prev = last {
            total &+= value >= prev ? value - prev : value
        }
        last = value
        return total
    }
}

/// Valor caro reaproveitado enquanto a chave não muda e a idade não passa de `maxAge`.
///
/// Usado na capacidade dos volumes: `volumeAvailableCapacityForImportantUsage` pode custar milissegundos
/// (o APFS calcula o espaço purgável), e o espaço livre muda devagar. A lista de volumes montados (barata)
/// é a chave: montar ou ejetar um volume invalida o cache na hora.
public struct KeyedThrottle<Key: Equatable, Value> {
    public let maxAge: TimeInterval
    private var cached: (key: Key, value: Value, at: TimeInterval)?

    public init(maxAge: TimeInterval) { self.maxAge = maxAge }

    public mutating func value(key: Key, now: TimeInterval, compute: () -> Value) -> Value {
        if let c = cached, c.key == key, now >= c.at, now - c.at < maxAge { return c.value }
        let v = compute()
        cached = (key, v, now)
        return v
    }

    public mutating func invalidate() { cached = nil }
}
