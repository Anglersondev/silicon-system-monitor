![Silicon System Monitor product artwork](docs/images/silicon-system-monitor-cover.jpg)

# Silicon System Monitor

Native macOS menu bar system monitor for Apple silicon. See CPU, GPU, RAM, temperatures, and fan speeds at a glance. Use optional fan control on supported Macs. Built in Swift and AppKit.

[Português do Brasil](README.pt-BR.md)

## macOS 1.0

Version 1.0 is in preparation. The Mac disk image and its SHA-256 checksum will be available in GitHub Releases. [Releases](https://github.com/Anglersondev/silicon-system-monitor/releases)

## Monitoring and controls

- **System activity** — CPU, GPU, memory, battery, power, storage, and network activity in the menu bar.
- **Sensors** — Temperature and fan speed readings, with recent history for supported metrics.
- **Fan control** — Manual and Smart Boost modes on supported Macs through an optional helper. Fan speeds can be monitored without installing the helper.
- **Memory review** — Inspect memory pressure and see which apps use the most RAM before choosing whether to quit them.

The app targets Apple silicon and macOS 13 or later. Available sensor readings and fan controls vary by Mac model.

## Credits

Silicon System Monitor continues the OptiStats project. Stats by exelban was the primary reference. Dusty inspired the memory review workflow, and mac-os-debloat provided the catalog for optional service management. [OptiStats](https://github.com/Anglersondev/OptiStats) · [Stats](https://github.com/exelban/stats) · [Dusty](https://github.com/yagcioglutoprak/dusty) · [mac-os-debloat](https://github.com/OleksandrKrupko/mac-os-debloat)
