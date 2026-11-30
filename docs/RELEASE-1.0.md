# Silicon System Monitor 1.0 for macOS

Silicon System Monitor 1.0, build 2 (2026-11-30), incorporates the supplied OptiStats audit v3 update. This replaces build 1 of the same public 1.0 release. The app keeps its Silicon System Monitor name, icon and MIT license.

## In this release

- New Home screen with CPU, memory, disk and battery or power cards, CPU/GPU history, attention notices and eight quick actions.
- Grouped Preferences sidebar and a cleaner memory popover.
- Correct memory optimizer opening even without a RAM menu bar indicator.
- Battery collection restricted to the registry keys the app uses.

- Live CPU, GPU, RAM, temperatures, power, battery, disk and network readings in the menu bar.
- Fan RPM monitoring and optional Manual, 100% and Smart Boost controls on supported Macs.
- Memory pressure review, grouped app usage and optional storage and service maintenance.
- Audit fixes for Smart Boost fallback, service restoration records, cleanup paths, stale readings and sampling across system sleep and screen lock.
- English and Brazilian Portuguese documentation and a new app icon.

## Install

Requires a Mac with Apple silicon and macOS 13 Ventura or later. Download the DMG and its SHA-256 file, verify them with `shasum -a 256 -c Silicon-System-Monitor-1.0.dmg.sha256`, then drag **Silicon System Monitor** into **Applications**. If OptiStats is open, quit it before launching Silicon System Monitor.

The app is signed ad hoc and the DMG is distributed without Apple notarization. Sensor readings and fan control vary by hardware. The optional helper is required to write supported fan settings.

The **Source code** archives are generated from the `v1.0` tag. The repository includes build instructions, the MIT license and third-party notices.

## Português do Brasil

A versão **1.0, build 2**, de 30/11/2026, substitui o instalador anterior da mesma release. Inclui a auditoria v3 enviada pelo autor, a nova tela Início com resumo do Mac, gráficos, avisos e oito atalhos, a navegação agrupada e o popover de memória simplificado. Mantém o nome, o ícone e a licença MIT do Silicon System Monitor.

Baixe o DMG e seu SHA-256, confira o hash e arraste o app para Aplicativos. Feche a versão anterior antes de substituir o app. Requer Apple Silicon e macOS 13 ou posterior; assinatura ad hoc, sem notarização da Apple.

[README em português](https://github.com/Anglersondev/silicon-system-monitor/blob/main/README.pt-BR.md)
