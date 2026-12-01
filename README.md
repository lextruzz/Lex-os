# Lex OS

A gaming optimization toolkit for Windows 11. Lex OS strips background junk, tunes Windows for
games, and measures the result, all on top of a normal Windows install.

> Status: **v0.1, untested on real hardware.** Test on your own PC before selling it.

**First time? Follow [docs/INSTALL-GUIDE.md](docs/INSTALL-GUIDE.md) step by step.**

## Build Lex OS (one double-click)

1. Download the official Windows 11 ISO from Microsoft (free): https://www.microsoft.com/software-download/windows11
2. Double-click **`Build-LexOS.cmd`**, pick the ISO, choose **Lex OS**, **Experimental** or **Lite**, type an account name.
3. 20-40 minutes later `LexOS-<date>.iso` is on your desktop, already checked by `builder\Test-LexISO.ps1`.
4. Write it to a USB stick with Rufus and install. On first sign-in a Lex OS setup screen applies the
   branding and the preset, puts **Lex OS Toolkit** on the desktop and restarts.

Branding (wallpaper, lock screen, About-page logo, accent colour) lives in `assets\branding`; replace the
placeholder files with your own and rebuild.

## Two ways to install

1. **Lex OS Image Builder (full custom OS).** The customer downloads the official Windows 11 ISO from
   Microsoft and runs `builder\Build-LexISO.ps1` on it. The builder strips the image on their PC and
   makes `LexOS.iso`, which installs a stripped Windows and applies Lex OS on first sign-in.
   Lex OS never redistributes Windows itself (Microsoft's license doesn't allow that), the same way
   tiny11builder works.
2. **On top of an existing install.** Run `Start-LexOS.cmd` on any Windows 11 PC.

## Image Builder

```powershell
# admin PowerShell on Windows 11; downloads Microsoft's oscdimg.exe (hash-checked) if the ADK isn't installed
.\builder\Build-LexISO.ps1 -IsoPath D:\Win11_24H2_English_x64.iso
.\builder\Build-LexISO.ps1 -IsoPath D:\Win11.iso -Edition 'Windows 11 Home' -FirstBootPreset Performance
.\builder\Build-LexISO.ps1 -IsoPath D:\Win11.iso -LocalUser Lex          # local account, no Microsoft account
.\builder\Build-LexISO.ps1 -IsoPath D:\Win11.iso -Experimental           # leaner image + Experimental preset (Valorant/FACEIT safe)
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
| `bench/LexTune.ps1` | Auto-tuner (menu T): applies each Extreme/Experimental tweak, benchmarks it, keeps only the ones that beat run-to-run noise on this PC, resumes itself after restarts. |
| `builder/Build-LexISO.ps1` | **Lex OS Image Builder**: turns the customer's own Windows 11 ISO into a stripped Lex OS installer. |
| `docs/COMPATIBILITY.md` | Which games work and what anti-cheats need. |
| `docs/BIOS-GUIDE.md` | BIOS/RAM tuning for 9850X3D/9800X3D + RTX 5080 (EXPO, PBO + Curve Optimizer, FCLK, subtimings, stability tests). |
| `docs/GAME-SETTINGS.md` | Fortnite / CS2 / Valorant settings checklist. |
| `docs/NETWORK-GUIDE.md` | Router/bufferbloat fixes, in-game network buffering, how to measure ping and jitter properly. |
| `docs/TESTING-FORTNITE.md` | Step-by-step Fortnite test plan: replay scene, stock vs each preset, LexTune. |
| `docs/research/` | The research behind every tweak: 5 reports and the list of every source opened. |
| `tools/` | Optional: NVIDIA Profile Inspector for the NVIDIA tweak. |
| `docs/BENCHMARKING.md` | How to get numbers that hold up when people re-test them. |
| `docs/PLAYBOOK-9850X3D.md` | Complete plan for the 9850X3D + B850M GAMING X WIFI6E + RTX 5080 PC: BIOS order with GIGABYTE menu paths, every Windows change in one table, high-risk list, testing plan. |
| `kit/9850X3D-B850M/` | Build kit for that PC (India): drivers + runtimes + NVIDIA driver at first sign-in, region/keyboard/time zone preset, answer file, SetupComplete, revert. Start with `BUILD-GUIDE.md`. |
| `playbook/` | `Apply-Playbook.ps1` (restore point + registry backup + Extreme + compatibility check, logged) and `Revert-Playbook.ps1`. |
| `bench/Get-PcReport.ps1` | Read-only "where do I stand" report (menu R): BIOS, RAM speed, GPU power limit/clocks/PCIe/ReBAR, anti-cheat state, what to push next. |
| `docs/REGISTRY-AUDIT.md` | Round-3 audit: every value Lex OS sets, checked against Microsoft docs, tweak packs and measurements. |

## Presets

| Preset | What's in it | Anti-cheat games |
|---|---|---|
| **EXTREME** (default) | Basic + Performance + NVIDIA low-latency profile (Low Latency Mode, unlimited shader cache, highest refresh), core unparking, upgrade-compatibility scan off, kernel-debug adapter and PC speaker off | All work |
| **Performance** | Basic + Defender shader-cache exclusions, network card latency tuning (desktops), game traffic QoS, Fault Tolerant Heap off, windowed-game flip model, device power saving off, telemetry tasks off, compatibility assistant/inventory off, sleep diagnostics off, firmware vendor-app installs blocked, unneeded auto-start services on demand, Windows Update keeps your drivers, debloat | All work |
| **Basic** | Clean Windows: gaming power plan, Game Mode, hardware GPU scheduling, no background recording, game audio not ducked during voice chat, telemetry/ads/widgets off, no peer-to-peer uploads, Edge not in background, network settings repaired, Sticky Keys popup off, snappy menus/animations | All work |
| **EXPERIMENTAL** (menu X) | Extreme + tweaks with no measured gain or a known side effect, to verify per PC with **LexTune**: 0.507 ms system timer, MSI mode, GPU interrupt pinning, CPU idle states off (AMD non-X3D, SMT off), power throttling off, games at High priority, search indexing and printing off, SysMain off, Store apps not in background, no 8.3 names, overlay stutter fix, svchost grouping (12 GB RAM or less) | All work |
| **LAB** (menu L, or tested one by one by LexTune, menu T) | Real-effect tweaks with mixed or no published gains: short fixed CPU time slices, dynamic tick off, NIC interrupt moderation off, network throttling off, NVIDIA GPU held at P0, background mouse throttle, launcher web helpers at low priority, diagnostic logs off, CPU idle thresholds. Not in Basic..Experimental; LexTune keeps only the ones that win on your PC without adding stutter | All work |
| **MAX** (menu 8) | Experimental + Lab + Memory Integrity off, hypervisor/VBS off, Defender real-time off, Spectre/Meltdown mitigations off (Intel). For your own PC, not sale builds | Valorant, Fortnite, CS2 run (if Riot ever asks an account for Memory Integrity: menu 7 > F); FACEIT breaks |
| **OVERKILL** (menu O) | Max + Windows Update, Microsoft Store/Xbox/Game Pass services, Defender (Tamper Protection off first), diagnostics and ~120 unused services off (Bluetooth and Wi-Fi too when nothing uses them; the camera always stays on). Mostly removes background work; the FPS comes from Max | Only Valorant and Fortnite kept working; everything else may break |

Every tweak was checked against the research in [docs/research](docs/research) (735 sources over two
rounds, plus a round-3 value-by-value audit in [docs/REGISTRY-AUDIT.md](docs/REGISTRY-AUDIT.md)). Tweaks that turned out to be placebo or harmful were removed or fixed: Win32PrioritySeparation
(it's the Windows default), tiny mouse/keyboard buffers, dynamic tick, NetworkThrottlingIndex (raises
network latency), interrupt moderation off, CPU idle-disable with SMT on or on X3D, Spectre-off on AMD,
locking NVIDIA GPU clocks, forcing V-Sync off. See
[docs/research/README.md](docs/research/README.md).

Run `.\LexOS.ps1 -Action List` to see every tweak with a one-line explanation.

## Safety

- A Windows restore point is created before tweaks are applied.
- Every registry value, service setting, power plan and boot setting is saved to
  `C:\ProgramData\LexOS\state.json` before it changes. **Undo everything** puts them back.
  That folder is locked so only administrators can edit it.
- **Exception:** removed bloat apps are not reinstalled by Undo (it tells you so). Reinstall any you
  want from the Microsoft Store. On an existing install, the toolkit's debloat never removes apps that
  hold data or matter for work/family (Sticky Notes, Outlook, work Teams, Family Safety, Phone Link).
  The ISO builder does leave those out of a fresh install (there's no data yet); get them from the Store.
- Logs: `C:\ProgramData\LexOS\logs\`.
- Before applying, Lex OS shows one screen listing the Windows security features Extreme turns off.
  `-Force` skips it on the command line.
- Windows Update stays on (security updates, Store, Game Pass). Performance and up stop it from
  installing drivers once your GPU driver is in, so install drivers yourself. Secure Boot/TPM are never touched. Defender real-time protection can only be turned off
  after the user turns off Tamper Protection themselves (Windows doesn't allow programs to do it).

## Quick start (on your Windows PC)

**Lex OS app (LexOS.exe):** double-click **`Build-LexOS-Exe.cmd`** once. It builds `LexOS.exe` on your PC from
`src/launcher/LexOS.cs` with the C# compiler built into Windows (Lex OS icon, admin prompt, version info; built
locally, so no "unknown app" warning). The app has buttons for setup, the menu, LexBench, LexTune, the compatibility
check, the PC report, the anti-cheat and Store/Xbox fixes and undo. Keep it in the Lex OS folder.

**One click, no reinstall:** extract the zip, double-click **`Setup-LexOS.cmd`**. It makes the PC report, runs the
compatibility check, offers the latest NVIDIA driver and NVIDIA Profile Inspector, applies Lex OS Experimental
(restore point first), checks again and offers a restart. Benchmark stock Windows before running it if you want a
before/after comparison (steps 2-3 below).

Manual way:

1. Download this repo as a zip and extract it.
2. Put PresentMon in `bench\tools\` (see the README there).
3. Benchmark stock Windows first: `Start-LexOS.cmd` > **5** > label `stock`.
4. Preview the changes without making them: `powershell -ExecutionPolicy Bypass -File .\LexOS.ps1 -Action Apply -DryRun` (from an admin terminal).
5. `Start-LexOS.cmd` > **1** (EXTREME). Restart.
6. Benchmark again with the label `lexos` and compare.

## Command line

```powershell
.\LexOS.ps1 -Action List
.\LexOS.ps1 -Action Apply -Preset Basic|Performance|Extreme|Experimental|Max [-DryRun] [-Force] [-NoRestorePoint]
.\LexOS.ps1 -Action Check          # game / Store / Xbox compatibility
.\LexOS.ps1 -Action FixAntiCheat   # Memory Integrity + VBS + hypervisor back on
.\LexOS.ps1 -Action FixStore       # repair Microsoft Store / Xbox / party chat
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
