![Arte do Silicon System Monitor](docs/images/silicon-system-monitor-cover.jpg)

# Silicon System Monitor

Monitor nativo de sistema para a barra de menus do macOS em Macs com Apple Silicon. Acompanhe CPU, GPU, RAM, temperaturas e rotação das ventoinhas. Nos modelos compatíveis, o controle de ventoinhas é opcional. Desenvolvido em Swift e AppKit.

[English](README.md)

## macOS 1.0

A versão 1.0 está em preparação. O instalador em formato DMG e o arquivo de verificação SHA-256 estarão disponíveis no GitHub Releases. [Releases](https://github.com/Anglersondev/silicon-system-monitor/releases)

## Monitoramento e controles

- **Atividade do sistema** — CPU, GPU, memória, bateria, energia, disco e rede na barra de menus.
- **Sensores** — Leituras de temperatura e rotação das ventoinhas, com histórico das métricas disponíveis.
- **Controle de ventoinhas** — Modos Manual e Smart Boost nos Macs compatíveis, por meio de um componente auxiliar opcional. A leitura da rotação funciona sem instalar esse componente.
- **Revisão de memória** — Consulte a pressão de memória e veja quais apps mais usam RAM antes de decidir se quer encerrá-los.

O app é voltado para Macs com Apple Silicon e macOS 13 ou posterior. As leituras e os controles disponíveis variam conforme o modelo do Mac.

## Créditos

Silicon System Monitor dá continuidade ao OptiStats. Stats, de exelban, foi a principal referência. Dusty inspirou a revisão de memória e mac-os-debloat forneceu o catálogo opcional de serviços. [OptiStats](https://github.com/Anglersondev/OptiStats) · [Stats](https://github.com/exelban/stats) · [Dusty](https://github.com/yagcioglutoprak/dusty) · [mac-os-debloat](https://github.com/OleksandrKrupko/mac-os-debloat)
