> Relatório histórico fornecido com o ZIP OptiStats-Auditoria-Corrigida-v3.zip. As versões, licenças, decisões e resultados descritos abaixo se referem à auditoria original. A integração no Silicon System Monitor é publicada como 1.0 build 2, sob a licença MIT existente; as verificações desta integração constam em docs/VALIDACAO-1.0.md.

# Relatório de auditoria e correção: OptiStats 1.2 (build 2)

| Item | Valor |
|---|---|
| Base auditada | `main`, commit `089bc267483bbb2c09433f0a70806b58d9f86024` (2026-11-21, "Keep the temperature update in OptiStats 1.2 build 2") |
| Versão | 1.2, build 2 (numeração mantida, como combinado; a build não foi incrementada) |
| Data | 2026-11-27 (revisões v2 e v3 em 2026-11-28) |
| Revisão v2 | Ajuste de leitura da bateria (`BatteryCollector`) e correção do item sobre `ProcessCollector`, que já tinha cache de bundle. Além disso, o CHANGELOG ganhou uma linha sobre a bateria. Nada mais mudou em relação à v1 |
| Revisão v3 | Novo visual pedido pelo usuário e aprovado em protótipo: barra lateral agrupada, tela Início e popover de memória mais limpo (seção 7). Correção B16 encontrada no caminho. 9 testes novos (`HomeSummaryTests`) |
| Ambiente da auditoria | Contêiner Linux x86_64, Swift 5.10 (imagem oficial `swift:5.10` via Docker). Sem macOS, Xcode ou hardware Apple |
| Operações remotas | Nenhuma. Sem commit, push, branch remota, pull request, release ou issue. Só leitura local do clone |
| Entrega | `OptiStats-Auditoria-Corrigida-v3.zip` com o projeto inteiro atualizado |

---

## 1. Diagnóstico

**Arquitetura.** O projeto é dividido em três partes:

- `Packages/OptiStatsCore`: núcleo SwiftPM puro (Foundation/Dispatch). Fórmulas, modelos, agendador, política de proteção, Smart Boost, catálogo Debloat, regras de limpeza. É testável em Linux.
- `App/OptiStats`: app AppKit de barra de menus. Coletores (sysctl, Mach, libproc, IOKit/SMC/HID/IOReport), popovers, preferências, manutenção.
- `Helper/OptiStatsHelper`: daemon root opcional. Socket Unix local com validação por `LOCAL_PEERCRED`, lista fixa de chaves de ventoinha, watchdog que devolve o modo automático.

**Estado geral.** O desenho é conservador e bem cuidado: um único timer coordena a amostragem por demanda, não há encerramento forçado nem otimização automática, o helper restaura o automático ao perder a conexão e os comandos de administrador do Debloat aceitam só um conjunto fixo de caracteres. Os problemas encontrados estão nas bordas: transições de estado (sondagem do Smart Boost), caminhos de falha (launchctl ilegível, registro corrompido, preferências corrompidas), limites de tempo incompatíveis com o teto de 120 s da política e proteção aplicada de forma diferente entre telas.

**Método.**

1. Leitura de todos os módulos do Core, App e Helper, além de README, docs, CHANGELOG, CI e scripts.
2. Para cada suspeita, um teste executado **contra o código original**. Onde a lógica original estava dentro de código AppKit (Debloat), ela foi transcrita fielmente num arquivo auxiliar usado só na reprodução, fora da entrega.
3. Correção mínima, repetição do teste e da suíte completa.

**Números.**

| Execução | Testes | Falhas |
|---|---|---|
| Suíte existente na base | 206 | 0 |
| Novos testes de regressão contra a base | 29 | 17 testes falham (30 asserções) |
| Suíte completa após as correções | 235 | 0 |
| Suíte completa na v3 (com `HomeSummaryTests`) | 244 | 0 |

Nenhum bug P0 foi encontrado.

**Classificação usada.** P0: perda de dados irreversível, dano físico ou falha de segurança crítica explorável. P1: perda de dados recuperável, ação perigosa permitida, quebra de contrato de segurança ou risco de segurança alto. P2: comportamento errado visível ou perda de informação de recuperação em caso de falha. P3: custo desnecessário, valor errado em casos raros ou robustez.

---

## 2. Bugs

### Resumo

| ID | Sev. | Área | Arquivo principal | Resumo | Teste de regressão | Resultado |
|---|---|---|---|---|---|---|
| B01 | P1 | Ventoinhas | `Fan/SmartBoostController.swift` | Sondagem volta ao Manual sob pressão térmica crítica e assume ventoinha de outro controlador | `AuditSmartBoostTests` (2) | Falha na base, passa |
| B02 | P1 | Debloat | `Maintenance/DebloatPane.swift` | launchctl ilegível apaga a informação de restauração e informa "OK" falso | `AuditDebloatSnapshotTests` (3) | Falha na base, passa |
| B03 | P1 | Limpeza | `Storage/CleanupPolicy.swift` | Pasta intermediária que é link simbólico permite mandar documentos para a Lixeira | `AuditCleanupSymlinkTests` (3) | Falha na base, passa |
| B04 | P1 | Processos | `Maintenance/ProcessBrowserWindowController.swift` | Janela "Todos os processos" permite encerrar Finder, Dock, janela de login e componentes do sistema; recusa silenciosa | `AuditManualQuitProtectionTests` (1, regra) | Regra validada; ligação AppKit só com verificação de sintaxe |
| B05 | P2 | Barra | `Store/MetricsStore.swift`, `MenuBar/MenuBarFormatter.swift` | Valores antigos continuam na barra como se fossem atuais | `AuditStaleDisplayTests` (3) | Falha na base, passa |
| B06 | P2 | Amostragem | `CPU/CPUMath.swift`, `Power/EnergyIntegrator.swift`, `Platform/IOReportEnergy.swift` | CPU, disco, rede e potência IOReport somem no maior intervalo agendado (120 s) | `AuditDecoderAndRateTests` (2) | Falha na base, passa |
| B07 | P2 | Energia | `Platform/PowerCollector.swift` | Energia (Wh) fica em 0 com cobertura 0% quando a potência é lida a cada 30 s ou mais | `AuditEnergyGapTests` (3) | Falha na base, passa |
| B08 | P2 | Debloat | `Maintenance/MaintenanceSupport.swift` | Registro de restauração corrompido é sobrescrito na próxima aplicação | `testSnapshotRoundTripsThroughJSON` (parcial) | Lógica AppKit só com verificação de sintaxe |
| B09 | P2 | Debloat | `Debloat/ServiceCatalog.swift` | Serviço reativado por terceiros e desativado de novo pelo app deixa de ser restaurável | `AuditDebloatSnapshotTests` (1) | Falha na base, passa |
| B10 | P3 | Amostragem | `Sampling/SamplingCoordinator.swift` | Suspensão enfileirada fecha SMC/HID/IOReport de um coletor que voltou a ser usado | `AuditSamplingTests` (1) | Falha na base, passa |
| B11 | P3 | Amostragem | `Sampling/SamplingCoordinator.swift` | Pausa acorda coletores que nunca estiveram ativos | `AuditSamplingTests` (1) | Falha na base, passa |
| B12 | P3 | Energia | `Services/AppEnvironment.swift` | Ao despertar na tela de bloqueio, a amostragem volta a rodar antes do desbloqueio | `AuditSessionActivityTests` (5) | Falha na base, passa |
| B13 | P3 | Sensores | `Sensors/SMCDecoder.swift` | Tipos SMC `sp*` decodificados sem sinal | `AuditDecoderAndRateTests` (1) | Falha na base, passa |
| B14 | P3 | Preferências | `Preferences/Preferences.swift` | Preferências corrompidas descartadas sem cópia e sobrescritas na próxima mudança | `AuditPreferencesTests` (1) | Falha na base, passa |
| B15 | P3 | Processos | `Maintenance/ProcessBrowserWindowController.swift` | Janela de processos aberta e invisível continua varrendo todos os processos a cada 3 s | Sem teste automatizado (AppKit) | Só verificação de sintaxe |
| B16 | P3 | Barra | `Shell/StatusItemController.swift` | "Abrir o otimizador" sem indicador de RAM na barra abria o painel de outro módulo (v3) | Sem teste automatizado (AppKit) | Só verificação de sintaxe |

Os caminhos curtos acima ficam em `Packages/OptiStatsCore/Sources/OptiStatsCore/` (Core) ou `App/OptiStats/` (App).

### Detalhes

#### B01 (P1). Sondagem do Smart Boost reassume o controle sob pressão térmica crítica e sobre outro controlador

- **Arquivo e local:** `Packages/OptiStatsCore/Sources/OptiStatsCore/Fan/SmartBoostController.swift`, `update(_:)`, caso `.probing`.
- **Causa raiz:** durante o boost o controlador devolve periodicamente o automático ao macOS para "sondar". Ao fim da sondagem, o ramo `.probing` só avaliava RPM e duração. As verificações de ventoinha em Manual por outro agente e de pressão térmica crítica, presentes em `.monitoring` e `.boosting`, não existiam ali.
- **Reprodução (simulada, sem hardware):** boost ativo, sondagem iniciada e, durante a sondagem, (a) estado térmico `critical` ou (b) uma ventoinha em modo Manual colocada por outro programa. A base emitia `setTarget(rpm: 6000)` e `heartbeat`, voltando ao estado `boosting`.
- **Impacto:** quebra o contrato documentado no README ("Smart Boost returns to Automatic ... critical thermal pressure") e disputa a ventoinha com outro controlador, alternando escritas no SMC.
- **Correção:** após a sondagem, ventoinha em Manual que não é nossa leva a `faulted(.conflictingController)` sem escrever nada. Pressão crítica leva a `cooldown` no automático do macOS, sem comandos.
- **Testes:** `testProbeNeverReengagesBoostUnderCriticalThermalPressure`, `testProbeDoesNotTakeOverAFanAnotherControllerPutInManual`.
- **Resultado:** 4 asserções falhavam na base; passam após a correção.

#### B02 (P1). Debloat perde a informação de restauração quando `launchctl print-disabled` falha

- **Arquivo e local:** `App/OptiStats/Maintenance/DebloatPane.swift`, `apply(_:)` e `restore(_:)`. Regras novas em `Packages/OptiStatsCore/Sources/OptiStatsCore/Debloat/ServiceCatalog.swift` (`prunedAfterApply`, `prunedAfterRestore`).
- **Causa raiz:** a releitura usava `(tabela) ?? [:]`. Uma tabela ilegível virava "todos ativos". Na aplicação, todo alvo era tratado como "não aplicado" e saía do registro, mesmo que o `launchctl disable` tivesse funcionado. Na restauração, todo rótulo era tratado como "restaurado" e o registro era apagado, mesmo que os serviços continuassem desativados. O relatório mostrava "OK".
- **Reprodução:** lógica original transcrita e alimentada com leitura indisponível (`nil`). Os rótulos somem do registro em ambos os fluxos.
- **Impacto:** serviços do macOS ficam desativados sem que o app consiga reativá-los pelo botão Restaurar. A recuperação exige `launchctl enable` manual.
- **Correção:** estado em três valores (`true` desativado, `false` ativo, `nil` não verificado). Só uma releitura confirmada tira um rótulo do registro. O relatório passa a mostrar "Não verificado" (`debloat.reportUnverified`, en e pt-BR).
- **Testes:** `testUnreadableStateAfterApplyKeepsRestoreInformation`, `testRestoreOnlyClearsWhatWasConfirmedEnabled`, `testConfirmedNotAppliedTargetsLeaveTheSnapshot`.
- **Resultado:** os dois primeiros falhavam com a lógica original; os três passam.

#### B03 (P1). Limpeza segue link simbólico em pasta intermediária

- **Arquivo e local:** `Packages/OptiStatsCore/Sources/OptiStatsCore/Storage/CleanupPolicy.swift`, `canDelete`.
- **Causa raiz:** a política comparava o caminho de forma textual com as raízes permitidas (como `~/.cache` e `~/Library/Caches`) e só recusava se o **próprio item** fosse link simbólico. Se `~/.cache`, ou uma subpasta dele, apontar para `~/Documents`, os "filhos da cache" são documentos do usuário.
- **Reprodução:** sistema de arquivos simulado com `~/.cache -> ~/Documents` e com uma subpasta intermediária como link. A base permitia mover os arquivos.
- **Impacto:** documentos do usuário enviados para a Lixeira. É recuperável pela Lixeira, por isso P1 e não P0.
- **Correção:** `hasSymlinkedAncestor` recusa qualquer item com um componente entre o home e o item que seja link simbólico. O home em si não é verificado, porque pode legitimamente ser um link.
- **Testes:** `testFilesBehindASymlinkedCacheRootAreNeverDeletable`, `testSymlinkedIntermediateFolderBlocksDeletion`, `testRegularCacheChildStillDeletable` (garante que o caso normal continua funcionando).
- **Resultado:** 6 asserções falhavam na base; passam.

#### B04 (P1). "Todos os processos" permite encerrar processos essenciais; recusa silenciosa

- **Arquivo e local:** `App/OptiStats/Maintenance/ProcessBrowserWindowController.swift`, `updateButtons()`, `quitTapped()` e `sample()`. Regra em `Packages/OptiStatsCore/Sources/OptiStatsCore/Process/ProtectionPolicy.swift` (`blocksManualQuit`).
- **Causa raiz:** a janela só exigia "processo do meu usuário" e "não é o meu PID". Não aplicava o bloqueio rígido da `ProtectionPolicy`, que o otimizador de RAM já usa. Finder, Dock, SystemUIServer, loginwindow e componentes da Apple rodam com o uid do usuário, então o botão Encerrar ficava habilitado. Além disso, o retorno de `requestGracefulQuit` era descartado (`_ =`), e uma recusa ou um processo que já tinha saído passava sem aviso.
- **Reprodução:** inspeção do código e teste de regra. Na base, qualquer processo do usuário habilitava o botão.
- **Impacto:** pedir para o `loginwindow` sair pode iniciar o encerramento da sessão; encerrar Finder ou Dock tira a área de trabalho e o Dock até reabrirem. Ação perigosa permitida com um clique e uma confirmação.
- **Correção:** cada linha calcula `quitBlocked` com a mesma regra da política. Botão desabilitado com dica explicando o motivo; nova checagem no clique. Sem ambiente, tudo fica bloqueado. Proteção suave (navegadores, IDEs) não bloqueia uma escolha explícita, como antes. Após a confirmação, recusa ou processo já encerrado mostram aviso (`procs.quit.failed`, `procs.quit.gone`). O pedido continua sendo encerramento normal (equivalente a ⌘Q), com PID e horário de início revalidados.
- **Teste:** `testEssentialAndOwnProcessesAreHardBlockedForManualQuit` (Finder, loginwindow, o próprio app e ferramenta de linha de comando bloqueados; Notas e Chrome liberados).
- **Resultado:** regra validada. A ligação na janela AppKit passou por verificação de sintaxe (`swiftc -parse`), **sem compilação nem teste em macOS**.

#### B05 (P2). Valores antigos aparecem como atuais na barra

- **Arquivos:** `Packages/OptiStatsCore/Sources/OptiStatsCore/Store/MetricsStore.swift` (`maximumDisplayAge`, `isDisplayable`, `displayTemperature`), `Packages/OptiStatsCore/Sources/OptiStatsCore/MenuBar/MenuBarFormatter.swift`.
- **Causa raiz:** o formatador usava sempre a última foto publicada, sem olhar a idade. Quando um coletor para de publicar (por exemplo, a política suspende coletores opcionais da barra sob pressão térmica crítica, ou um coletor falha), o último valor ficava na barra indefinidamente. A regra existente de "manter a última temperatura com asterisco por até 60 s" cobria só amostras que falham, não a leitura atual envelhecida.
- **Reprodução:** temperatura publicada e relógio avançado em 1.000 s: a barra ainda mostrava 55 °C. RAM de um coletor suspenso: "67%" em vez de "—".
- **Impacto:** a pessoa vê um número antigo como se fosse medição recente, justamente em pressão térmica crítica.
- **Correção:** idade máxima de exibição de 300 s (2,5 vezes o teto de 120 s da política). Acima disso a barra mostra "—". Vale para CPU, grupos de núcleos, GPU, RAM, disco, rede, bateria, ventoinhas, potência e temperatura.
- **Testes:** `testMenuBarTemperatureExpiresWhenCollectorStopsPublishing`, `testMenuBarHidesValuesOfASuspendedCollector`, `testRecentValuesStayVisibleAtTheSlowestScheduledInterval` (um valor de 120 s continua visível).
- **Ajuste de teste existente:** `MenuBarFormatterTests` criava fotos com carimbo próximo de 1 s e relógio em 1.000 s, ou seja, dados com 999 s de idade. Com a regra nova, 16 asserções passaram a mostrar "—" corretamente. Os fixtures foram alinhados (`ManualClock(start: 0)`), sem mudar nenhuma expectativa de formatação.
- **Resultado:** 3 asserções falhavam na base; passam.

#### B06 (P2). Taxas descartadas no maior intervalo agendado

- **Arquivos:** `CPU/CPUMath.swift` (`CPULoadCalculator`), `Power/EnergyIntegrator.swift` (`CounterRate`, usado por disco e rede), `App/OptiStats/Platform/IOReportEnergy.swift` (`read(at:)`), `Sampling/SamplingPolicy.swift` (`maximumInterval`).
- **Causa raiz:** a política limita os intervalos a 120 s, mas os calculadores descartavam deltas de 120 s ou mais (o IOReport com `< 120` estrito). Com a folga do timer o intervalo real fica um pouco acima de 120 s, e toda amostra era descartada.
- **Reprodução:** amostras a 120,4 s de distância. A carga de CPU não era calculada (esperado 0,5) e `CounterRate` devolvia `nil`. Configurações reais que chegam a 120 s: perfil Personalizado com 60 s mais Baixo Consumo ou pressão térmica.
- **Impacto:** CPU, disco, rede e potência por domínio ficam permanentemente em "—" nessas configurações.
- **Correção:** constante única `SamplingPolicy.maximumInterval` (120 s) e tolerância de 2,5 vezes (300 s) em todos os contadores. Repouso, bloqueio e pausa continuam zerando a linha de base por `suspend()`/`reset()`.
- **Testes:** `testCPULoadIsPublishedAtTheSlowestScheduledInterval`, `testCounterRateAtTheSlowestScheduledInterval`.
- **Resultado:** 3 asserções falhavam na base; passam. O ajuste do IOReport é código AppKit/IOKit, verificado só por sintaxe.

#### B07 (P2). Energia nunca integrada com leituras a cada 30 s ou mais

- **Arquivos:** `App/OptiStats/Platform/PowerCollector.swift` (antes `EnergyIntegrator(maxGap: 30)`), `Packages/OptiStatsCore/Sources/OptiStatsCore/Power/EnergyIntegrator.swift`.
- **Causa raiz:** limite fixo de 30 s. No perfil Economia a potência na barra é lida a cada 30 s; no Equilibrado com Baixo Consumo, 15 × 2 = 30 s. Como o intervalo real fica levemente acima de 30 s, todo trecho virava lacuna.
- **Reprodução:** três amostras de 10 W a 30,4 s de distância: 0 Wh e 2 lacunas.
- **Impacto:** o painel de Potência mostra 0,000 Wh e cobertura de 0% nesses perfis.
- **Correção:** padrão igual aos demais contadores (300 s); repouso e pausa continuam marcando descontinuidade.
- **Testes:** `testOldFixedThirtySecondGapDiscardedEveryEconomySample` (documenta o valor antigo), `testDefaultGapIntegratesUpToTheLongestScheduledInterval`, `testSuspendStillBreaksIntegration`.
- **Resultado:** 3 asserções falhavam com o valor da base; passam.

#### B08 (P2). Registro de restauração corrompido é sobrescrito

- **Arquivos:** `App/OptiStats/Maintenance/MaintenanceSupport.swift` (`SnapshotStore`), `App/OptiStats/Maintenance/DebloatPane.swift` (`reload()`, `apply(_:)`).
- **Causa raiz:** `SnapshotStore.load()` devolvia `nil` tanto para "não existe" quanto para "existe mas não dá para ler". A aplicação seguinte gravava um registro novo por cima.
- **Impacto:** a informação de restauração das operações anteriores era perdida sem aviso.
- **Correção:** `read()` distingue os casos. Um registro ilegível é movido para `debloat-snapshot.unreadable-<data>.json` na pasta do app, a operação é cancelada e a tela explica o que aconteceu (`debloat.snapshotUnreadable`, `debloat.snapshotUnreadableKept`).
- **Teste:** `testSnapshotRoundTripsThroughJSON` cobre a codificação e a rejeição de JSON truncado. A movimentação do arquivo é código AppKit, verificado só por sintaxe.
- **Resultado:** parcial (ver acima).

#### B09 (P2). Serviço reativado por terceiros deixa de ser restaurável

- **Arquivo:** `Packages/OptiStatsCore/Sources/OptiStatsCore/Debloat/ServiceCatalog.swift` (`DebloatSnapshot.beforeApplying`).
- **Causa raiz:** `previouslyDisabled` herdava do registro anterior todo rótulo que estava desativado antes, mesmo quando esse rótulo estava ativo agora e era o app que o desativava de novo. Como `toRestore` exclui `previouslyDisabled`, Restaurar nunca o reativava.
- **Reprodução:** 1ª operação com `x` já desativado; alguém reativa `x`; 2ª operação do app desativa `x`. A base não incluía `x` em `toRestore`.
- **Correção:** alvos da operação atual estavam ativos, então são removidos de `previouslyDisabled`. O que já estava desativado por terceiros continua fora da restauração.
- **Testes:** `testServiceReenabledExternallyAndDisabledAgainByTheAppIsRestorable`, `testRestoreNeverReenablesServicesThatWereAlreadyDisabled`.
- **Resultado:** o primeiro falhava na base; ambos passam.

#### B10 (P3). Suspensão enfileirada fecha recursos de um coletor reativado

- **Arquivo e local:** `Packages/OptiStatsCore/Sources/OptiStatsCore/Sampling/SamplingCoordinator.swift`, `suspend(_:)`.
- **Causa raiz:** a suspensão era enfileirada no executor do coletor sem conferir de novo a demanda. Se o popover reabrisse antes de ela rodar, SMC/HID/IOReport eram fechados com o coletor já ativo.
- **Impacto:** reabertura desnecessária de recursos e perda da linha de base do IOReport por um ciclo.
- **Correção:** ao rodar, a suspensão confere sob a trava se o coletor continua sem demanda.
- **Teste:** `testQueuedSuspendIsSkippedWhenDemandReturnsBeforeItRuns`. Falhava na base; passa.

#### B11 (P3). Pausa acorda coletores ociosos

- **Arquivo e local:** `SamplingCoordinator.swift`, `pause()`.
- **Causa raiz:** a pausa enfileirava `suspend()` para todos os coletores registrados, inclusive os que nunca estiveram ativos.
- **Impacto:** acordar filas sem necessidade a cada repouso e bloqueio.
- **Correção:** só coletores com intervalo ativo e sem leitura em andamento são suspensos ali; uma leitura em andamento é suspensa ao terminar.
- **Teste:** `testPauseOnlySuspendsCollectorsThatWereActive`. Falhava na base; passa.

#### B12 (P3). Amostragem retomada na tela de bloqueio ao despertar

- **Arquivos:** `App/OptiStats/Services/AppEnvironment.swift` (`handle(_:)`), novo `Packages/OptiStatsCore/Sources/OptiStatsCore/Platform/SessionActivity.swift`, `PlatformContracts.swift` (`isScreenLocked()` com padrão `nil`), `App/OptiStats/Platform/SystemEvents.swift`.
- **Causa raiz:** `didWake` sempre chamava `resume()`. Com "pedir senha ao despertar" (o padrão), o Mac acorda na tela de bloqueio e os coletores voltavam a rodar ali até o desbloqueio.
- **Correção:** `SessionActivityState` só libera a amostragem com o Mac acordado e desbloqueado. No despertar, o bloqueio é lido da sessão (`CGSessionCopyCurrentDictionary`). Se a leitura falhar, conta como desbloqueado, para nunca deixar a amostragem presa. O desbloqueio implica Mac acordado.
- **Testes:** 5 em `AuditSessionActivityTests`. `testWakeOnLockScreenStaysPausedUntilUnlock` falha com o comportamento da base transcrito; todos passam. A leitura real da sessão no macOS **não foi executada**.

#### B13 (P3). Tipos SMC `sp*` sem sinal

- **Arquivo:** `Packages/OptiStatsCore/Sources/OptiStatsCore/Sensors/SMCDecoder.swift`.
- **Causa raiz:** `sp1e`, `sp3c`, `sp4b`, `sp5a`, `sp69` e `spa5` usavam leitura sem sinal. Pela convenção SMC, `sp` é ponto fixo com sinal (`fp`, como `fpe2`, é sem sinal).
- **Reprodução:** o valor bruto de -1,0 virava 3,0, 31,0 ou 2047,0 conforme o tipo.
- **Impacto:** leituras negativas (por exemplo, corrente) aparecem como números enormes ou são descartadas pelo validador.
- **Teste:** `testSignedFixedPointTypesKeepTheirSign`. 3 asserções falhavam; passam.

#### B14 (P3). Preferências corrompidas sem cópia

- **Arquivo:** `Packages/OptiStatsCore/Sources/OptiStatsCore/Preferences/Preferences.swift`.
- **Causa raiz:** com JSON ilegível, o app voltava ao padrão (correto), mas a primeira mudança sobrescrevia a chave original.
- **Correção:** os bytes originais são copiados uma única vez para `<chave>.corrupt-backup` antes de voltar ao padrão; a cópia nunca é sobrescrita.
- **Teste:** `testCorruptPreferencesArePreservedBeforeFallingBackToDefaults`. 2 asserções falhavam; passam.

#### B15 (P3). Janela de processos invisível continua amostrando

- **Arquivo:** `App/OptiStats/Maintenance/ProcessBrowserWindowController.swift`.
- **Causa raiz:** o timer próprio de 3 s só parava ao fechar a janela. Minimizada, encoberta, em outro Espaço ou com a tela bloqueada, ela continuava lendo todos os processos (libproc) a cada 3 s.
- **Correção:** observador de `NSWindow.didChangeOcclusionStateNotification` (notificação, sem polling). A amostragem para quando a janela não está visível e volta quando fica visível; a linha de base de CPU é zerada na pausa.
- **Teste:** sem teste automatizado (AppKit). Verificado por sintaxe; **não executado em macOS**.

#### B16 (P3). Atalho do otimizador abre o painel de outro módulo (encontrado na v3)

- **Arquivo:** `App/OptiStats/Shell/StatusItemController.swift`.
- **Causa raiz:** `openPopover(for:)` procurava um item da barra que mostrasse o módulo pedido e, sem nenhum, abria o painel principal do primeiro item. Com só CPU na barra, "Abrir o otimizador" (RAM avançada) abria o painel de CPU.
- **Correção:** sem item que mostre o módulo, abre só o painel pedido, ancorado no primeiro item. Com item, nada muda.
- **Teste:** sem teste automatizado (AppKit). Verificado por sintaxe; **não executado em macOS**.

---

## 3. Correções

Regras seguidas em todas as mudanças:

- Nenhum timer, thread ou processo residente novo. A única adição de observação é uma notificação de oclusão da janela de processos, que reduz trabalho.
- Sem telemetria, sem encerramento automático, sem rede nova.
- Interface preservada: só mensagens, dicas e estados de botão novos, todos em en e pt-BR (`scripts/check_localization.py` OK).
- macOS 13 como mínimo e Swift 5 mantidos; nenhuma dependência nova.
- Nenhuma escrita no SMC, mudança de RPM ou alteração de serviço do macOS foi executada durante a auditoria. Os testes usam hardware e sistema de arquivos simulados.

Resumo por área:

| Área | Mudança |
|---|---|
| Smart Boost | Checagem de conflito e de pressão crítica ao fim da sondagem |
| Debloat (Core) | `beforeApplying`, `prunedAfterApply`, `prunedAfterRestore`: regras puras e testáveis |
| Debloat (App) | Releitura em três estados, "Não verificado" no relatório, registro ilegível preservado e operação cancelada |
| Limpeza | Recusa de ancestral link simbólico |
| Processos | Bloqueio rígido, aviso de recusa ou saída, pausa quando invisível |
| Barra | Idade máxima de exibição de 300 s |
| Amostragem | Teto de 120 s centralizado; tolerância de 300 s nos contadores; pausa e suspensão mais precisas; pausa mantida na tela de bloqueio |
| Energia | Integração com o mesmo limite dos contadores |
| SMC | `sp*` com sinal |
| Preferências | Cópia de segurança de dados corrompidos |
| Disco | Leitura só da chave `Statistics` do driver |
| Atalhos de painel (v3) | O painel pedido abre mesmo sem indicador correspondente na barra (B16) |

---

## 4. Desempenho

**Nenhuma medição foi executada.** O benchmark (`scripts/benchmark.sh`, `scripts/benchmark.py`) e os testes de hardware exigem macOS e não rodaram. Nada abaixo é número medido.

Efeitos esperados pelo código, sem medição:

- **Menos trabalho em segundo plano:**
  - B12: nada roda na tela de bloqueio após despertar.
  - B15: a janela de processos não varre processos quando invisível.
  - B11: a pausa não acorda filas de coletores ociosos.
  - B10: não fecha nem reabre recursos à toa.
- **Menos cópia por amostra de disco:** `DiskCollector.ioCounters()` lê só `Statistics` de cada `IOBlockStorageDriver` em vez do dicionário inteiro (mesma informação).
- **Custos adicionados:**
  - Uma subtração por valor exibido na barra (B05).
  - Com a janela de processos visível, uma verificação de proteção por processo a cada 3 s (B04).
  - Uma leitura do dicionário da sessão a cada despertar (B12).

Tela Início (v3), também sem medição: não cria timer, thread nem coletor. Enquanto a aba está visível e a janela à vista, pede CPU, GPU, memória, disco, bateria e temperaturas no ritmo da barra (`.bar`), mais energia só em Mac sem bateria. Fechar, minimizar ou encobrir a janela cancela a demanda e as assinaturas. Os redesenhos são agrupados em 0,25 s, e o gráfico usa a série que o `MetricsStore` já guarda. O custo real dessa aba aberta precisa ser medido no Mac.

Aplicado sem medição: `BatteryCollector` lia o dicionário completo do `AppleSmartBattery` (com blocos aninhados como `BatteryData`) a cada leitura. Agora lê só as 10 chaves que usa (`registryKeys`). Pode ser mais barato, mas são 10 chamadas IOKit em vez de uma, e o ganho não foi medido. Medir no Mac antes de considerar isso resolvido.

---

## 5. Segurança

**Corrigido:** B03 (Lixeira seguindo link), B04 (encerramento de processos essenciais), B02, B08 e B09 (integridade da restauração do Debloat), B14 (perda de configurações).

**Conferido e sem mudança necessária:**

- Socket do helper: cada conexão é validada pelo uid do peer (`LOCAL_PEERCRED`) contra o dono de `/dev/console`, e a troca de sessão derruba o cliente.
- Escritas no SMC restritas a uma lista fixa de chaves, com limites lidos do próprio SMC, leitura de volta e watchdog que restaura o automático.
- Comandos de administrador do Debloat: só `launchctl`, com argumentos restritos a `[A-Za-z0-9._/-]` antes de montar o script do `osascript`; rótulos validados contra o catálogo.
- Script de instalação do helper: constante, com o caminho passado como argumento (`$1`), sem interpolação de dados externos.
- Encerramento de apps: sempre pedido normal (equivalente a ⌘Q), com PID e horário de início revalidados; nunca `forceTerminate`.
- Nenhum segredo, token, chave, certificado ou dado pessoal no pacote. Foi feita uma varredura por padrões de chaves privadas, tokens (GitHub, AWS, Slack, Google, OpenAI), atribuições de senha e segredo, arquivos `.env`, `.p12` e `.pem`, e caminhos pessoais. Só apareceram nomes de variáveis (`OPTISTATS_NOTARY_PROFILE`) e caminhos fictícios de teste (`/Users/a`).

**Riscos encontrados e NÃO corrigidos (exigem decisão de arquitetura e autorização):**

| ID | Sev. | Risco | Recomendação |
|---|---|---|---|
| S1 | P1 | `HelperInstaller.install()` instala como root (`/usr/bin/install -o root`, `RunAtLoad`) o binário que está dentro do bundle do app, sem verificar assinatura. Se o app estiver numa pasta gravável pelo usuário, um processo do usuário pode trocar `Contents/Helpers/OptiStatsHelper` antes da instalação e ganhar execução como root com a senha que a pessoa digita para "instalar o helper do OptiStats". | Assinar com Developer ID e, dentro do script root, copiar para um diretório só de root e validar com `codesign --verify -R` (requisito com Team ID) antes de instalar; ou migrar para `SMAppService` (macOS 13+). Exige certificado e decisão de distribuição. |
| S2 | P2 | O helper aceita qualquer processo do usuário de console. Um programa malicioso rodando como o usuário pode comandar as ventoinhas dentro dos limites do SMC (por exemplo, manter RPM mínimo). O firmware continua protegendo termicamente. | Validar a assinatura do cliente (`LOCAL_PEERTOKEN` e `SecCodeCopyGuestWithAttributes` com requisito). Depende da mesma decisão de assinatura. |
| S3 | P3 | O atualizador do catálogo Debloat baixa texto por HTTPS sem fixar commit ou hash. O conteúdo é só interpretado (nunca executado) e cada mudança pede confirmação. | Fixar o commit ou o SHA-256 esperado do arquivo. |

---

## 6. Testes

| Verificação | Comando | Resultado |
|---|---|---|
| Testes do Core (Linux) | `swift test --package-path Packages/OptiStatsCore` (Swift 5.10, Docker) | **Executado: 244 testes, 0 falhas** (235 da v2 + 9 da v3) |
| Novos testes contra a base | Mesmo comando na base, com arquivo auxiliar | **Executado: 29 testes, 17 falham (30 asserções)** |
| Suíte existente na base | idem, sem os testes novos | **Executado: 206 testes, 0 falhas** |
| Avisos do compilador no Core | `swift build --build-tests` | **Executado: 0 avisos** |
| Localização en/pt-BR | `python3 scripts/check_localization.py` | **Executado: OK** |
| Site | `python3 scripts/check_site.py` | **Executado: OK** |
| Projeto Xcode | `python3 scripts/generate_xcodeproj.py` | **Executado.** Na v2 o projeto ficou inalterado. Na v3 foi regerado pelo próprio script para incluir `HomePane.swift` (64 fontes); o script é determinístico e reproduziu o projeto anterior byte a byte antes da mudança |
| Espaços e conflitos | `git diff --check` | **Executado: OK** |
| Sintaxe dos arquivos Swift (App e Helper, todos) | `swiftc -parse` | **Executado: OK.** Só análise sintática; não há SDK do macOS para checar tipos |
| Build do app | `xcodebuild ... build` | **NÃO executado** (requer macOS e Xcode) |
| Regressões de hardware | `scripts/check_hardware_regressions.sh` | **NÃO executado** (requer macOS; não escreve em ventoinhas) |
| Benchmark | `scripts/benchmark.sh` | **NÃO executado** |
| Ventoinhas físicas, M1 a M5, sensores reais | | **NÃO executado** |

Novos testes, todos em `Packages/OptiStatsCore/Tests/OptiStatsCoreTests/AuditRegressionTests.swift` (29):

- `AuditSmartBoostTests` (2)
- `AuditStaleDisplayTests` (3)
- `AuditDecoderAndRateTests` (3)
- `AuditCleanupSymlinkTests` (3)
- `AuditSamplingTests` (2)
- `AuditPreferencesTests` (1)
- `AuditManualQuitProtectionTests` (1)
- `AuditDebloatSnapshotTests` (6)
- `AuditEnergyGapTests` (3)
- `AuditSessionActivityTests` (5)

Novos na v3, em `Packages/OptiStatsCore/Tests/OptiStatsCoreTests/HomeSummaryTests.swift` (9): avisos de memória, térmico, disco e bateria, limite de pouco espaço (10 a 30 GiB), ordem fixa dos avisos, escolha do volume principal e média e pico da série.

**Atenção:** as mudanças em arquivos do App (AppKit/IOKit) foram verificadas só por sintaxe. Antes de publicar, rode no Mac:

```sh
python3 scripts/check_localization.py
python3 scripts/generate_xcodeproj.py && git diff --exit-code -- OptiStats.xcodeproj/project.pbxproj
swift test --package-path Packages/OptiStatsCore
scripts/check_hardware_regressions.sh
xcodebuild -project OptiStats.xcodeproj -scheme OptiStats -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/xcode build CODE_SIGNING_ALLOWED=NO
```

Verificação manual sugerida:

1. Abrir "Todos os processos" e conferir que Finder e Dock ficam com Encerrar desabilitado e com a dica.
2. Minimizar a janela e conferir que o uso de CPU do OptiStats cai.
3. Bloquear a tela, deixar o Mac dormir e acordar sem desbloquear: os coletores devem continuar em pausa.
4. No Debloat, aplicar e restaurar um item de usuário.
5. (v3) Abrir as Preferências: a barra lateral mostra os grupos Visão geral, Monitor, Manutenção e Sistema, e os títulos dos grupos não ficam selecionáveis.
6. (v3) Na tela Início, conferir os quatro cards, o gráfico (CPU e GPU), a área "Precisa de atenção" e os oito atalhos, inclusive com Tab (acesso total pelo teclado) e VoiceOver, no Claro e no Escuro.
7. (v3) Minimizar a janela com a tela Início aberta: o uso de CPU do OptiStats deve cair ao nível de só a barra.
8. (v3) Popover de memória: pressão no cabeçalho, uso em destaque, composição e principais apps visíveis; escala de pressão e fórmulas em "Detalhes técnicos".

---

## 7. Melhorias

Aplicadas (só onde havia necessidade demonstrada):

- `SamplingPolicy.maximumInterval` como fonte única do teto de 120 s, usada pela política, pelos contadores e pela idade de exibição. Isso evita que os números voltem a divergir.
- Regras de snapshot do Debloat movidas para o Core como funções puras, agora cobertas por testes em Linux.
- `SessionActivityState` no Core, testável, no lugar de lógica implícita no `AppEnvironment`.
- `ProtectionPolicy.blocksManualQuit` reaproveita a política existente em vez de criar outra lista.

Aplicadas na v3, a pedido do usuário (visual mais limpo e mais utilidade, mantendo a leveza), depois da aprovação de um protótipo:

- **Barra lateral agrupada** em Visão geral, Monitor, Manutenção e Sistema. Os títulos dos grupos não são selecionáveis e seguem o idioma escolhido.
- **Tela Início** (nova, primeira aba):
  - Cards de CPU (com temperatura média quando disponível), memória (com a pressão), disco livre no volume principal e bateria. Em Mac sem bateria, o card mostra o consumo.
  - Gráfico de CPU ou GPU com o histórico que o app já guarda (10 minutos, ou o tempo configurado), com média e pico.
  - "Precisa de atenção": pressão de memória em Atenção ou Alta, estado térmico Sério ou Crítico, pouco espaço livre (abaixo de 5 % do volume, entre 10 e 30 GiB) e saúde da bateria abaixo de 80 %. As regras ficam no Core (`HomeSummary`), testadas no Linux.
  - Oito atalhos para o que já existia: analisar disco, caches, arquivos grandes, duplicados (seções da Limpeza de disco), otimizador de memória, itens de login (RAM avançada), Debloat e Todos os processos. Nenhum atalho apaga ou encerra nada sozinho.
- **Popover de memória:** uso em destaque, pressão como etiqueta no cabeçalho, composição e principais apps sem precisar abrir detalhes. A escala de pressão e as fórmulas foram para "Detalhes técnicos".
- **Componentes:** `StatusPillView` (etiqueta de estado) e `HomeActionTile` (atalho com clique, teclado e VoiceOver), desenhados com AppKit nativo, sem camadas, animações ou assets novos.

Não aplicada, por pedido do usuário: instalação de perfis ou repositórios de terceiros de "debloat de IA".

Não aplicada: troca do mecanismo de instalação do helper (ver S1).

---

## 8. Pendências

1. **S1 e S2:** decidido em 2026-11-28 manter como está. O usuário não tem conta Apple Developer e instala o app no modo normal (assinatura ad hoc, liberado em Privacidade e Segurança). Risco aceito.
2. **Validação em macOS** de tudo que é AppKit/IOKit (itens B02, B04, B06 IOReport, B07, B08, B12, B15, B16, a leitura de disco e todo o visual da v3): build Xcode, `check_hardware_regressions.sh`, benchmark e o roteiro manual da seção 6. O código da v3 em AppKit (`HomePane.swift`, barra lateral, popover de memória) só passou por análise sintática; erros de tipo, se houver, só aparecem no `xcodebuild`.
3. **Build e versão:** a numeração 1.2 build 2 foi mantida. Se estas correções forem publicadas, incremente a build em `scripts/release-version.json` e no projeto (decisão de release).
4. **Riscos não confirmados (exigem hardware):**
   - Em M4, uma diferença de leitura da chave de modo poderia causar falso "conflito" no Smart Boost ou reescritas de heartbeat.
   - Se o helper não decodificar um pedido, responde com id 0 e o app associa isso ao pedido atual. Uma resposta id 0 atrasada poderia ser associada ao pedido seguinte.
5. **P3 conhecidos não alterados:**
   - `HelperInstaller.installedMatchesBundled()` compara o binário inteiro na thread principal.
   - O estado "em execução" do helper considera o arquivo do socket, que pode ser antigo.
   - O catálogo Debloat deriva rótulos de nomes de arquivo plist.
6. **Sob pressão térmica crítica**, a política continua suspendendo coletores opcionais da barra (comportamento original). Agora eles aparecem como "—" depois de 300 s em vez de mostrar valores antigos.

---

## 9. Arquivos modificados

Novos:

- `RELATORIO-AUDITORIA.md`
- `Packages/OptiStatsCore/Sources/OptiStatsCore/Platform/SessionActivity.swift`
- `Packages/OptiStatsCore/Tests/OptiStatsCoreTests/AuditRegressionTests.swift`
- `App/OptiStats/Preferences/HomePane.swift` (v3)
- `Packages/OptiStatsCore/Sources/OptiStatsCore/Store/HomeSummary.swift` (v3)
- `Packages/OptiStatsCore/Tests/OptiStatsCoreTests/HomeSummaryTests.swift` (v3)

Alterados:

| Arquivo | Bugs |
|---|---|
| `CHANGELOG.md` | registro das correções e do novo visual |
| `README.md`, `README.pt-BR.md` | menção à tela Início (v3) |
| `OptiStats.xcodeproj/project.pbxproj` | regerado pelo script para incluir `HomePane.swift` (v3) |
| `App/OptiStats/Preferences/PreferencesWindowController.swift` | barra lateral agrupada, nova ordem das abas, atalhos da tela Início (v3) |
| `App/OptiStats/Maintenance/DiskCleanupPane.swift` | abrir direto numa seção (v3) |
| `App/OptiStats/Popovers/MemoryPopover.swift` | novo layout (v3) |
| `App/OptiStats/UI/Kit/Theme.swift` | `StatusPillView` (v3) |
| `App/OptiStats/Shell/StatusItemController.swift` | B16 (v3) |
| `App/OptiStats/Resources/en.lproj/Shell.strings`, `pt-BR.lproj/Shell.strings` | textos da tela Início e dos grupos (v3) |
| `App/OptiStats/Resources/en.lproj/Popovers.strings`, `pt-BR.lproj/Popovers.strings` | textos do popover de memória (v3) |
| `docs/ARCHITECTURE.md` | regras reforçadas |
| `App/OptiStats/Maintenance/DebloatPane.swift` | B02, B08 |
| `App/OptiStats/Maintenance/MaintenanceSupport.swift` | B08 |
| `App/OptiStats/Maintenance/ProcessBrowserWindowController.swift` | B04, B15 |
| `App/OptiStats/Platform/BatteryCollector.swift` | desempenho (chaves do AppleSmartBattery lidas uma a uma) |
| `App/OptiStats/Platform/DiskCollector.swift` | desempenho |
| `App/OptiStats/Platform/IOReportEnergy.swift` | B06 |
| `App/OptiStats/Platform/PowerCollector.swift` | B07 |
| `App/OptiStats/Platform/SystemEvents.swift` | B12 |
| `App/OptiStats/Services/AppEnvironment.swift` | B12 |
| `App/OptiStats/Resources/en.lproj/Debloat.strings` | B02, B08 |
| `App/OptiStats/Resources/pt-BR.lproj/Debloat.strings` | B02, B08 |
| `App/OptiStats/Resources/en.lproj/RamAdvanced.strings` | B04 |
| `App/OptiStats/Resources/pt-BR.lproj/RamAdvanced.strings` | B04 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/CPU/CPUMath.swift` | B06 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Debloat/ServiceCatalog.swift` | B02, B09 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Fan/SmartBoostController.swift` | B01 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/MenuBar/MenuBarFormatter.swift` | B05 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Platform/PlatformContracts.swift` | B12 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Power/EnergyIntegrator.swift` | B06, B07 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Preferences/Preferences.swift` | B14 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Process/ProtectionPolicy.swift` | B04 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Sampling/SamplingCoordinator.swift` | B10, B11 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Sampling/SamplingPolicy.swift` | B06 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Sensors/SMCDecoder.swift` | B13 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Storage/CleanupPolicy.swift` | B03 |
| `Packages/OptiStatsCore/Sources/OptiStatsCore/Store/MetricsStore.swift` | B05 |
| `Packages/OptiStatsCore/Tests/OptiStatsCoreTests/MenuBarFormatterTests.swift` | fixtures alinhados ao relógio (B05) |

Créditos e licenças de terceiros foram mantidos sem alteração em `THIRD_PARTY_NOTICES.md` (Stats e mac-os-debloat, ambos MIT) e nas menções do README. O OptiStats não declara licença própria (o README diz isso); nenhuma licença foi criada, porque essa escolha cabe ao autor.

---

## 10. Integridade

| Item | Valor |
|---|---|
| Nome do ZIP | `OptiStats-Auditoria-Corrigida-v3.zip` |
| Conteúdo | Pasta `OptiStats/` com o projeto completo: App, Core, Helper, testes, scripts, docs, site, CI, projeto Xcode, recursos e traduções, README (en e pt-BR), CHANGELOG, `THIRD_PARTY_NOTICES.md`, `.gitignore` e este relatório. São 208 arquivos: os 201 versionados na base (41 deles alterados), 5 novos de código e teste, este relatório e o manifesto |
| Excluído | `.git`, `.build`, `DerivedData`, `build/`, caches, logs, `.DS_Store`, binários intermediários, arquivos pessoais. A cópia usada para reproduzir os bugs na base também ficou de fora |
| Hash por arquivo | `OptiStats/MANIFEST-SHA256.txt` (SHA-256 de cada arquivo do pacote) |
| Tamanho e SHA-256 do ZIP | Um arquivo não pode conter o próprio hash. Eles estão em `OptiStats-Auditoria-Corrigida-v3.zip.sha256`, ao lado do ZIP, e na cópia deste relatório entregue fora do ZIP |
