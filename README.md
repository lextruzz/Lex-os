# Lex OS

A gaming optimization toolkit for Windows 11. Lex OS strips background junk, tunes Windows for
games, and measures the result, all on top of a normal Windows install.

> Status: **v0.1, untested on real hardware.** Test on your own PC before selling it.

## Two ways to install

1. **Lex OS Image Builder (full custom OS).** The customer downloads the official Windows 11 ISO from
   Microsoft and runs `builder\Build-LexISO.ps1` on it. The builder strips the image on their PC and
   makes `LexOS.iso`, which installs a stripped Windows and applies Lex OS on first sign-in.
   Lex OS never redistributes Windows itself (Microsoft's license doesn't allow that), the same way
   tiny11builder works.
2. **On top of an existing install.** Run `Start-LexOS.cmd` on any Windows 11 PC.

## Image Builder

```powershell
# admin PowerShell, needs the free Windows ADK "Deployment Tools" for oscdimg.exe
.\builder\Build-LexISO.ps1 -IsoPath D:\Win11_24H2_English_x64.iso
.\builder\Build-LexISO.ps1 -IsoPath D:\Win11.iso -Edition 'Windows 11 Home' -FirstBootPreset Performance
.\builder\Build-LexISO.ps1 -IsoPath D:\Win11.iso -DisableDefender     # experimental
```

Removes every preinstalled app except Store, Xbox, Windows Security, Photos, Calculator, Notepad,
Terminal, Paint, Snipping Tool, Media Player and codecs; removes IE mode, WordPad, Steps Recorder,
Quick Assist, Fax/Scan, handwriting/OCR/math, legacy Media Player, PowerShell ISE, Windows Hello face,
Recall, PowerShell 2.0, Work Folders and OneDrive setup; blocks Outlook/Dev Home/Teams auto-installs;
turns off reserved storage; allows a local account; cleans and recompresses the image.
Disk selection in setup stays manual, so it never wipes a drive by itself.

## What's in it

| Part | What it does |
|---|---|
| `Start-LexOS.cmd` | Double-click launcher. Asks for admin rights, opens the menu. |
| `LexOS.ps1` | The menu: apply a preset, pick tweaks one by one, undo everything. |
| `src/Tweaks.ps1` | The tweak catalog (gaming, power, background, visual, advanced). |
| `src/LexOS.Core.psm1` | The engine. Saves every original value before changing it, so everything can be undone. |
| `src/Compat.ps1` | Game / Store / Xbox compatibility check and the one-click anti-cheat fix. |
| `bench/LexBench.ps1` | Before/after benchmarks with PresentMon: avg FPS, 1% and 0.1% lows, latency. |
| `builder/Build-LexISO.ps1` | **Lex OS Image Builder**: turns the customer's own Windows 11 ISO into a stripped Lex OS installer. |
| `docs/COMPATIBILITY.md` | Which games work and what anti-cheats need. |
| `docs/BENCHMARKING.md` | How to get numbers that hold up when people re-test them. |

## Presets

| Preset | What's in it |
|---|---|
| **EXTREME** (default) | Everything: the Basic and Performance tweaks plus IRQ affinity, MSI mode, GPU locked at full clocks, CPU C-states off, global timer resolution, dynamic tick off, small input buffers, fullscreen optimizations off, hard service cuts, and the security trade-offs (Memory Integrity, Hyper-V/VBS, Spectre mitigations, Defender real-time). |
| **Performance** | Basic tweaks plus scheduler tuning, power throttling off, network card latency tuning, leaner file system, Defender game-folder exclusions, debloat. No security trade-offs. |
| **Basic** | Clean, debloated Windows: Game Mode, no background recording, telemetry and ads off, power plan, and so on. |

Some Extreme tweaks help on one PC and hurt on another (for example, C-states off can lower boost
clocks on a hot X3D chip). Benchmark with LexBench and undo the ones that don't pay off on your hardware.

Run `.\LexOS.ps1 -Action List` to see every tweak with a one-line explanation.

## Safety

- A Windows restore point is created before tweaks are applied.
- Every registry value, service setting, power plan and boot setting is saved to
  `C:\ProgramData\LexOS\state.json` before it changes. **Undo everything** puts them back.
  That folder is locked so only administrators can edit it.
- **Exception:** removed bloat apps are not reinstalled by Undo (it tells you so). Reinstall any you
  want from the Microsoft Store. Apps that hold data or matter for work/family (Sticky Notes, Outlook,
  work Teams, Family Safety) are never removed.
- Logs: `C:\ProgramData\LexOS\logs\`.
- Before applying, Lex OS shows one screen listing the Windows security features Extreme turns off.
  `-Force` skips it on the command line.
- Not touched: Windows Update, Secure Boot/TPM. Defender real-time protection can only be turned off
  after the user turns off Tamper Protection themselves (Windows doesn't allow programs to do it).

## Quick start (on your Windows PC)

1. Download this repo as a zip and extract it.
2. Put PresentMon in `bench\tools\` (see the README there).
3. Benchmark stock Windows first: `Start-LexOS.cmd` > **5** > label `stock`.
4. Preview the changes without making them: `powershell -ExecutionPolicy Bypass -File .\LexOS.ps1 -Action Apply -DryRun` (from an admin terminal).
5. `Start-LexOS.cmd` > **1** (EXTREME). Restart.
6. Benchmark again with the label `lexos` and compare.

## Command line

```powershell
.\LexOS.ps1 -Action List
.\LexOS.ps1 -Action Apply -Preset Extreme|Performance|Basic [-DryRun] [-Force] [-NoRestorePoint]
.\LexOS.ps1 -Action Apply -Ids hags-on, power-plan
.\LexOS.ps1 -Action Revert                 # undo everything
.\LexOS.ps1 -Action Revert -Ids debloat    # undo one tweak

.\bench\LexBench.ps1 -Game cs2 -Label stock -Runs 3 -Seconds 60
.\bench\LexBench.ps1 -Compare .\bench\results\<stock>.json, .\bench\results\<lexos>.json
```

## Roadmap

- [ ] First real test run on a 9850X3D + RTX 5080
- [ ] Per-game config files (Fortnite, CS2, Valorant)
- [ ] NVIDIA driver clean install + profile settings
- [ ] Windows app (GUI) instead of the console menu
- [ ] Licensing / activation for paid copies
