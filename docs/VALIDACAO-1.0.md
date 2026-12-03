# Silicon System Monitor 1.0 — validação da entrega oficial

Integração de 03/12/2026 do pacote `Silicon-System-Monitor-Auditoria-2026-12.zip`.

- SHA-256 do ZIP fornecido: `a279f212a695d0e3734d292023f08b8cccaea7f0bf63673327c942d73d7e1d7a`.
- Os 211 arquivos do manifesto externo foram conferidos antes da integração.
- O conteúdo do repositório foi substituído pelo pacote correto; nenhuma alteração da preparação do ZIP OptiStats anterior foi reaproveitada.
- A versão pública permanece **1.0**. Para distinguir este instalador do anterior, o identificador interno sobe de build 2 para build 3.
- Nome, ícones, licença MIT e identificador do app preservados conforme o pacote oficial.

## Verificações locais

- `python3 scripts/check_localization.py`: aprovado, inglês e pt-BR.
- `python3 scripts/check_site.py`: aprovado, metadados, links locais e downloads da versão 1.0.
- `python3 scripts/generate_xcodeproj.py`: 63 fontes e 7 tabelas de strings; projeto atualizado para a build 3.
- `git diff --check`: aprovado.
- `scripts/build_app.sh`: Core, helper e app compilados em arm64 com otimização e alvo mínimo macOS 13. Assinatura ad hoc verificada com `codesign --verify --deep --strict`.
- `scripts/check_hardware_regressions.sh`: 47 verificações simuladas aprovadas, sem escrita no SMC. Telemetria real em Mac16,8: 66 sensores de temperatura, duas ventoinhas e fontes de energia SMC/IOReport.
- Este Mac tem somente Command Line Tools, sem o módulo XCTest. Os testes completos do Core e o build Xcode são executados nos ambientes do GitHub Actions antes da publicação.

Não foram executados logout/login, alterações reais em Itens de Início, execução do utilitário Debloat, escrita nas ventoinhas, benchmark comparativo ou revisão manual de acessibilidade/Claro/Escuro.

## Publicação

O workflow manual CI recebe o SHA exato de `main`. A publicação só ocorre depois dos testes do Core no Linux e nos dois ambientes macOS, das verificações de localização/site/projeto, das regressões de hardware, dos builds Xcode e da validação do DMG com SHA-256.

O workflow atualiza a tag **v1.0**, substitui o instalador e seu checksum, atualiza as notas desta mesma release e solicita a publicação do site. Os resultados ficam disponíveis em [GitHub Actions](https://github.com/Anglersondev/silicon-system-monitor/actions/workflows/ci.yml).

O relatório da auditoria original permanece em [AUDITORIA-2026-12.md](AUDITORIA-2026-12.md); ele descreve os testes Linux anteriores à integração e as limitações daquele ambiente.

Se o executor `macos-26` ficar na fila, a publicação manual aceita `macos26_runner=macos-latest`. O workflow confirma macOS 26 antes de executar as mesmas verificações; uma mudança futura da imagem interrompe o job. Os jobs normais continuam usando `macos-26`.
