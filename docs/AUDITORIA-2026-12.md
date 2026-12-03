# Auditoria de dezembro de 2026 — Silicon System Monitor

Base: `main`, commit `6c23bebbd619967fbf318e9fef70c3fb5877610d` (1.0 build 2, 30/11/2026).
Versão pública mantida em 1.0 e build 2 (o número da build sobe só na publicação). Nada foi enviado ao GitHub: sem commit, push, PR ou release.

Ambiente da auditoria: contêiner Linux (sem macOS, Xcode, AppKit nem hardware Apple Silicon). O Core foi compilado e testado de verdade (Swift 5.10, Docker). O código do App e do Helper passou apenas pela verificação de sintaxe (`swiftc -parse`), porque depende de AppKit/IOKit. A seção "Pendente no Mac" lista o que precisa ser rodado no seu Mac.

## 1. Bugs encontrados, causa e correção

| # | Gravidade | Bug | Causa raiz | Correção | Teste de regressão |
| --- | --- | --- | --- | --- | --- |
| B1 | Alta | "Restaurar configurações padrão" podia deixar o app iniciando com o macOS enquanto a preferência dizia "desligado". | `try? setLaunchAtLogin(false)` descartava o erro e `resetToDefaults()` gravava `launchAtLogin = false` de qualquer forma. | `LaunchAtLoginController.resetPreferences`: desregistra, relê o estado e, se o macOS não confirmar, mantém a preferência ligada e mostra um aviso com o caminho para remover à mão. | `testResetWithUnregisterFailureKeepsPreferenceInSyncAndReportsIt`, `testResetUnregistersAndDefaultsToOff` |
| B2 | Alta | Um item "aguardando aprovação" nunca era removido. | `setLaunchAtLogin(false)` só chamava `unregister()` com status `.enabled`; `.requiresApproval` também é um registro. | Desligar remove qualquer registro (`enabled` ou `requiresApproval`). | `testDisableAlsoRemovesItemWaitingForApproval` |
| B3 | Média | Item aguardando aprovação aparecia como desligado; a pessoa não sabia que precisava aprovar. | A interface usava `status == .enabled` como único estado "ligado". | Checkbox marca qualquer registro; aviso e botão "Abrir Itens de Início…" (`SMAppService.openSystemSettingsLoginItems()`); alerta ao ligar quando o macOS pede aprovação. | `testEnableThatNeedsApprovalIsReportedAsPendingNotDisabled`, `testRegisterErrorWithApprovalPendingIsNotAFailure`, `testEnableWhilePendingApprovalDoesNotRegisterAgain` |
| B4 | Média | Preferência `launchAtLogin` dessincronizada do sistema (item removido nos Ajustes, app movido/atualizado ou aberto de uma imagem de disco). | A preferência só era gravada ao clicar e nunca relida. | Na abertura do app e da aba Geral, a preferência passa a espelhar o estado real. O app nunca registra de novo por conta própria. `notFound` tem mensagem própria (mover para Aplicativos). | `testPreferenceFollowsRealStatus`, `testAppNotFoundIsReported` |
| B5 | Baixa | Mensagem de erro do início automático duplicada ("Não foi possível alterar o item de login: Não foi possível alterar o início no login: …"). | O erro era embrulhado em `PlatformError` e de novo na interface. | O serviço repassa o erro do ServiceManagement; a interface formata uma vez. Chave órfã removida. | — (interface) |
| B6 | Média | Total de tráfego da sessão por interface ficava em 0 depois de reconectar um adaptador. | Linha de base fixa: quando o contador do kernel recomeçava, `c.rx >= base.rx ? … : 0`. | `SessionCounterTotal` trata a queda do contador como reinício. | `testSessionTotalSurvivesCounterReset` |
| B7 | Baixa | Barra lateral das Preferências mostrava "OptiStats". | Texto fixo herdado. | Usa `CFBundleName` ("Silicon System Monitor"), com quebra em duas linhas. | — (interface) |
| B8 | Baixa | Identificador de reserva da política de proteção era `app.optistats.OptiStats`; o bundle real é `dev.optistats.OptiStats`. | Resto de uma renomeação. | Reserva corrigida (só vale se `Bundle.main.bundleIdentifier` for nil). | — |

Nenhum problema novo encontrado no Helper. O que continua igual e foi conferido: socket Unix validado por `LOCAL_PEERCRED` contra o dono de `/dev/console`; protocolo de linha com tamanho máximo; apenas chaves fixas de ventoinha; watchdog, desconexão, sessão trocada e SIGTERM devolvem o automático; instalador com script constante e caminho passado por `quoted form of`. Os riscos S1/S2 da auditoria anterior (helper copiado sem verificação de assinatura; qualquer processo do usuário de console pode falar com o socket) continuam aceitos, como decidido em 27/11/2026, porque a instalação é ad hoc, sem Developer ID.

## 2. Iniciar com o macOS

- Implementação única: `SMAppService.mainApp` (`MacLaunchAtLoginService`), sem LaunchAgent próprio.
- Regras em `Packages/OptiStatsCore/Sources/OptiStatsCore/Platform/LaunchAtLogin.swift` (testáveis no Linux):
  - estados `enabled`, `requiresApproval`, `notRegistered` e `notFound`;
  - toda operação é confirmada relendo o estado (`LaunchAtLoginOutcome`);
  - a preferência sempre grava o estado real (`outcome.registered`).
- Padrão desligado em instalações novas (`Preferences().launchAtLogin == false`, coberto por teste).
- Ao iniciar pelo login o app cria só o ícone da barra; nenhuma janela é aberta (`AppDelegate` não abre janelas no `applicationDidFinishLaunching`).
- Reinício do Mac e atualização do app: o registro do `SMAppService.mainApp` pertence ao macOS e sobrevive a ambos. Se o macOS perder o registro (app movido para fora de um local reconhecido, cópia em imagem de disco), o app mostra o estado real e não registra de novo sozinho.
- Textos novos em pt-BR e inglês: "Iniciar com o macOS", aprovação pendente, app não encontrado, falha ao restaurar.

## 3. Debloat interno removido

Removidos depois de confirmar que não tinham outros consumidores:

- `App/OptiStats/Maintenance/DebloatPane.swift` (668 linhas) e `DebloatSupport.swift` (266);
- `App/OptiStats/Resources/debloat-catalog.txt` e as tabelas `Debloat.strings` (en e pt-BR);
- Core `Debloat/ServiceCatalog.swift` e `Debloat/UpstreamCatalog.swift`;
- em `MaintenanceSupport.swift`: `printDisabled`, `runAsAdmin` (osascript com launchctl), `MaintenancePaths` e `SnapshotStore`;
- chaves `maint.debloat.*`, `debloat.svc.*`, `debloat.warn.*` e `maint.tab.debloat`;
- aba "Debloat" da barra lateral (enum `Tab`, grupos e lista de painéis), destino `.debloat` da tela Início;
- testes `DebloatCatalogTests`, `DebloatTests` e `AuditDebloatSnapshotTests` (18 testes de código que deixou de existir);
- `docs/agent-briefs/DEBLOAT.md`.

Mantidos por terem outros consumidores: `SystemTool.run` (helper, Time Machine, purge), `MaintUI` (disco, RAM, ventoinhas), `runPurgeAsAdmin`.

Migração: o registro `~/Library/Application Support/OptiStats/debloat-snapshot.json` de quem usou a versão anterior não é apagado. Os serviços listados nele podem ser reativados no utilitário oficial. Isso está no README e no CHANGELOG.

## 4. macOS Debloat oficial no Terminal

- Ação única na tela Início: **macOS Debloat — Abre o utilitário oficial no Terminal** (ícone `terminal`), no lugar do antigo atalho.
- Comando exato, definido uma só vez em `OfficialDebloat.command`, com teste de integridade:
  `curl -fsSL https://raw.githubusercontent.com/OleksandrKrupko/mac-os-debloat/main/debloat | python3`
- Escolha técnica: arquivo `.command` em vez de AppleScript. O Terminal executa `.command` numa janela nova, interativa, com o TTY real, sem precisar da autorização de Automação (Apple Events) nem de entitlement com Hardened Runtime. O script oficial usa `reopen_tty_stdin()` para o curses ler o teclado depois do pipe.
- Segurança do temporário:
  - conteúdo fixo, sem nada interpolado;
  - pasta `$TMPDIR/SiliconSystemMonitor-Terminal/` com 0700, do próprio usuário e nunca um link (`lstat`);
  - arquivo criado com `O_CREAT|O_EXCL|O_NOFOLLOW` e permissão 0700;
  - a primeira linha do script se apaga (`rm -f -- "$0"`);
  - se o Terminal não abrir, o app apaga o arquivo na hora;
  - sobras com mais de 10 min são removidas na próxima abertura.
- Transparência: antes de abrir, um alerta mostra o comando, avisa que ele baixa a `main` atual do GitHub e que o app não pede senha, não usa sudo e não aplica presets. Há um botão "Ver projeto". Em macOS fora de 26/27 (as versões que o projeto documenta), um aviso extra. A janela do Terminal espera Return no fim para o resultado ficar visível. Falha ao abrir mostra o erro e o comando para colar manualmente.
- Nenhum `Process`, pipe, emulação de terminal, janela própria, senha ou sudo no app.
- Créditos e licença MIT do mac-os-debloat mantidos em `THIRD_PARTY_NOTICES.md`, README e site.

## 5. Desempenho

Medições: **não foram feitas**. `scripts/benchmark.sh` e `benchmark.py` dependem de macOS e do app compilado. Nenhum número de CPU, RAM, threads ou wakeups é informado aqui. As mudanças abaixo só removem trabalho; nenhuma acrescenta timer, thread ou coleta:

- Disco: a capacidade dos volumes, que obriga o APFS a calcular o espaço purgável, era lida a cada amostra (1 s no Tempo real com painel aberto). Agora é reaproveitada por até 30 s, ou até a lista de volumes montados mudar. A taxa de leitura e escrita continua a cada amostra. Teste: `testThrottleReusesValueUntilKeyChangesOrAges`.
- Janela "Todos os processos": nome e caminho são guardados por processo (pid + início), em vez de duas chamadas `proc_pidpath`/`proc_name` por processo a cada 3 s. O cache é limpo ao pausar ou fechar.
- Removidos cerca de 2.600 linhas de código e o catálogo embutido, que deixa de ser carregado.
- Conferido e mantido: agendador único (`SamplingCoordinator` + um `DispatchSourceTimer`), demandas canceladas ao ocultar painéis e janelas, pausa em repouso e bloqueio, ajuste por bateria, Modo de Pouca Energia e estado térmico, histórico limitado, valores com mais de 300 s mostrados como "—". Os únicos timers fora do agendador continuam sendo o heartbeat do helper (só com controle manual ativo) e o da janela de processos (só com ela visível).

## 6. Interface

- Preferências → Geral: "Iniciar com o macOS", com estado real, aviso de aprovação, botão para Itens de Início e texto de ajuda acessível (`setAccessibilityHelp`).
- Avisos de estado em cor de texto normal, não laranja: texto pequeno em laranja não atinge contraste suficiente.
- Tela Início: oito atalhos mantidos; o Debloat virou uma ação que explica e confirma antes de abrir o Terminal.
- Barra lateral com o nome do produto.
- Nenhuma animação ou efeito novo. Claro e Escuro, VoiceOver e navegação por teclado não puderam ser verificados visualmente aqui (ver pendências).

## 7. Testes e verificações executados

| Verificação | Resultado |
| --- | --- |
| `swift test --package-path Packages/OptiStatsCore` (Swift 5.10, Docker Linux) | **263 testes, 0 falhas, 0 pulados** (antes: 244, 1 pulado). 37 novos, 18 removidos com o código do Debloat. |
| `python3 scripts/check_localization.py` | OK (en e pt-BR com as mesmas chaves; nenhuma chave usada sem definição). |
| `python3 scripts/check_site.py` | OK. |
| `python3 scripts/generate_xcodeproj.py` | OK, 63 fontes e 7 tabelas de strings; o projeto foi regenerado (sem os arquivos do Debloat, com `DebloatTerminal.swift`). |
| `git diff --check` | OK. |
| `swiftc -parse` em todos os `.swift` de App, Helper e Tests | OK (só sintaxe). |
| `bash -n` no script `.command` (en e pt-BR), dentro dos testes | OK. |
| `scripts/check_hardware_regressions.sh` | **Não executado**: exige macOS. |
| `scripts/build_app.sh` | **Não executado**: exige macOS, `iconutil` e `codesign`. |
| `xcodebuild … Release … arm64` | **Não executado**: exige Xcode. |
| Benchmarks | **Não executados**: exigem o app em um Mac. |

Testes novos (`LaunchAtLoginAndDebloatTests.swift`):

- Estados do SMAppService, aprovação pendente, falha ao registrar e ao desregistrar.
- Restauração das preferências com e sem falha, padrão desligado e sincronização com o estado real.
- Comando oficial exato, arquivo `.command` (só o comando oficial, sem sudo, autoapagável, aspas balanceadas, sintaxe bash válida).
- Gravação segura (0700, recusa pasta que é link, não segue nem sobrescreve link plantado) e limpeza (só arquivos próprios, só os antigos).
- Launcher (abre o script fixo; falha ao abrir apaga o temporário; falha ao gravar não abre o Terminal).
- Remoção do Debloat interno: arquivos ausentes, nenhuma referência a catálogo, snapshot, launchctl ou admin, comando definido em um só lugar.
- Contador de sessão e cache de capacidade.

Nenhum teste toca em launchd, SMAppService, SMC, serviços do macOS ou no Terminal: tudo usa dublês e pastas temporárias.

## 8. Pendente no Mac (não validado aqui)

1. `xcodebuild -project OptiStats.xcodeproj -scheme OptiStats -configuration Release -destination 'platform=macOS,arch=arm64' -derivedDataPath build/xcode build CODE_SIGNING_ALLOWED=NO`: primeira compilação real do código AppKit alterado.
2. `swift test --package-path Packages/OptiStatsCore` no macOS (inclui o `bash -n` do script e os testes de permissão em `/var/folders`).
3. `scripts/check_hardware_regressions.sh` e `scripts/build_app.sh`.
4. Roteiro manual:
   1. Em Preferências → Geral, ligar "Iniciar com o macOS". Conferir em Ajustes do Sistema → Geral → Itens de Início, fazer logout e login (só o ícone da barra deve aparecer) e desligar.
   2. Ligar, remover o item nos Ajustes e reabrir a aba Geral: o checkbox deve aparecer desmarcado.
   3. Ligar e usar "Restaurar configurações padrão": o item deve sair dos Itens de Início.
   4. Na tela Início, clicar em macOS Debloat e depois em Abrir no Terminal. O Terminal deve abrir uma janela, o menu curses deve responder ao teclado e o `.command` não deve sobrar em `$TMPDIR/SiliconSystemMonitor-Terminal/`. No fim, Return fecha. Sair com `q` sem aplicar nada.
   5. Modo Claro e Escuro, VoiceOver nos novos controles e redimensionamento da janela de Preferências.
5. Benchmarks antes e depois (`scripts/benchmark.sh`) em Econômico, Equilibrado e Tempo real, com a janela aberta e fechada.
6. Limitação externa: o mac-os-debloat documenta macOS 26 e 27. Em macOS 13 a 15 ele pode não funcionar ou se comportar de outra forma; o app avisa, mas não valida o utilitário de terceiros. Se faltar `python3`, o macOS oferece instalar as Command Line Tools.

## 9. Arquivos

Novos:

- `App/OptiStats/Maintenance/DebloatTerminal.swift`
- `Packages/OptiStatsCore/Sources/OptiStatsCore/Platform/LaunchAtLogin.swift`
- `Packages/OptiStatsCore/Sources/OptiStatsCore/Maintenance/OfficialDebloat.swift`
- `Packages/OptiStatsCore/Sources/OptiStatsCore/Foundation/SampleCaches.swift`
- `Packages/OptiStatsCore/Tests/OptiStatsCoreTests/LaunchAtLoginAndDebloatTests.swift`
- `docs/AUDITORIA-2026-12.md`

Alterados:

- App: `Maintenance/MaintenanceSupport.swift`, `Maintenance/ProcessBrowserWindowController.swift`, `Maintenance/RamAdvancedSupport.swift` (comentário), `Platform/DiskCollector.swift`, `Platform/MacPlatform.swift`, `Platform/NetworkCollector.swift`, `Preferences/GeneralPrefsPane.swift`, `Preferences/HomePane.swift`, `Preferences/PreferencesWindowController.swift`, `Services/AppEnvironment.swift`, `Shell/AppDelegate.swift` (comentário), `UI/Kit/Localizer.swift`.
- Strings: `Resources/{en,pt-BR}.lproj/{Maintenance,Platform,Shell}.strings`.
- Core: `Platform/PlatformContracts.swift`; testes `AuditRegressionTests.swift`.
- Projeto: `OptiStats.xcodeproj/project.pbxproj`.
- Documentação: `README.md`, `README.pt-BR.md`, `CHANGELOG.md`, `THIRD_PARTY_NOTICES.md`, `docs/ARCHITECTURE.md`, `docs/agent-briefs/MAINTENANCE.md`, `site/index.html`, `site/pt-br/index.html`.

Removidos: ver a seção 3.

## 10. Como compilar e gerar o app

No Mac (Apple Silicon, macOS 13 ou posterior), na pasta extraída:

```sh
python3 scripts/check_localization.py
python3 scripts/check_site.py
python3 scripts/generate_xcodeproj.py          # só necessário se adicionar ou remover arquivos
swift test --package-path Packages/OptiStatsCore   # exige Xcode completo (XCTest)
scripts/check_hardware_regressions.sh
./scripts/build_app.sh                          # gera build/Silicon System Monitor.app (assinatura ad hoc)
# ou, com Xcode:
xcodebuild -project OptiStats.xcodeproj -scheme OptiStats -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/xcode build CODE_SIGNING_ALLOWED=NO
scripts/make_dmg.sh "build/xcode/Build/Products/Release/Silicon System Monitor.app" build/dist/Silicon-System-Monitor-1.0.dmg
```
