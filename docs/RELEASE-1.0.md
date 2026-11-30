**Updated November 30, 2026 · Version 1.0 · Build 2**

A native macOS menu bar monitor for Apple silicon, built with Swift and AppKit. This update brings a new Home overview and the supplied audit v3 improvements to Silicon System Monitor.

## What’s new

- **Home overview:** CPU, memory, free disk space and battery or power cards, CPU/GPU history, attention notices and eight quick actions.
- **Cleaner navigation:** grouped Preferences sidebar and a simplified memory popover.
- **Fixes:** opening the memory optimizer without a RAM menu bar indicator, plus selective battery registry reads.
- **Monitoring:** CPU, GPU, RAM, temperatures, fans, battery, power, disk and network; optional fan control on supported Macs.
- **Languages:** English and Brazilian Portuguese.

## Download and install

Requires **Apple silicon and macOS 13 Ventura or later**. Download `Silicon-System-Monitor-1.0.dmg` and its `.sha256` file below. Verify the download, quit the previous app, then drag **Silicon System Monitor** into **Applications**.

```sh
shasum -a 256 -c Silicon-System-Monitor-1.0.dmg.sha256
```

The app is signed ad hoc, without Apple notarization. Sensor availability and fan control vary by Mac; fan writes require the optional helper.

## Validation

244 Core tests passed on Linux and both macOS CI environments. Both Xcode builds and 47 hardware regression checks per macOS environment passed. Hardware regression checks do not write to physical fans.

## Português do Brasil

**Atualizado em 30/11/2026 · Versão 1.0 · Build 2**

Monitor nativo para Apple Silicon, com CPU, GPU, RAM, temperaturas, ventoinhas, bateria, consumo, disco e rede na barra de menus.

### Novidades

- **Tela Início:** resumo do Mac, histórico de CPU/GPU, avisos e oito ações rápidas.
- **Interface organizada:** barra lateral agrupada e painel de memória simplificado.
- **Correções:** abertura do otimizador sem indicador de RAM na barra e leitura seletiva dos dados da bateria. Inclui as melhorias da auditoria v3.
- **Validação:** 244 testes aprovados no Linux e nos dois ambientes macOS; builds Xcode e verificações de hardware aprovados.

### Instalação

Baixe o **DMG** e o **SHA-256** nos arquivos abaixo. Confira o hash com o comando acima, feche o app anterior e arraste o novo para **Aplicativos**. Requer **Apple Silicon e macOS 13 ou posterior**. Assinatura ad hoc, sem notarização da Apple; sensores e controle de ventoinhas dependem do hardware.

Esta build substitui o instalador anterior e mantém apenas a release pública **1.0**.

[Português](https://github.com/Anglersondev/silicon-system-monitor/blob/main/README.pt-BR.md) · [English](https://github.com/Anglersondev/silicon-system-monitor/blob/main/README.md) · [Website](https://anglersondev.github.io/silicon-system-monitor/) · [MIT license](https://github.com/Anglersondev/silicon-system-monitor/blob/main/LICENSE)
