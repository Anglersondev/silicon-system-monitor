import Foundation

/// Aviso mostrado na tela Início ("Precisa de atenção"). Só condições que a pessoa pode entender e agir.
public enum HomeAlert: Equatable {
    /// Pressão de memória do kernel em Atenção ou Alta.
    case memoryPressure(PressureBand)
    /// Estado térmico Sério ou Crítico (o macOS já está reduzindo o desempenho).
    case thermal(ThermalLevel)
    /// Pouco espaço livre no volume principal.
    case lowDisk(volumeName: String, availableBytes: UInt64)
    /// Saúde da bateria abaixo do ponto em que a Apple recomenda serviço.
    case batteryHealth(percent: Double)
}

/// Regras puras da tela Início. Não coleta nada: recebe o que o `MetricsStore` já tem.
public enum HomeSummary {
    private static let gib: UInt64 = 1 << 30
    /// Limite de "pouco espaço": 5 % do volume, nunca abaixo de 10 GiB nem acima de 30 GiB
    /// (o macOS precisa de folga para atualizações, swap e snapshots locais).
    public static let minimumLowDiskThreshold: UInt64 = 10 * gib
    public static let maximumLowDiskThreshold: UInt64 = 30 * gib
    /// Abaixo disto a Apple recomenda serviço na bateria.
    public static let batteryServiceThreshold = 80.0

    public static func lowDiskThreshold(totalBytes: UInt64) -> UInt64 {
        let fivePercent = totalBytes / 20
        return min(max(fivePercent, minimumLowDiskThreshold), maximumLowDiskThreshold)
    }

    /// Volume principal: o de inicialização ("/"), depois o de dados, depois o primeiro interno, depois o primeiro.
    public static func primaryVolume(_ volumes: [VolumeInfo]) -> VolumeInfo? {
        volumes.first { $0.id == "/" }
            ?? volumes.first { $0.id == "/System/Volumes/Data" }
            ?? volumes.first { $0.isInternal && !$0.isRemovable }
            ?? volumes.first
    }

    /// Avisos na ordem em que aparecem. Valores ausentes (nil) nunca geram aviso.
    public static func alerts(pressure: MemoryPressureLevel?, thermal: ThermalLevel?,
                              volume: VolumeInfo?, battery: BatterySnapshot?) -> [HomeAlert] {
        var out: [HomeAlert] = []
        let band = PressureBand(pressure)
        if band == .attention || band == .high { out.append(.memoryPressure(band)) }
        if let thermal, thermal >= .serious { out.append(.thermal(thermal)) }
        if let v = volume, v.totalBytes > 0, v.availableBytes < lowDiskThreshold(totalBytes: v.totalBytes) {
            out.append(.lowDisk(volumeName: v.name, availableBytes: v.availableBytes))
        }
        if let b = battery, b.isPresent, let health = b.healthPercent, health.isFinite, health > 0,
           health < batteryServiceThreshold {
            out.append(.batteryHealth(percent: health))
        }
        return out
    }

    /// Média e pico de uma série (valores não finitos são ignorados). nil sem dados.
    public static func summarize(_ values: [Double]) -> (average: Double, peak: Double)? {
        let finite = values.filter(\.isFinite)
        guard let peak = finite.max() else { return nil }
        return (finite.reduce(0, +) / Double(finite.count), peak)
    }
}
