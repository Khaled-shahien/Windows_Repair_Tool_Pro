# Windows Repair Tool Pro

[![Windows Quality Checks](https://github.com/Khaled-shahien/Windows_Repair_Tool_Pro/actions/workflows/windows-ci.yml/badge.svg?branch=main)](https://github.com/Khaled-shahien/Windows_Repair_Tool_Pro/actions/workflows/windows-ci.yml)

Windows Repair Tool Pro (WinRTP) is a Windows maintenance toolkit that gathers
173 repair, cleanup, disk, network, driver, app, laptop test and tweak tools behind one
modern Arabic/English desktop interface. It also shows a detailed report of the
PC's hardware and software, and ships as a single `WinRTP.exe` that runs
directly from a USB stick.

## Screenshots

Captured from the running app on Windows 11.

| Home | Device specifications | Category | Search |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/01-home-en.png" width="200" alt="Home page with the hero banner, This PC tiles and quick actions"> | <img src="docs/screenshots/02-device-specs-en.png" width="200" alt="Detailed device specifications for system, CPU, RAM and storage"> | <img src="docs/screenshots/03-category-en.png" width="200" alt="Optimize OS category with tool cards and safety badges"> | <img src="docs/screenshots/04-search-en.png" width="200" alt="Instant search results for dns"> |

| Arabic home | Arabic specifications | Safety confirmation | Contact |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/05-home-ar.png" width="200" alt="Home page in Arabic with a right-to-left layout"> | <img src="docs/screenshots/06-device-specs-ar.png" width="200" alt="Device specifications in Arabic"> | <img src="docs/screenshots/07-confirm-en.png" width="200" alt="Question before a risky tool: what it will do, whether it can be undone, and a restore point first button"> | <img src="docs/screenshots/08-contact-en.png" width="200" alt="Contact the developer page"> |

| Undo & activity | Tweaks as switches | Driver Center | Arabic Driver Center |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/17-undo-en.png" width="200" alt="Undo and activity page with put back buttons and the result of each tool"> | <img src="docs/screenshots/18-tweaks-ar.png" width="200" alt="Tweaks in Arabic, each with an on or off switch"> | <img src="docs/screenshots/09-drivers-en.png" width="200" alt="Driver Center listing devices without a driver and the install buttons"> | <img src="docs/screenshots/10-drivers-ar.png" width="200" alt="Driver Center in Arabic"> |

| App Store | Laptop Test | Keyboard test | Battery health |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/11-apps-en.png" width="200" alt="App Store with programs grouped by type and an install selected button"> | <img src="docs/screenshots/12-laptop-test-ar.png" width="200" alt="Laptop Test category in Arabic"> | <img src="docs/screenshots/13-keyboard-test-en.png" width="200" alt="Keyboard test where pressed keys turn green"> | <img src="docs/screenshots/14-battery-test-en.png" width="200" alt="Battery health with wear, cycle count and live power"> |

| Technician Tools | Technician Tools (Arabic) |
|:---:|:---:|
| <img src="docs/screenshots/15-tech-tools-en.png" width="200" alt="Technician Tools: health report, startup manager, speed test, network info, big files, browser cache, pause updates, license status"> | <img src="docs/screenshots/16-tech-tools-ar.png" width="200" alt="Technician Tools in Arabic"> |

## Features

- 173 tools in 13 categories: Optimize OS, Disk, Advanced, Repair, Security &
  Privacy, Drivers, Laptop Test, Technician Tools, Apps (Winget), Maintenance, User Accounts, Tweaks, and
  Windows & Office (activation with your own keys only)
- Driver Center: finds every device with a missing or faulty driver and
  installs the right one, first from drivers already on the PC, then from a
  `Drivers` folder on the USB stick (matched by Hardware ID, works offline),
  then through the laptop maker's official tool, then from Microsoft Windows
  Update
- App Store: pick from 44 popular programs (browsers, IDM, VLC, K-Lite,
  Foxit, WinRAR, 7-Zip, antivirus, WhatsApp, AnyDesk, runtimes...) and install
  them all in one go, silently, from their official sources through Winget;
  programs that are already installed are skipped. The list is
  `src/WinRTP-Apps.csv`, so adding a program is one line
- Laptop Test: a full check of a laptop before buying, selling or handing it
  over: screen colors (dead pixels), brightness, every keyboard key, touchpad,
  touch screen, left/right speakers, microphone, camera, battery health and
  cycle count, charger and charging port, USB / HDMI / SD / network ports,
  Wi-Fi and Bluetooth, and drive health, then a report saved to the Desktop
- Technician Tools: a one-page PC health report with a score (license,
  drives, battery, antivirus, drivers, blue screens, updates) saved to the
  Desktop, a startup manager that turns startup programs on or off the same
  way Task Manager does, an internet speed and connection test (ping, loss,
  jitter, DNS, download), network information with the public IP, the
  biggest files and folders on a drive, clearing the browser cache while
  keeping passwords and history, pausing Windows Update for 1-5 weeks, and
  the Windows / Office license status
- Official drivers for this laptop: one click downloads and installs every
  official driver for the exact model with the maker's own tool, silently:
  Dell Command | Update, HP Image Assistant, Lenovo System Update and the
  Surface packs, with optional BIOS / firmware updates. For Acer, Toshiba /
  Dynabook, ASUS, MSI, Samsung and others it installs the maker's driver app
  and the Windows Update drivers they publish, and opens the official page
- Microsoft Surface driver & firmware packs: recognises the model by the name and
  number that the device reports (Laptop, Laptop Go, Laptop Studio, Pro, Book, Go,
  Studio; Intel, AMD and Snapdragon variants) and installs the official `.msi` for
  it and for this version of Windows, or downloads it to the USB stick for another
  device. A pack made for another model or a newer Windows is refused
- Detailed device specifications: system and motherboard, CPU, every RAM
  module, drives with health and temperature, GPUs, displays, sound card,
  network and Wi-Fi adapters, battery, Windows, security, and other devices,
  with copy and save-report buttons
- Full Arabic and English interface with right-to-left layout; the choice is saved
- Asks before it acts: every tool has a level (Safe / Caution / Risky). Caution
  and Risky tools first say, in both languages, what they will do and whether it
  can be undone. "Restore point first" makes one and then goes on by itself
- Undo & activity: settings that a tool changes are written down with their
  earlier value and can be put back with one click. The page also lists every tool
  that ran and how it really ended (done, partly done, restart needed, failed...)
- Tweaks are switches: they show whether a tweak is on, and turning one off
  brings back the setting that was there before, not a guess
- Looks before cleaning: junk files, crash dumps and caches are measured first and
  removed only after you agree. Links to other folders are never followed
- Instant search across all tools in both languages (`Ctrl+F`)
- Classic console menu still available from the GUI or on its own
- Single-file `WinRTP.exe` that needs no installation

## Tech stack

- Windows PowerShell 5.1 with WPF (XAML) for the GUI
- Batch (`cmd.exe`) menus that start each tool (`WindowsRepairToolPro.bat --run <label>`)
- PowerShell engines that do the work, write down earlier settings and return a clear result
- CIM/WMI queries in a background runspace for the device specifications
- C# launcher compiled with the .NET Framework 4.x `csc.exe` that ships with Windows
- Pester 6 and PSScriptAnalyzer, run by GitHub Actions together with the exe build

## Architecture

```text
src/
├── WinRTP-GUI.ps1             # WPF GUI, tool catalog, translations, device specs
├── WinRTP-Core.ps1            # shared: settings, undo list, tweaks table, safe file removal
├── WinRTP-System.ps1          # the tools that change Windows, one function for each
├── WinRTP-Drivers.ps1         # Driver Center engine: detect devices, install drivers
├── WinRTP-Apps.ps1            # Apps bundle: installs the programs you pick with Winget
├── WinRTP-Apps.csv            # The App Store list (group, name, Winget id, source)
├── WinRTP-LaptopTest.ps1      # Laptop Test window: hardware tests and the report
├── WinRTP-Tools.ps1           # Technician tools: health report, startup, speed test...
├── WinRTP-GUI.bat             # GUI launcher (asks for Administrator)
├── WindowsRepairToolPro.bat   # classic menus; every tool is a :label that calls an engine
├── Version.txt
└── assets/
    └── avatar.jpg
launcher/
├── Launcher.cs                # single-file exe: extracts src/ and starts the GUI
├── app.manifest               # requireAdministrator
└── winrtp.ico
scripts/
└── build-exe.ps1              # builds dist/WinRTP.exe
tests/
├── Invoke-AllTests.ps1        # runs everything below at the same time
├── Test-WinRTP.ps1            # static checks (files, labels, translations, exe contents)
├── Core.Tests.ps1             # undo, tweaks, safe removal
├── System.Tests.ps1           # every system tool with replaced Windows commands
├── Engines.Tests.ps1          # drivers, apps and technician tools
├── Window.Tests.ps1           # the real window, off the screen, in both languages
├── Machine.Tests.ps1          # real changes and the exe, only on a throw-away GitHub machine
└── Guard.ps1                  # makes sure that the other tests can never change the PC
docs/
├── USER_GUIDE_AR.md           # full Arabic guide to every tool
└── screenshots/
```

A card in the window starts a label of the batch file in its own console window
and waits for its exit code (0 done, 1 failed, 2 cancelled, 3 restart needed,
4 partly done, 5 nothing changed, 9 not known), so the window and the classic menu always run the
same commands. Tweaks run in the background without a console.

WinRTP keeps its own files in `%ProgramFiles%\WinRTP`, where only administrators
can write: the scripts of the exe (`app`, one folder for each build), the undo list and
history (`Data`), saved settings (`Backups`), logs (`Logs`), working files (`Temp`) and
downloaded tools (`Tools`, `HPIA`). The language of the window is kept in
`%APPDATA%\WinRTP-GUI`. Reports go to the Desktop.

## Getting started

Download `WinRTP.exe` from the
[latest release](https://github.com/Khaled-shahien/Windows_Repair_Tool_Pro/releases/latest)
and run it. It asks for Administrator rights, unpacks itself to
`%ProgramFiles%\WinRTP\app` and opens the GUI. Run `WinRTP.exe --classic` for
the console menu.

To run from source:

```powershell
git clone https://github.com/Khaled-shahien/Windows_Repair_Tool_Pro.git
cd Windows_Repair_Tool_Pro
.\src\WinRTP-GUI.bat
```

To only look at the window, without Administrator rights and with every tool turned off:

```powershell
powershell -STA -ExecutionPolicy Bypass -File src\WinRTP-GUI.ps1 -Preview
```

To build the exe yourself:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-exe.ps1
```

No API keys, accounts, or extra software are required. Windows 10 or 11,
Administrator rights, and Winget (for the Apps tools) are needed.

## Testing

```powershell
Install-Module Pester -RequiredVersion 6.3.0 -Scope CurrentUser -Force -SkipPublisherCheck
Install-Module PSScriptAnalyzer -RequiredVersion 1.25.0 -Scope CurrentUser -Force
powershell -ExecutionPolicy Bypass -File tests\Invoke-AllTests.ps1
```

This runs 63 static checks, PSScriptAnalyzer and 407 Pester tests, and needs no
Administrator rights. The tests never repair, clean or change the PC: the registry is a
scratch key, files are in a temporary folder, and every command that changes Windows is
replaced by one that fails.

GitHub Actions runs the same checks on pushes and pull requests to `main`, builds
`WinRTP.exe`, and then uses the real tools on its throw-away machine: each tweak that
is not set there already is turned on and off, the hosts file and the firewall are reset and put back, an account is
made and deleted, old junk is removed, and the exe has to open the window.
`tests\Machine.Tests.ps1` refuses to run anywhere else.

## Safety

Many tools make real changes to Windows (registry, services, network, disks).
Read what a tool says before you continue. Settings can be put back from
"Undo & activity", but deleted files, accounts and keys cannot. For anything big,
make a restore point first (the button is in the sidebar), and do not interrupt DISM,
SFC, CHKDSK or Defender scans.

RAMMap and HP Image Assistant start only with a valid signature of their maker. A Surface
pack whose contents were changed is always refused, and one that Microsoft did not sign is
installed only after an extra question. Programs, runtimes and the Office tool come through
Winget, which compares each file with the checksum in its list.

Firmware and BIOS updates cannot be taken back, not even with a restore point. The exe is
not code-signed, so SmartScreen or an antivirus may warn about it; the full source is in
this repository for review.

## Project status

Version 2.3 adds Undo & activity, tweaks as switches, a question before every
Caution and Risky tool and cleaning that shows its sizes first, and moves the
files of WinRTP to a protected folder. Version 2.2 added the Technician Tools (health report, startup manager, speed
test, network info, big files, browser cache, pausing updates and license
status). Version 2.1 added the App
Store and the Laptop Test. Version 2.0 added one-click official drivers for the exact
laptop model. See
[docs/USER_GUIDE_AR.md](docs/USER_GUIDE_AR.md) for the detailed Arabic guide and
[CONTRIBUTING.md](CONTRIBUTING.md) to report bugs or propose changes.

## License

All rights reserved. Re-uploading or modifying the tool requires the
maintainer's permission; see [LICENSE](LICENSE).

## Maintainer

Built and maintained by [Khaled Shahien](https://github.com/Khaled-shahien).
