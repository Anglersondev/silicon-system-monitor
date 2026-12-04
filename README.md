# Silicon System Monitor

**Monitor CPU, GPU, RAM, temperatures and fan speed from the macOS menu bar.** Silicon System Monitor is an open-source Swift, SwiftUI and AppKit utility for Apple silicon Macs. Keep the indicators you use in the menu bar, open detailed charts when a reading needs context, and control the fans on supported models with an optional helper.

[Download for macOS](https://github.com/Anglersondev/silicon-system-monitor/releases) · [Português do Brasil](README.pt-BR.md) · [Report an issue](https://github.com/Anglersondev/silicon-system-monitor/issues/new)

## Home overview

Open **Preferences → Home** for CPU, memory, free disk space and battery or power cards, CPU/GPU history, attention notices and quick actions. The grouped sidebar organizes monitoring, maintenance and system settings. Home uses the existing collectors and history, and stops requesting readings when the window is hidden or minimized.

## Screenshots

Home dashboard and menu bar settings. Values shown are demo data.

![Home dashboard with CPU, memory, disk and battery cards](docs/images/home-dashboard.png)

![Menu bar settings with compact indicators and switches](docs/images/menu-bar-settings.png)

## What you can monitor

| Area | What Silicon System Monitor shows |
| --- | --- |
| CPU and GPU | Live utilization, recent activity and details from the sensors and counters your Mac exposes. |
| Memory | RAM usage, pressure, swap and memory grouped by app, including its helper processes. |
| Temperatures and fans | Available temperature sensors, fan speed in RPM and recent history for supported readings. |
| Battery and power | Battery state and energy or power readings where the hardware exposes them. |
| Disk and network | Storage and disk activity, plus upload and download rates. |

Sampling is configurable. Choose **Economy**, **Balanced**, **Real-time** or a custom setup. Collectors share a scheduler, read on demand and keep a bounded history. The interface is available in English and Brazilian Portuguese.

## Optional controls and maintenance

- **Fan control.** RPM readings are read-only by default. On supported hardware, the optional privileged helper enables Manual, 100% and Smart Boost modes. Select Automatic to return fan control to macOS. Smart Boost falls back to Automatic when fan data becomes stale or thermal pressure becomes critical.
- **Memory review.** Inspect memory-heavy apps, review large apps that have stayed in the background and choose which ones to ask to quit normally. The review protects essential processes and configured apps.
- **Disk monitoring.** View free space and disk activity.
- **Start with macOS.** Turn on **Preferences → General → Start with macOS** to start monitoring in the menu bar after you log in, without opening windows. It is off on new installations and uses the macOS login items (`SMAppService`). If macOS asks for approval, the app says so and opens **System Settings → General → Login Items**.
## Compatibility

| Requirement | Support |
| --- | --- |
| Mac | Apple silicon, arm64 |
| Operating system | macOS 13 Ventura or later |
| Languages | English and Brazilian Portuguese |
| Sensors and fan control | Vary by Mac model. Fan writes require compatible hardware and the optional helper. |

Monitoring runs locally, and the app makes no network requests.

## Install on Mac

1. Download `Silicon-System-Monitor-1.0.dmg` and its matching `.sha256` file from [GitHub Releases](https://github.com/Anglersondev/silicon-system-monitor/releases).
2. From the directory containing both files, verify the download.

   ```sh
   shasum -a 256 -c Silicon-System-Monitor-1.0.dmg.sha256
   ```

3. Open the disk image and drag **Silicon System Monitor** into **Applications**.
4. Launch the app and choose your indicators in **Preferences → Menu Bar**. If you already use OptiStats, quit it before starting its successor.

The release notes document signing information and known hardware limitations.

## Build from source

The native build supports the macOS Command Line Tools. Use full Xcode to build from the project file and run the XCTest suite on macOS.

```sh
./scripts/build_app.sh
swift test --package-path Packages/OptiStatsCore
python3 scripts/check_localization.py
python3 scripts/check_site.py
```

| Source | Responsibility |
| --- | --- |
| [App](App/OptiStats) | SwiftUI and AppKit interface, menu bar indicators, system collectors and preferences. |
| [Core](Packages/OptiStatsCore) | Sampling, metric calculations and policies for memory, maintenance and fan control. |
| [Helper](Helper/OptiStatsHelper) | Optional privileged component for supported fan writes. |
| [Tests](Tests/HardwareRegression) | Hardware-independent fan regression tests and a read-only telemetry smoke test. |

[Architecture](docs/ARCHITECTURE.md) · [Changelog](CHANGELOG.md) · [CI](https://github.com/Anglersondev/silicon-system-monitor/actions)

## Support

For a bug report, include the app version, macOS version, Mac or chip model, enabled modules and steps to reproduce the issue. For a sensor or fan issue, include the relevant reading and mode. [Open an issue](https://github.com/Anglersondev/silicon-system-monitor/issues/new)

## Credits and license

Silicon System Monitor is maintained by Anglerson and continues [OptiStats](https://github.com/Anglersondev/OptiStats). [Stats by exelban](https://github.com/exelban/stats) was the main reference for macOS monitoring. [Dusty](https://github.com/yagcioglutoprak/dusty) inspired the memory review workflow.

[MIT license](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md)
