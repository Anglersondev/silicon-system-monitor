# Silicon System Monitor 1.0 — build 2

Integração de 2026-11-30 do pacote OptiStats-Auditoria-Corrigida-v3.zip.
SHA-256 original: `c24386af430625a5c3c0b2d1691e6447d287c2cad1abcbf8f3e2da1846909b83`.
Os 207 arquivos do manifesto fornecido foram conferidos antes da integração.

A base do Silicon System Monitor já continha as correções anteriores da auditoria. Esta integração acrescenta a tela Início, a barra lateral agrupada, o popover de memória, a correção de abertura do otimizador sem indicador de RAM, a leitura seletiva da bateria e nove testes. Mantém nome, ícones, licença MIT, scripts de distribuição e as correções existentes.

## Verificações locais

- `python3 scripts/check_localization.py`: OK.
- `python3 scripts/check_site.py`: OK, inglês e pt-BR.
- `python3 scripts/generate_xcodeproj.py`: 64 fontes; projeto regenerado para a nova tela e build 2.
- `git diff --check`: OK.
- `scripts/build_app.sh`: build otimizada arm64 do Core, helper e app concluída; assinatura ad hoc verificada.
- `scripts/check_hardware_regressions.sh`: 47 verificações simuladas aprovadas, sem escrita no SMC; smoke test de telemetria real em Mac16,8 encontrou 74 sensores de temperatura, duas ventoinhas e fontes de energia.
- `swift test --package-path Packages/OptiStatsCore`: não concluído localmente; Command Line Tools sem o módulo XCTest. A publicação exige que esta suíte passe nos jobs Linux e macOS do GitHub Actions, além do build Xcode e das regressões.

Não foram executados benchmark comparativo, testes de escrita nas ventoinhas nem revisão manual completa de acessibilidade/Claro/Escuro. O relatório original é histórico e não substitui estes resultados.

## Publicação

A versão pública permanece 1.0; o identificador interno sobe de build 1 para build 2. O workflow CI permite publicação manual em `main`, vinculada ao SHA exato informado, depois de todos os testes. Atualiza a tag v1.0, substitui o DMG e seu SHA-256, atualiza as notas e solicita a publicação do site. As execuções ficam disponíveis em [GitHub Actions](https://github.com/Anglersondev/silicon-system-monitor/actions).
