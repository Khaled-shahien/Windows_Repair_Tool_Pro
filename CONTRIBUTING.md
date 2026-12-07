# Contributing Guide

Thank you for considering contributing to this project!

This tool is not open source: changes and redistribution need the
maintainer's permission (see [LICENSE](LICENSE)). Bug reports and suggestions
are always welcome, and pull requests are reviewed before anything is merged.

## Getting Started

1. Fork the repository.
2. Clone your fork: `git clone https://github.com/YOUR_USERNAME/Windows_Repair_Tool_Pro.git`.
3. Create a branch: `git checkout -b feat/your-feature`.
4. Make your changes following the code standards below.
5. Run `tests\Test-WinRTP.ps1` and `scripts\build-exe.ps1`; both must pass before review.
6. Commit using Conventional Commits format.
7. Push and open a Pull Request targeting `main`.

## Code Standards

- Keep the GUI (`src/WinRTP-GUI.ps1`) and the batch engine (`src/WindowsRepairToolPro.bat`) in step:
  every GUI tool card must call an existing `:label` in the batch file.
- Add every new tool with `Add-Tool`, with both English and Arabic names and descriptions.
- Add new UI text to both the `en` and `ar` tables in `$Str`.
- Mark tools that change the system as Caution (1) or Risky (2) so the GUI asks for confirmation.
- Save `.ps1` files as UTF-8 with BOM and keep CRLF line endings (`.gitattributes` enforces CRLF).
- Never add commands that bypass Windows or Office licensing.
- Never commit hardcoded secrets, API keys, credentials, or local machine paths.

## Commit Messages

Format: `type(scope): description`

Types: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`

## Pull Request Checklist

- [ ] `tests\Test-WinRTP.ps1` passes.
- [ ] `scripts\build-exe.ps1` builds `dist\WinRTP.exe`.
- [ ] Tested on Windows 10 or 11 as Administrator.
- [ ] GUI checked in both English and Arabic.
- [ ] No secrets or API keys are committed.
- [ ] PR description explains what changed and why.

## Bug Reports

Open an issue with:

- Windows version and build (`winver`)
- WinRTP version
- GUI or classic console
- Steps to reproduce
- Expected vs actual behavior
- Screenshots if applicable
