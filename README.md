# Lex OS

A gaming optimization toolkit for Windows 11. Lex OS strips background junk, tunes Windows for
games, and measures the result, all on top of a normal Windows install.

> Status: **v0.1, untested on real hardware.** Test on your own PC before selling it.

## Why "on top of Windows" and not a custom ISO

Microsoft's license doesn't allow selling or redistributing a modified Windows installer.
Lex OS runs on a Windows install the customer already owns, like AtlasOS and ReviOS do.
That's what makes it legal to sell.

## What's in it

| Part | What it does |
|---|---|
| `Start-LexOS.cmd` | Double-click launcher. Asks for admin rights, opens the menu. |
| `LexOS.ps1` | The menu: apply a preset, pick tweaks one by one, undo everything. |
| `src/Tweaks.ps1` | The tweak catalog (gaming, power, background, visual, advanced). |
| `src/LexOS.Core.psm1` | The engine. Saves every original value before changing it, so everything can be undone. |
| `bench/LexBench.ps1` | Before/after benchmarks with PresentMon: avg FPS, 1% and 0.1% lows, latency. |
| `docs/BENCHMARKING.md` | How to get numbers that hold up when people re-test them. |

## Presets

- **Recommended**: every Safe and Moderate tweak.
- **Minimal**: Safe tweaks only.
- **Advanced** tweaks (Memory Integrity off, dynamic tick off, search indexing off) are never applied by a
  preset. You pick them one by one, and Lex OS shows a warning first.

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
- Not touched on purpose: Windows Defender, Windows Update, Secure Boot/TPM, Spectre mitigations.

## Quick start (on your Windows PC)

1. Download this repo as a zip and extract it.
2. Put PresentMon in `bench\tools\` (see the README there).
3. Benchmark stock Windows first: `Start-LexOS.cmd` > **4** > label `stock`.
4. Preview the changes without making them: `powershell -ExecutionPolicy Bypass -File .\LexOS.ps1 -Action Apply -DryRun` (from an admin terminal).
5. `Start-LexOS.cmd` > **1** (Recommended). Restart.
6. Benchmark again with the label `lexos` and compare.

## Command line

```powershell
.\LexOS.ps1 -Action List
.\LexOS.ps1 -Action Apply -Preset Recommended [-DryRun] [-NoRestorePoint]
.\LexOS.ps1 -Action Apply -Ids hags-on, power-plan
.\LexOS.ps1 -Action Revert                 # undo everything
.\LexOS.ps1 -Action Revert -Ids debloat    # undo one tweak

.\bench\LexBench.ps1 -Game cs2 -Label stock -Runs 3 -Seconds 60
.\bench\LexBench.ps1 -Compare .\bench\results\<stock>.json, .\bench\results\<lexos>.json
```

## Roadmap

- [ ] First real test run on a 9850X3D + RTX 5080
- [ ] Per-game configs
- [ ] NVIDIA driver clean install + profile settings
- [ ] Windows app (GUI) instead of the console menu
- [ ] Licensing / activation for paid copies
