# Arquitetura

- **OptiStatsCore**: SwiftPM, Foundation/Dispatch, modelos, fórmulas, sensores, agendador, histórico limitado, análise de RAM e Smart Boost. Sem dependências externas.
- **Platform**: sysctl, Mach, libproc e leitura IOKit/SMC/HID/IOReport. Workspace fornece atividade dos apps por notificações, sem polling adicional.
- **AppEnvironment**: composição, demandas e eventos de energia/repouso. O histórico de crescimento e a interface são atualizados na main.
- **Shell/Preferences/Popovers**: AppKit, indicadores na barra e views atualizadas com coalescência. Painéis cancelam sua demanda ao fechar.
- **Helper**: daemon privilegiado opcional com socket Unix local; somente ele escreve em uma lista fixa de chaves de ventoinha. Limites vêm do SMC. Heartbeat existe no app somente enquanto há controle manual; perda da conexão/heartbeat restaura o automático.

## Ventoinhas

A instalação e a permissão manual são explícitas. Não há teste beta nem selo de validação física. Comandos conferem o alvo por leitura de volta; escritas diretas de modo sem efeito tentam Ftst. Restaurar Automático zera modos e alvos pertencentes ao helper, mantendo restauração pendente quando necessário. O heartbeat existente também reconcilia alvos próprios se o firmware os alterar durante o destravamento compartilhado. Testes de sequência usam SMC injetável.

A intenção Manual/100% fica em UserDefaults por modelo e versão principal do macOS. Na abertura e após repouso o app relê os limites, resolve 100% para o máximo atual e envia os comandos fora da main. Automático e desinstalação apagam essa intenção. Sair ou suspender restaura o hardware e preserva a escolha para a próxima sessão. A retomada após ligar ocorre ao iniciar a sessão, com Iniciar no login habilitado.

## Sensores

Valores de CPU/GPU fora de 10–125 °C são descartados. Média/máxima da CPU priorizam TCMb/TCMz quando presentes e plausíveis; tabelas por geração e HID fornecem fallback. HID não é suprimido só porque outra classe da CPU está disponível. Publicações de RPM/eletricidade não rejuvenescem temperaturas anteriores nem duplicam seu histórico.

## Memória

A revisão de RAM usa footprint por app, no mínimo 300 MB e uma hora observada em segundo plano, com apps protegidos excluídos. Um pedido de encerramento só ocorre após seleção e confirmação e revalida PID/horário de início. Não há encerramento forçado nem otimização automática. A leitura de espaço e atividade de disco continua sob demanda; as ferramentas de análise de arquivos e limpeza foram removidas.

## Recursos removidos

A ferramenta de limpeza de armazenamento e o atalho para Debloat foram removidos. Os arquivos de restauração de versões anteriores não são apagados e serviços previamente alterados não são modificados automaticamente.

## Iniciar com o macOS

`SMAppService.mainApp` (macOS 13+), sem LaunchAgent próprio. `LaunchAtLoginController` (Core) trata os quatro estados: `enabled`, `requiresApproval` (registrado aguardando aprovação; nunca tratado como desligado), `notRegistered` e `notFound`. Toda operação é conferida relendo o estado; a preferência em UserDefaults só espelha o estado real (sincronizada na abertura do app e da aba Geral) e o app nunca registra de novo por conta própria. Desligar remove também um registro pendente de aprovação. "Restaurar configurações padrão" desregistra e, se o macOS não confirmar, mantém a preferência ligada e avisa a pessoa (antes o erro era ignorado com `try?`). Ao iniciar pelo login o app só cria o ícone da barra; nenhuma janela é aberta.

## Regras reforçadas na auditoria 1.2

- **Repouso e bloqueio**: a amostragem só roda com o Mac acordado e desbloqueado (`SessionActivityState`). Ao despertar na tela de bloqueio, continua em pausa até o desbloqueio; se o estado de bloqueio não puder ser lido, retoma (nunca fica presa).
- **Idade máxima exibida**: a barra mostra "—" para valores com mais de `MetricsStore.maximumDisplayAge` (300 s, 2,5× o teto de 120 s da política). Contadores (CPU, disco, rede, IOReport, energia) toleram a mesma lacuna; repouso e pausa continuam zerando a linha de base.
- **Limpeza**: nenhum componente entre o home e o item pode ser link simbólico.
- **Encerramento manual**: a janela de processos aplica o bloqueio rígido da `ProtectionPolicy` (sistema/Apple, essenciais, o próprio app, sem identidade de app). A proteção suave (navegadores, IDEs…) não bloqueia uma escolha explícita.

## Ajustes de desempenho (auditoria de dezembro de 2026)

- **Disco**: a capacidade dos volumes (`volumeAvailableCapacityForImportantUsage`, que faz o APFS calcular o espaço purgável) é reaproveitada por até 30 s. A chave do cache é a lista barata de volumes montados, então montar ou ejetar um volume atualiza na hora. A taxa de leitura/escrita continua a cada amostra.
- **Rede**: o total da sessão por interface soma o tráfego mesmo quando o contador do kernel recomeça (adaptador reconectado, interface recriada); antes ficava em 0 até ultrapassar a linha de base antiga.
