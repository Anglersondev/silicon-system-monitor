# Silicon System Monitor 1.0 for macOS

The first Silicon System Monitor release brings OptiStats to a new repository under the MIT license. It uses the corrected OptiStats audit source as its base.

## In this release

- Live CPU, GPU, RAM, temperatures, power, battery, disk and network readings in the menu bar.
- Fan RPM monitoring and optional Manual, 100% and Smart Boost controls on supported Macs.
- Memory pressure review, grouped app usage and optional storage and service maintenance.
- Audit fixes for Smart Boost fallback, service restoration records, cleanup paths, stale readings and sampling across system sleep and screen lock.
- English and Brazilian Portuguese documentation and a new app icon.

## Install

Requires a Mac with Apple silicon and macOS 13 Ventura or later. Download the DMG and its SHA-256 file, verify them with `shasum -a 256 -c Silicon-System-Monitor-1.0.dmg.sha256`, then drag **Silicon System Monitor** into **Applications**. If OptiStats is open, quit it before launching Silicon System Monitor.

The app is signed ad hoc and the DMG is distributed without Apple notarization. Sensor readings and fan control vary by hardware. The optional helper is required to write supported fan settings.

The **Source code** archives are generated from the `v1.0` tag. The repository includes build instructions, the MIT license and third-party notices.
