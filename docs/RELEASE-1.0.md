# Silicon System Monitor 1.0

## Português brasileiro

Monitor nativo para a barra de menus do macOS, feito para Apple Silicon. Esta é a entrega oficial com as correções da auditoria de dezembro de 2026.

- **Iniciar com o macOS corrigido:** a preferência acompanha o estado real do sistema, informa quando falta aprovação e permite abrir Itens de Início. Restaurar os padrões confirma a remoção do registro e informa eventuais falhas.
- **macOS Debloat oficial no Terminal:** o gerenciamento interno de serviços e seu catálogo foram removidos. O atalho na tela Início explica o comando e pede confirmação antes de abrir o utilitário oficial em uma sessão interativa do Terminal.
- **Menos trabalho em segundo plano:** capacidade dos volumes reaproveitada por até 30 segundos e nomes de processos armazenados por identidade. Sem novos timers ou coletores.
- **Rede corrigida:** os totais da sessão continuam acumulando quando o contador de uma interface reinicia, por exemplo ao reconectar um adaptador.
- **Interface refinada:** cartões e barra lateral com mais espaço, atalhos organizados e ferramenta de limpeza de armazenamento removida; espaço livre e atividade de disco continuam disponíveis.
- Nome Silicon System Monitor na barra lateral. Mantidas a tela Início, os gráficos, os sensores, as ferramentas de memória, o monitoramento de disco e o controle opcional das ventoinhas.

**Instalação:** baixe `Silicon-System-Monitor-1.0.dmg`, abra a imagem e arraste **Silicon System Monitor.app** para **Aplicativos**, substituindo a cópia anterior. Requer macOS 13 ou posterior e Apple Silicon. A assinatura é ad hoc, sem notarização Apple; se o macOS bloquear a abertura, use Ajustes do Sistema → Privacidade e Segurança. Para controle manual das ventoinhas, atualize o helper em Preferências → Ventoinhas.

Quem usou o Debloat interno mantém seu registro em `~/Library/Application Support/OptiStats/debloat-snapshot.json`. A atualização preserva esse arquivo; os serviços podem ser reativados no utilitário oficial. O novo atalho não restaura nem aplica configurações automaticamente.

## English

Native macOS menu bar monitoring for Apple Silicon. This official release includes the December 2026 audit fixes.

- Launch at login reflects the actual system registration, explains pending approval and verifies removal when resetting preferences.
- The embedded Debloat manager and catalog have been removed. The Home shortcut explains the command and asks for confirmation before opening the official macOS Debloat tool in an interactive Terminal session.
- Volume capacity is cached for up to 30 seconds and process names are cached by identity, without adding timers or collectors.
- Network session totals survive interface counter resets, including adapter reconnections.
- Storage cleanup and file analysis tools were removed; free space and disk activity monitoring remain. Refined cards and sidebar, with no added animations or collectors.
- The sidebar displays Silicon System Monitor. Home, charts, sensors, memory tools, disk monitoring and optional fan controls remain available.

**Install:** open `Silicon-System-Monitor-1.0.dmg` and drag **Silicon System Monitor.app** to **Applications**, replacing the previous copy. Requires macOS 13 or later and Apple Silicon. Ad-hoc signed, not Apple notarized. If blocked, allow opening in System Settings → Privacy & Security. Update the optional helper in Preferences → Fans if you use manual fan control.

Existing `~/Library/Application Support/OptiStats/debloat-snapshot.json` files are preserved. Previously disabled services can be re-enabled using the official tool; the shortcut never applies or restores settings automatically.

See [the December audit](AUDITORIA-2026-12.md) and [release validation](VALIDACAO-1.0.md) for verification scope.

Built by [Anglerson](https://github.com/Anglersondev). [Third-party notices](../THIRD_PARTY_NOTICES.md).
