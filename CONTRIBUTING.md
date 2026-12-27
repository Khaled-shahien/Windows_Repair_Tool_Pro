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
5. Run `tests\Invoke-AllTests.ps1` and `scripts\build-exe.ps1`; both must pass before review.
6. Commit using Conventional Commits format.
7. Push and open a Pull Request targeting `main`.

## Code Standards

- Keep the GUI (`src/WinRTP-GUI.ps1`) and the batch engine (`src/WindowsRepairToolPro.bat`) in step:
  every GUI tool card must call an existing `:label` in the batch file.
- Add every new tool with `Add-Tool`, with both English and Arabic names and descriptions.
- Add new UI text to both the `en` and `ar` tables in `$Str`.
- Mark tools that change the system as Caution (1) or Risky (2) so the GUI asks for confirmation,
  and add an `Add-Note` line that says what the tool will do and whether it can be undone.
- Write system changes as a function in `src/WinRTP-System.ps1`, not as commands in the batch file.
  Write the earlier setting down with `Save-WrtpChange` before you change it, check the result, and
  return one of the exit codes at the top of that file.
- Add a test for every new tool. `tests/Guard.ps1` replaces the commands that change Windows; never
  call the real ones from a test.
- Keep files that run or are read with administrator rights in `Get-WrtpFolder`, never in `%TEMP%`,
  and check the signature of a downloaded tool before it starts.
- Save `.ps1` files as UTF-8 with BOM and keep CRLF line endings (`.gitattributes` enforces CRLF).
- Never add commands that bypass Windows or Office licensing.
- Never commit hardcoded secrets, API keys, credentials, or local machine paths.

## Commit Messages

Format: `type(scope): description`

Types: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`

## Pull Request Checklist

- [ ] `tests\Invoke-AllTests.ps1` passes.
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
