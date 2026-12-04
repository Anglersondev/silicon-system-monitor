# Changelog

## Unreleased

- Removed the storage cleanup and file analysis tools; disk space and activity monitoring remain available.
- Refined the Home dashboard, sidebar and native cards without adding animations or collectors.

## Silicon System Monitor 1.0 (build 3 — 2026-12-03)

- **Start with macOS** (Preferences → General) now handles every `SMAppService` state. An item waiting for approval is shown as pending, with a button to System Settings → General → Login Items, instead of looking disabled. Turning the option off also removes a registration that is waiting for approval. Every change is confirmed by reading the real state, and the stored preference follows macOS (for example after removing the item in System Settings, moving or updating the app). It stays off on new installations and opens no windows at login.
- **Restore Default Settings** no longer ignores a failure to remove the login item (`try?`). If macOS does not confirm the removal, the preference keeps reflecting it and the app explains how to remove it manually.
- **Debloat**: the built-in service manager was removed (catalog, presets, checkboxes, Apply, launchctl management, restore screen, catalog updater, admin prompt and its Preferences tab). Home now has **macOS Debloat**, which opens Terminal and runs exactly the official command `curl -fsSL https://raw.githubusercontent.com/OleksandrKrupko/mac-os-debloat/main/debloat | python3` in a real interactive session. The app shows the command first, explains that it downloads the current `main` branch, and warns on macOS versions the project does not document (it documents 26 and 27). The existing `debloat-snapshot.json` restore record is kept on disk.
- Disk: volume capacity is reused for up to 30 s while the list of mounted volumes is unchanged, instead of asking APFS for purgeable space on every sample (every 1 s in Real-time with a panel open).
- Network: per-interface session totals keep counting after the interface counter restarts (reconnected adapter), instead of showing 0.
- All Processes window: process name and path are cached per process (pid + start time) instead of being read again for every process every 3 s.
- Preferences sidebar shows the product name instead of the old “OptiStats” label.
- 37 new tests (login item states and reset, Terminal launcher, temporary file safety, official command integrity, removal of the internal Debloat, counters and cache); 18 tests of the removed Debloat code were deleted with it.

## Silicon System Monitor 1.0 (build 2 — 2026-11-30)

- Incorporates the supplied OptiStats audit v3 update while retaining Silicon System Monitor branding and the MIT license.
- New Home screen with CPU, memory, storage and battery or power cards, CPU/GPU history, attention notices and quick actions.
- Preferences sidebar grouped by overview, monitoring, maintenance and system; simplified memory popover.
- Fixes opening the memory optimizer when no memory indicator is configured in the menu bar.
- Battery collector reads only the registry keys used by the app.
- Adds nine Home summary tests; preserves the prior audit regression coverage.

## Silicon System Monitor 1.0 (build 1)

- First macOS release under the Silicon System Monitor name and MIT license.
- Includes the corrected OptiStats audit source, with changes to sampling, fan fallback and maintenance recovery.
- Includes a new app icon, bilingual documentation and a GitHub Pages site.

## OptiStats history

## 1.2 — correções da auditoria (não publicada; build não alterada)

- Smart Boost: a sondagem não volta ao controle manual sob pressão térmica crítica nem assume uma ventoinha que outro controlador colocou em Manual.
- Debloat: estado ilegível do launchctl nunca apaga a informação de restauração; registro corrompido é preservado ao lado e nada é alterado; um serviço reativado por terceiros e desativado de novo pelo app volta a ser restaurável; relatório marca "Não verificado".
- Limpeza: itens sob pasta que seja link simbólico (ex.: `~/.cache` apontando para Documentos) nunca vão para a Lixeira.
- Todos os processos: Finder, Dock, janela de login, componentes do sistema, o próprio OptiStats e processos sem app não podem ser encerrados; recusa ou processo já encerrado agora são informados; a janela para de amostrar quando minimizada, encoberta ou com a tela bloqueada.
- Barra de menus: valores com mais de 300 s (coletor suspenso ou parado) aparecem como "—" em vez de parecerem atuais.
- CPU, disco, rede e potência do IOReport continuam aparecendo com o maior intervalo agendado (120 s); a energia (Wh) deixa de ficar em 0 com leituras a cada 30 s ou mais.
- Tipos SMC `sp*` decodificados com sinal (valores negativos não viram números enormes).
- Amostragem: ao despertar na tela de bloqueio continua em pausa até o desbloqueio; a pausa não acorda coletores parados; uma suspensão enfileirada é ignorada se a demanda voltou.
- Preferências corrompidas são copiadas para uma chave de backup antes de voltar ao padrão.
- Disco lê só a chave `Statistics` do driver, sem copiar o dicionário inteiro.
- 29 testes de regressão novos (`AuditRegressionTests`); ver `RELATORIO-AUDITORIA.md`.

## 1.2 — atualização de temperatura (build 2)

- Corrigida a atualização das temperaturas da CPU e GPU quando aparecem juntas em um indicador empilhado.
- A barra mantém a última temperatura medida, marcada com asterisco, por até um minuto se uma amostra falhar.
- Indicadores configurados só para temperatura deixam de consultar a utilização de CPU ou GPU em segundo plano.

## 1.2

- CI em Apple Silicon para macOS 26 e 27, com build, testes e validação do pacote.
- Retorno a Automático diante de leitura de RPM desatualizada, pressão térmica crítica ou perda do controle manual.
- Detecção de outro controlador, tratamento da chave de modo por ventoinha e recuperação de interrupções durante uma escrita.
- Helper sem consultas periódicas quando em repouso, conexão SMC compartilhada por demanda e atualização de RPM sem recalcular o histórico térmico.
- DMG com SHA-256, preservação das assinaturas, suporte opcional à notarização e publicação do site vinculada à release estável.

## 1.0 — interface e seleção manual de apps

- Painéis com cartões nativos, cabeçalhos com ícones e tipografia consistente; preferências com títulos fixos e navegação mais legível.
- Detalhes técnicos da memória recolhíveis e seleção com quantidade/consumo dos apps, sem novos coletores, timers ou dependências.
- Corrige a ausência da ação de encerrar quando nenhum app atende aos filtros de recomendação.
- Escolher apps lista aplicativos elegíveis sem exigir 300 MB, uma hora de inatividade ou pressão de memória.
- Encerrar selecionados permanece visível; pede confirmação e encerramento normal, preservando proteções e revalidação de identidade.
- Gerenciador de memória no início do painel, botões em duas linhas e explicação para listas vazias.

## 1.0 (2026-11-02)

- Remove o teste beta e o bloqueio de controle; mantém instalação opcional do helper e permissão manual explícita.
- Lembra Manual/100% por modelo e macOS e reaplica na abertura e após repouso. Automático apaga a escolha salva.
- Mantém os alvos manuais usando o heartbeat já existente caso o firmware os altere; Automático cancela essa manutenção.
- Tenta Ftst quando a escrita de modo é aceita sem assumir controle; restaura modos 0/3 e alvos próprios, detectando falhas de escrita.
- Corrige médias de CPU contaminadas por valores 1,5/2,2; prioriza TCMb/TCMz e separa fallback HID por classe de zona.
- Preserva idade real das temperaturas quando ventoinhas ou sensores elétricos publicam dados.
- Revisão de apps inativos inspirada no Dusty, sem novo polling nem dependências. Protege terminais, máquinas virtuais e contêineres.
- Histórico de crescimento de RAM reinicia quando o processo do app muda; notificações de atividade não atravessam reinícios.
- Liberação de objetos temporários por ciclo de coleta; benchmark mede CPU por intervalo, RSS e footprint físico.
- Catálogo Debloat conferido com upstream 1f3b1c82ddb12c0e333310c0d6c675f792320d12; atualizador manual preservado.
- README, site bilíngue, metadados SEO e instruções atualizados. Versão pública permanece 1.0; helper build 4.
