# Silicon System Monitor

![Arte do Silicon System Monitor](docs/images/silicon-system-monitor-cover.jpg)

**Acompanhe CPU, GPU, RAM, temperaturas e ventoinhas na barra de menus do macOS.** O Silicon System Monitor é um utilitário de código aberto para Macs com Apple Silicon, desenvolvido em Swift e AppKit. Escolha os indicadores que quer acompanhar, consulte os gráficos quando precisar de contexto e controle as ventoinhas nos modelos compatíveis com um componente auxiliar opcional.

[Baixar para macOS](https://github.com/Anglersondev/silicon-system-monitor/releases) · [English](README.md) · [Relatar um problema](https://github.com/Anglersondev/silicon-system-monitor/issues/new)

## Tela Início

Abra **Preferências → Início** para ver CPU, memória, espaço livre e bateria ou consumo, histórico de CPU/GPU, avisos e oito ações rápidas. A barra lateral agrupa monitoramento, manutenção e sistema. A tela usa os coletores e o histórico existentes e para de pedir leituras quando a janela fica oculta ou minimizada.

## O que você pode monitorar

| Área | O que o Silicon System Monitor mostra |
| --- | --- |
| CPU e GPU | Utilização em tempo real, atividade recente e detalhes dos sensores e contadores que o Mac disponibiliza. |
| Memória | Uso de RAM, pressão de memória, swap e memória agrupada por app, incluindo processos auxiliares. |
| Temperaturas e ventoinhas | Sensores de temperatura disponíveis, rotação em RPM e histórico das leituras compatíveis. |
| Bateria e energia | Estado da bateria e leituras de potência e energia fornecidas pelo hardware. |
| Disco e rede | Armazenamento, atividade de disco e taxas de envio e recebimento pela rede. |

Escolha um perfil de amostragem econômico, equilibrado, em tempo real ou personalizado. Os coletores compartilham um agendador, leem os dados sob demanda e mantêm um histórico de tamanho limitado. A interface está disponível em português brasileiro e inglês.

## Controles e manutenção opcionais

- **Controle de ventoinhas.** A leitura de RPM funciona no modo somente leitura por padrão. Nos Macs compatíveis, o componente auxiliar habilita os modos Manual, 100% e Smart Boost. Selecione Automático para devolver o controle ao macOS. O Smart Boost também volta para Automático quando a leitura de RPM deixa de ser atualizada ou a pressão térmica chega ao nível crítico.
- **Revisão de memória.** Consulte os apps que mais usam RAM, revise apps grandes que ficaram em segundo plano e escolha quais devem receber um pedido normal de encerramento. Processos essenciais e apps protegidos ficam fora dessa seleção.
- **Revisão de armazenamento.** Consulte o uso do disco e analise caches e candidatos à limpeza antes de escolher o que mandar para a Lixeira.
- **Iniciar com o macOS.** Ative **Preferências → Geral → Iniciar com o macOS** para o monitoramento começar na barra de menus depois do login, sem abrir janelas. Vem desligado em instalações novas e usa os itens de início do macOS (`SMAppService`). Se o macOS pedir aprovação, o app avisa e abre **Ajustes do Sistema → Geral → Itens de Início**.
- **macOS Debloat.** **Início → macOS Debloat** abre o Terminal e executa o comando oficial publicado pelo autor do [mac-os-debloat](https://github.com/OleksandrKrupko/mac-os-debloat):

  ```sh
  curl -fsSL https://raw.githubusercontent.com/OleksandrKrupko/mac-os-debloat/main/debloat | python3
  ```

  O comando baixa e executa a branch `main` atual do GitHub. O Silicon System Monitor apenas abre o Terminal: não inclui o script, não pede sua senha, não usa `sudo` e não aplica presets. O próprio utilitário oficial mostra as opções e os pedidos de senha. O projeto documenta suporte ao macOS 26 e 27 e emite um aviso nas outras versões, então ele não está validado em todas as versões do macOS que o Silicon System Monitor suporta. Serviços desativados pelo Debloat interno de versões anteriores continuam como estão. O registro de restauração permanece em `~/Library/Application Support/OptiStats/debloat-snapshot.json`, e o utilitário oficial pode reativá-los.

## Compatibilidade

| Requisito | Suporte |
| --- | --- |
| Mac | Apple Silicon, arm64 |
| Sistema | macOS 13 Ventura ou posterior |
| Idiomas | Português brasileiro e inglês |
| Sensores e ventoinhas | Variam por modelo. Alterar a rotação exige hardware compatível e o componente auxiliar opcional. |

O monitoramento é feito no próprio Mac e o app não faz requisições de rede. A ação opcional do macOS Debloat executa o comando oficial no Terminal, que baixa o utilitário do GitHub.

## Instalar no Mac

1. Baixe o `Silicon-System-Monitor-1.0.dmg` e o arquivo `.sha256` correspondente no [GitHub Releases](https://github.com/Anglersondev/silicon-system-monitor/releases).
2. Na pasta que contém os dois arquivos, verifique o download.

   ```sh
   shasum -a 256 -c Silicon-System-Monitor-1.0.dmg.sha256
   ```

3. Abra o DMG e arraste **Silicon System Monitor** para **Aplicativos**.
4. Abra o app e escolha os indicadores em **Preferências → Barra de menus**. Se você já usa o OptiStats, encerre-o antes de abrir o sucessor.

As notas da versão informam o tipo de assinatura do instalador e as limitações conhecidas de hardware.

## Compilar a partir do código

A compilação nativa funciona com as Ferramentas de Linha de Comando do macOS. Use o Xcode completo para compilar pelo projeto e executar a suíte XCTest no macOS.

```sh
./scripts/build_app.sh
swift test --package-path Packages/OptiStatsCore
python3 scripts/check_localization.py
python3 scripts/check_site.py
```

| Código | Responsabilidade |
| --- | --- |
| [App](App/OptiStats) | Interface AppKit, indicadores, coletores do macOS e preferências. |
| [Núcleo](Packages/OptiStatsCore) | Amostragem, cálculo de métricas e políticas de memória, manutenção e ventoinhas. |
| [Componente auxiliar](Helper/OptiStatsHelper) | Serviço opcional com privilégios para ajustar ventoinhas em hardware compatível. |
| [Testes](Tests/HardwareRegression) | Regressões com controle de ventoinha simulado e teste de leitura de telemetria. |

[Arquitetura](docs/ARCHITECTURE.md) · [Histórico de mudanças](CHANGELOG.md) · [CI](https://github.com/Anglersondev/silicon-system-monitor/actions)

## Suporte

Ao relatar um problema, inclua a versão do app, a versão do macOS, o modelo do Mac ou do chip, os módulos ativos e os passos para reproduzir. Para problemas de sensores ou ventoinhas, inclua a leitura e o modo exibidos. [Abrir uma issue](https://github.com/Anglersondev/silicon-system-monitor/issues/new)

## Créditos e licença

O Silicon System Monitor é mantido por Anglerson e dá continuidade ao [OptiStats](https://github.com/Anglersondev/OptiStats). O [Stats, de exelban](https://github.com/exelban/stats), foi a referência principal de monitoramento para macOS. O [Dusty](https://github.com/yagcioglutoprak/dusty) inspirou a revisão de memória. O [mac-os-debloat](https://github.com/OleksandrKrupko/mac-os-debloat), de Oleksandr Krupko, é o utilitário oficial que o app abre no Terminal.

[Licença MIT](LICENSE) · [Avisos de terceiros](THIRD_PARTY_NOTICES.md)
