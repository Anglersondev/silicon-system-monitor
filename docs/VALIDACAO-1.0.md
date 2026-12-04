# Silicon System Monitor 1.0 — validação

A interface foi revista com SwiftUI e AppKit, mantendo a coleta sob demanda e os controles de métricas. As ferramentas de limpeza de arquivos e o atalho Debloat foram removidos. A leitura de espaço e atividade de disco permanece.

O GitHub Actions executa testes do núcleo em Linux e macOS, valida localização, site e projeto, compila com Xcode, testa o helper com hardware simulado e verifica o DMG. O consumo de RAM e CPU não foi medido em benchmark comparativo. As capturas usam dados fictícios para proteger informações do computador.

[Resultados do GitHub Actions](https://github.com/Anglersondev/silicon-system-monitor/actions)
